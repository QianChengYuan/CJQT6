/**
 * @file bridge_events.cpp
 * @brief 事件处理桥接函数 - 鼠标事件、键盘事件、绘制事件、选择事件
 */

#include <QWidget>
#include <QMouseEvent>
#include <QKeyEvent>
#include <QWheelEvent>
#include <QPaintEvent>
#include <QPainter>
#include <QApplication>
#include <QCoreApplication>
#include <functional>
#include <unordered_map>
#include <mutex>
#include "bridge_delete.h"

// 互斥锁：守护下列全部回调 map 与 g_eventWidgets，避免多线程读写未定义行为
// （工作线程创建/销毁 EventWidget 与 Qt 事件循环线程读 map 的并发竞争）
//
// 必须用**递归锁**：qEventWidgetDelete 内持锁 erase 回调表后调 delete widget，
// 触发 ~EventWidget 再次加锁 erase g_eventWidgets —— 同线程需可重入。
//
// 平台分支（本文件曾被误写成仅 Windows 可编译，导致 Linux/macOS 桥接根本构建不出来）：
//   - Windows：CRITICAL_SECTION。实测在仓颉 FFI 环境下 std::recursive_mutex::lock()
//     会死锁（C++ runtime 初始化问题），CRITICAL_SECTION 是 Windows API 不依赖 C++ runtime；
//   - POSIX（Linux/macOS）：pthread 递归互斥量（PTHREAD_MUTEX_RECURSIVE），
//     语义与 CRITICAL_SECTION 对齐（同为同线程可重入），同样不依赖 C++ runtime。
// 平台判定优先用编译器预定义的 _WIN32，而非只用 Qt 的 Q_OS_WIN：
// Q_OS_WIN 由 Qt 头定义，IDE 的 clangd 在缺少 Qt include 路径时解析不到它，
// 会误落到下面的 POSIX 分支并报「'pthread.h' file not found」的假错误。
// 二者在 MSVC/MinGW 下等价，保留 Q_OS_WIN 作为兜底。
#if defined(_WIN32) || defined(Q_OS_WIN)
#include <windows.h>
static CRITICAL_SECTION g_eventsMutex;
static bool g_eventsMutexInit = false;

// 确保 g_eventsMutex 已初始化（线程安全：InitOnceExecuteOnce）
static INIT_ONCE g_eventsMutexOnce = INIT_ONCE_STATIC_INIT;
static BOOL CALLBACK initEventsMutexFn(PINIT_ONCE, PVOID, PVOID*) {
    InitializeCriticalSection(&g_eventsMutex);
    g_eventsMutexInit = true;
    return TRUE;
}
static inline void ensureEventsMutexInit() {
    InitOnceExecuteOnce(&g_eventsMutexOnce, initEventsMutexFn, nullptr, nullptr);
}

// RAII 包装类，类似 std::lock_guard
class CSLockGuard {
    CRITICAL_SECTION& m_cs;
public:
    CSLockGuard(CRITICAL_SECTION& cs) : m_cs(cs) { ensureEventsMutexInit(); EnterCriticalSection(&m_cs); }
    ~CSLockGuard() { LeaveCriticalSection(&m_cs); }
};
#else
#include <pthread.h>
static pthread_mutex_t g_eventsMutex;
static pthread_once_t g_eventsMutexOnce = PTHREAD_ONCE_INIT;

// 用 pthread_once 初始化，避免依赖 C++ runtime 的初始化顺序
static void initEventsMutexFnPosix() {
    pthread_mutexattr_t attr;
    pthread_mutexattr_init(&attr);
    pthread_mutexattr_settype(&attr, PTHREAD_MUTEX_RECURSIVE);
    pthread_mutex_init(&g_eventsMutex, &attr);
    pthread_mutexattr_destroy(&attr);
}
static inline void ensureEventsMutexInit() {
    pthread_once(&g_eventsMutexOnce, initEventsMutexFnPosix);
}

// RAII 包装类，类似 std::lock_guard（构造签名与 Windows 分支保持一致，
// 调用处统一写 CSLockGuard lk(g_eventsMutex); 无需平台分支）
class CSLockGuard {
    pthread_mutex_t& m_mutex;
public:
    CSLockGuard(pthread_mutex_t& m) : m_mutex(m) { ensureEventsMutexInit(); pthread_mutex_lock(&m_mutex); }
    ~CSLockGuard() { pthread_mutex_unlock(&m_mutex); }
};
#endif

// 事件回调映射
static std::unordered_map<int64_t, std::function<void(int32_t, int32_t, int32_t)>> g_mousePressCallbacks;
static std::unordered_map<int64_t, std::function<void(int32_t, int32_t, int32_t)>> g_mouseMoveCallbacks;
static std::unordered_map<int64_t, std::function<void(int32_t, int32_t, int32_t)>> g_mouseReleaseCallbacks;
static std::unordered_map<int64_t, std::function<void(int32_t, int32_t, int32_t)>> g_keyPressCallbacks;
static std::unordered_map<int64_t, std::function<void(int32_t, int32_t, int32_t)>> g_keyReleaseCallbacks;
static std::unordered_map<int64_t, std::function<void(int64_t)>> g_paintCallbacks;

// 绘制「捕获版」回调：仓颉侧闭包需要捕获局部变量（如组件自己的配色），而 CFunc 不能捕获，
// 故由仓颉侧维护「控件 id -> 可捕获闭包」表，native 只存顶层调度器；
// 绘制时把**控件 id** 作为 key 回传（注意不是 QPainter 指针：多实例自绘时靠它区分是谁在画）。
static std::unordered_map<int64_t, void (*)(int64_t, int64_t)> g_paintCaptureCallbacks;

static std::unordered_map<int64_t, std::function<void(int32_t, int32_t, int32_t)>> g_wheelCallbacks;

// 滚轮「捕获版」回调：仓颉侧闭包不能捕获局部变量（CFunc 限制），故由仓颉侧维护
// 「控件指针 -> 可捕获闭包」表，native 侧只存一个顶层调度器；事件到达时把控件指针
// 作为 key 一并回传给调度器（与 network 的 setOnFinishedCapture 同思路）。
static std::unordered_map<int64_t, void (*)(int64_t, int32_t, int32_t, int32_t)> g_wheelCaptureCallbacks;

// 全局widget映射
static std::unordered_map<int64_t, QWidget*> g_eventWidgets;

// 自定义Widget类，支持事件处理
class EventWidget : public QWidget {
public:
    int64_t m_id = 0;
    
    EventWidget(QWidget* parent = nullptr) : QWidget(parent) {
        static int64_t nextId = 1;
        m_id = nextId++;
        setMouseTracking(true);  // 启用鼠标追踪
        setFocusPolicy(Qt::StrongFocus);  // 启用键盘焦点
        ensureEventsMutexInit();
        CSLockGuard lk(g_eventsMutex);
        g_eventWidgets[m_id] = this;
    }
    
    ~EventWidget() {
        ensureEventsMutexInit();
        CSLockGuard lk(g_eventsMutex);
        g_eventWidgets.erase(m_id);
    }
    
    int64_t id() const { return m_id; }
    
protected:
    void mousePressEvent(QMouseEvent* event) override {
        std::function<void(int32_t, int32_t, int32_t)> cb;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_mousePressCallbacks.find(m_id);
            if (it != g_mousePressCallbacks.end()) cb = it->second;
        }
        if (cb) {
            try {
                cb(event->button(), event->pos().x(), event->pos().y());
            } catch (...) {
                // 仓颉回调抛异常不可穿过 Qt 事件循环（否则 std::terminate），吞掉但记日志
                qWarning("cjqt6: mousePress 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        QWidget::mousePressEvent(event);
    }
    
    void mouseMoveEvent(QMouseEvent* event) override {
        std::function<void(int32_t, int32_t, int32_t)> cb;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_mouseMoveCallbacks.find(m_id);
            if (it != g_mouseMoveCallbacks.end()) cb = it->second;
        }
        if (cb) {
            try {
                cb(event->buttons(), event->pos().x(), event->pos().y());
            } catch (...) {
                qWarning("cjqt6: mouseMove 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        QWidget::mouseMoveEvent(event);
    }
    
    void mouseReleaseEvent(QMouseEvent* event) override {
        std::function<void(int32_t, int32_t, int32_t)> cb;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_mouseReleaseCallbacks.find(m_id);
            if (it != g_mouseReleaseCallbacks.end()) cb = it->second;
        }
        if (cb) {
            try {
                cb(event->button(), event->pos().x(), event->pos().y());
            } catch (...) {
                qWarning("cjqt6: mouseRelease 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        QWidget::mouseReleaseEvent(event);
    }
    
    void keyPressEvent(QKeyEvent* event) override {
        std::function<void(int32_t, int32_t, int32_t)> cb;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_keyPressCallbacks.find(m_id);
            if (it != g_keyPressCallbacks.end()) cb = it->second;
        }
        if (cb) {
            try {
                cb(event->key(), event->modifiers(), event->text().isEmpty() ? 0 : event->text()[0].unicode());
            } catch (...) {
                qWarning("cjqt6: keyPress 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        QWidget::keyPressEvent(event);
    }
    
    void keyReleaseEvent(QKeyEvent* event) override {
        std::function<void(int32_t, int32_t, int32_t)> cb;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_keyReleaseCallbacks.find(m_id);
            if (it != g_keyReleaseCallbacks.end()) cb = it->second;
        }
        if (cb) {
            try {
                cb(event->key(), event->modifiers(), event->text().isEmpty() ? 0 : event->text()[0].unicode());
            } catch (...) {
                qWarning("cjqt6: keyRelease 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        QWidget::keyReleaseEvent(event);
    }
    
    void wheelEvent(QWheelEvent* event) override {
        std::function<void(int32_t, int32_t, int32_t)> cb;
        void (*captureCb)(int64_t, int32_t, int32_t, int32_t) = nullptr;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_wheelCallbacks.find(m_id);
            if (it != g_wheelCallbacks.end()) cb = it->second;
            auto cit = g_wheelCaptureCallbacks.find(m_id);
            if (cit != g_wheelCaptureCallbacks.end()) captureCb = cit->second;
        }
        // 未装任何回调：保持 Qt 默认行为（ignore → 由父级/上层继续处理，如 QScrollArea 滚动）
        if (!cb && !captureCb) {
            QWidget::wheelEvent(event);
            return;
        }
        const int32_t delta = event->angleDelta().y();
        const int32_t x = static_cast<int32_t>(event->position().x());
        const int32_t y = static_cast<int32_t>(event->position().y());
        if (cb) {
            try {
                cb(delta, x, y);
            } catch (...) {
                qWarning("cjqt6: wheel 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        if (captureCb) {
            try {
                // 传**真实指针**：仓颉侧 `QEventWidget.ptr` 存的就是这个（`setOnWheelCapture`
                // 按 ptr 登记闭包），两边必须一致，否则查表 miss、回调静默不触发。
                captureCb(reinterpret_cast<int64_t>(this), delta, x, y);
            } catch (...) {
                qWarning("cjqt6: wheel 捕获回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        // 装了回调即视为该控件自行处理滚轮：accept 以阻断继续向父级冒泡
        // （桥接层的滚轮分发沿 parentWidget 链逐级 sendEvent，直到某级 accept）。
        // 注意不能在这里再调 QWidget::wheelEvent —— 它会 ignore() 撤销上面的 accept。
        event->accept();
    }

    void paintEvent(QPaintEvent* event) override {
        std::function<void(int64_t)> cb;
        void (*captureCb)(int64_t, int64_t) = nullptr;
        {
            CSLockGuard lk(g_eventsMutex);
            auto it = g_paintCallbacks.find(m_id);
            if (it != g_paintCallbacks.end()) cb = it->second;
            auto cit = g_paintCaptureCallbacks.find(m_id);
            if (cit != g_paintCaptureCallbacks.end()) captureCb = cit->second;
        }
        if (cb || captureCb) {
            try {
                QPainter painter(this);
                if (cb) {
                    cb(reinterpret_cast<int64_t>(&painter));
                }
                if (captureCb) {
                    // 传**控件真实指针**（与滚轮捕获版一致，也与仓颉侧按 ptr 登记的表对应）：
                    // 多实例自绘时靠它区分"现在是哪个控件在画"
                    captureCb(reinterpret_cast<int64_t>(this), reinterpret_cast<int64_t>(&painter));
                }
            } catch (...) {
                qWarning("cjqt6: paint 事件回调抛出异常，已吞掉（widget id=%lld）", static_cast<long long>(m_id));
            }
        }
        QWidget::paintEvent(event);
    }
};


// M1 修复：resolveEventWidget 兼容 ptr 与 id 双值域
// 先按 id 查 g_eventWidgets（兼容误传 id 的情况，id 为小整数 1,2,3...），
// 命中则返回对应 widget；miss 则按指针 reinterpret（保持原行为）。
// 正常路径（仓颉侧传 qEventWidgetGetPtr 返回的真实指针）仅多一次 hash find miss。
// 注意：本函数内部加锁读 g_eventWidgets；调用方若后续写回调 map，需另行加锁。
static EventWidget* resolveEventWidget(int64_t p) {
    CSLockGuard lk(g_eventsMutex);
    auto it = g_eventWidgets.find(p);
    if (it != g_eventWidgets.end()) {
        return static_cast<EventWidget*>(it->second);
    }
    return reinterpret_cast<EventWidget*>(p);
}

extern "C" {

// ============================================================
// EventWidget 桥接函数
// ============================================================

int64_t qEventWidgetCreate() {
    EventWidget* widget = new EventWidget();
    return widget->id();  // 返回ID
}

int64_t qEventWidgetGetPtr(int64_t id) {
    CSLockGuard lk(g_eventsMutex);
    auto it = g_eventWidgets.find(id);
    if (it != g_eventWidgets.end()) {
        return reinterpret_cast<int64_t>(it->second);
    }
    return 0;
}

void qEventWidgetDelete(int64_t ptr) {
    // resolveEventWidget 内部加锁查 g_eventWidgets；析构时 ~EventWidget 会再次加锁
    // erase g_eventWidgets —— CRITICAL_SECTION 是递归锁，同线程可重入，避免死锁。
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mousePressCallbacks.erase(widget->id());
        g_mouseMoveCallbacks.erase(widget->id());
        g_mouseReleaseCallbacks.erase(widget->id());
        g_keyPressCallbacks.erase(widget->id());
        g_keyReleaseCallbacks.erase(widget->id());
        g_paintCallbacks.erase(widget->id());
        g_paintCaptureCallbacks.erase(widget->id());
        g_wheelCallbacks.erase(widget->id());
        g_wheelCaptureCallbacks.erase(widget->id());
        // 持锁 delete：~EventWidget 内可重入加锁 erase g_eventWidgets，安全
        cjqt6SafeDelete(widget);
    }
}

// ============================================================
// 鼠标事件回调设置
// ============================================================

void qEventWidgetSetOnMousePress(int64_t ptr, void (*callback)(int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mousePressCallbacks[widget->id()] = callback;
    }
}

void qEventWidgetSetOnMouseMove(int64_t ptr, void (*callback)(int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mouseMoveCallbacks[widget->id()] = callback;
    }
}

void qEventWidgetSetOnMouseRelease(int64_t ptr, void (*callback)(int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mouseReleaseCallbacks[widget->id()] = callback;
    }
}

// ============================================================
// 键盘事件回调设置
// ============================================================

void qEventWidgetSetOnKeyPress(int64_t ptr, void (*callback)(int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_keyPressCallbacks[widget->id()] = callback;
    }
}

void qEventWidgetSetOnKeyRelease(int64_t ptr, void (*callback)(int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_keyReleaseCallbacks[widget->id()] = callback;
    }
}

// ============================================================
// 绘制事件回调设置
// ============================================================

void qEventWidgetSetOnPaint(int64_t ptr, void (*callback)(int64_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_paintCallbacks[widget->id()] = callback;
    }
}

// 绘制「捕获版」：dispatcher 收到 (widgetId, painterPtr)，仓颉侧按 widgetId 找到自己的闭包
void qEventWidgetSetOnPaintCapture(int64_t ptr, void (*dispatcher)(int64_t, int64_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_paintCaptureCallbacks[widget->id()] = dispatcher;
    }
}

void qEventWidgetClearPaintCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_paintCallbacks.erase(widget->id());
        g_paintCaptureCallbacks.erase(widget->id());
    }
}

// ============================================================
// 滚轮事件回调设置
// ============================================================

void qEventWidgetSetOnWheel(int64_t ptr, void (*callback)(int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_wheelCallbacks[widget->id()] = callback;
    }
}

void qEventWidgetSetOnWheelCapture(int64_t ptr, void (*dispatcher)(int64_t, int32_t, int32_t, int32_t)) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_wheelCaptureCallbacks[widget->id()] = dispatcher;
    }
}

void qEventWidgetClearWheelCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_wheelCallbacks.erase(widget->id());
        g_wheelCaptureCallbacks.erase(widget->id());
    }
}

// 合成滚轮事件投递给控件（自动化测试 / 脚本驱动用：无真实鼠标输入时驱动滚轮逻辑）。
// 与桥接层鼠标钩子中合成 QMouseEvent 的做法一致，走 QCoreApplication::sendEvent。
void qEventWidgetSendWheel(int64_t ptr, int32_t delta, int32_t x, int32_t y) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (!widget) return;
    QPointF localPos(static_cast<qreal>(x), static_cast<qreal>(y));
    QPointF globalPos(widget->mapToGlobal(QPoint(x, y)));
    QWheelEvent we(localPos, globalPos, QPoint(0, 0), QPoint(0, delta),
                   Qt::NoButton, Qt::NoModifier, Qt::ScrollUpdate, false);
    QCoreApplication::sendEvent(widget, &we);
}

void qEventWidgetClearMousePressCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mousePressCallbacks.erase(widget->id());
    }
}

void qEventWidgetClearMouseMoveCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mouseMoveCallbacks.erase(widget->id());
    }
}

void qEventWidgetClearMouseReleaseCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mouseReleaseCallbacks.erase(widget->id());
    }
}

void qEventWidgetClearKeyPressCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_keyPressCallbacks.erase(widget->id());
    }
}

void qEventWidgetClearKeyReleaseCallback(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_keyReleaseCallbacks.erase(widget->id());
    }
}

void qEventWidgetClearAllCallbacks(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        CSLockGuard lk(g_eventsMutex);
        g_mousePressCallbacks.erase(widget->id());
        g_mouseMoveCallbacks.erase(widget->id());
        g_mouseReleaseCallbacks.erase(widget->id());
        g_keyPressCallbacks.erase(widget->id());
        g_keyReleaseCallbacks.erase(widget->id());
        g_paintCallbacks.erase(widget->id());
        g_paintCaptureCallbacks.erase(widget->id());
        g_wheelCallbacks.erase(widget->id());
        g_wheelCaptureCallbacks.erase(widget->id());
    }
}

void qEventWidgetSetFocus(int64_t ptr) {
    EventWidget* widget = resolveEventWidget(ptr);
    if (widget) {
        widget->setFocus();
    }
}

// ============================================================
// 鼠标按钮常量
// ============================================================

int32_t qMouseButtonLeft() { return Qt::LeftButton; }
int32_t qMouseButtonRight() { return Qt::RightButton; }
int32_t qMouseButtonMiddle() { return Qt::MiddleButton; }

// ============================================================
// 键盘按键常量
// ============================================================

int32_t qKeyEscape() { return Qt::Key_Escape; }
int32_t qKeyTab() { return Qt::Key_Tab; }
int32_t qKeyBackspace() { return Qt::Key_Backspace; }
int32_t qKeyReturn() { return Qt::Key_Return; }
int32_t qKeyEnter() { return Qt::Key_Enter; }
int32_t qKeyInsert() { return Qt::Key_Insert; }
int32_t qKeyDelete() { return Qt::Key_Delete; }
int32_t qKeyPause() { return Qt::Key_Pause; }
int32_t qKeyPrint() { return Qt::Key_Print; }
int32_t qKeyHome() { return Qt::Key_Home; }
int32_t qKeyEnd() { return Qt::Key_End; }
int32_t qKeyLeft() { return Qt::Key_Left; }
int32_t qKeyUp() { return Qt::Key_Up; }
int32_t qKeyRight() { return Qt::Key_Right; }
int32_t qKeyDown() { return Qt::Key_Down; }
int32_t qKeyPageUp() { return Qt::Key_PageUp; }
int32_t qKeyPageDown() { return Qt::Key_PageDown; }
int32_t qKeyShift() { return Qt::Key_Shift; }
int32_t qKeyControl() { return Qt::Key_Control; }
int32_t qKeyMeta() { return Qt::Key_Meta; }
int32_t qKeyAlt() { return Qt::Key_Alt; }
int32_t qKeyCapsLock() { return Qt::Key_CapsLock; }
int32_t qKeyNumLock() { return Qt::Key_NumLock; }
int32_t qKeyScrollLock() { return Qt::Key_ScrollLock; }
int32_t qKeyF1() { return Qt::Key_F1; }
int32_t qKeyF2() { return Qt::Key_F2; }
int32_t qKeyF3() { return Qt::Key_F3; }
int32_t qKeyF4() { return Qt::Key_F4; }
int32_t qKeyF5() { return Qt::Key_F5; }
int32_t qKeyF6() { return Qt::Key_F6; }
int32_t qKeyF7() { return Qt::Key_F7; }
int32_t qKeyF8() { return Qt::Key_F8; }
int32_t qKeyF9() { return Qt::Key_F9; }
int32_t qKeyF10() { return Qt::Key_F10; }
int32_t qKeyF11() { return Qt::Key_F11; }
int32_t qKeyF12() { return Qt::Key_F12; }
int32_t qKeySpace() { return Qt::Key_Space; }

// 修饰键常量
int32_t qModifierShift() { return Qt::ShiftModifier; }
int32_t qModifierControl() { return Qt::ControlModifier; }
int32_t qModifierAlt() { return Qt::AltModifier; }
int32_t qModifierMeta() { return Qt::MetaModifier; }

} // extern "C"