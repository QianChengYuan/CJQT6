package cjqt6.core

// QWidget - 基础窗口部件FFI声明
// QWidget::create() - 创建控件实例
foreign func qWidgetCreate(): Int64
// QWidget::setGeometry() - 设置位置和大小
foreign func qWidgetSetGeometry(ptr: Int64, x: Int32, y: Int32, width: Int32, height: Int32): Unit
// QWidget::setParent() - 设置父控件
foreign func qWidgetSetParent(ptr: Int64, parentPtr: Int64): Unit
// QWidget::move() - 移动控件位置
foreign func qWidgetMove(ptr: Int64, x: Int32, y: Int32): Unit
// QWidget::x() - 获取X坐标
foreign func qWidgetX(ptr: Int64): Int32
// QWidget::y() - 获取Y坐标
foreign func qWidgetY(ptr: Int64): Int32
// QWidget::setFixedSize() - 设置固定大小
foreign func qWidgetSetFixedSize(ptr: Int64, width: Int32, height: Int32): Unit
// QWidget::setWindowIcon() - 设置窗口图标
foreign func qWidgetSetWindowIcon(ptr: Int64, iconPath: CString): Unit
// QWidget::setWindowFlags() - 设置窗口标志
foreign func qWidgetSetWindowFlags(ptr: Int64, flags: Int32): Unit
// QWidget::windowFlags() - 读回窗口标志（自测断言用）
foreign func qWidgetWindowFlags(ptr: Int64): Int32
// QWidget::setAttribute() - 设置控件/窗口属性（attr 取 WidgetAttribute 常量）
foreign func qWidgetSetAttribute(ptr: Int64, attribute: Int32, on: Int32): Unit
// QWidget::adjustSize() - 按内容自适应尺寸
foreign func qWidgetAdjustSize(ptr: Int64): Unit
// QWidget::testAttribute() - 读回控件属性
foreign func qWidgetTestAttribute(ptr: Int64, attribute: Int32): Int32

/// 按原生指针读回控件属性（`QWidget.setAttribute` 的配套读接口）
///
/// 用途：断言属性**确实生效**（如 `WidgetAttribute.QuitOnClose == false` 让浮层不阻塞退出），
/// 也便于对只有裸指针的对象（如组件内部的卡片窗口）做检查。
public func widgetHasAttribute(ptr: Int64, attribute: Int32): Bool {
    if (ptr == 0) {
        return false
    }
    unsafe { return qWidgetTestAttribute(ptr, attribute) == 1 }
}
// QWidget::findChild() - 按 objectName 递归查找子控件（返回 QWidget*，未找到返回 0）
foreign func qWidgetFindChild(ptr: Int64, name: CString): Int64
// QWidget::update() - 请求重绘
foreign func qWidgetUpdate(ptr: Int64): Unit
// QWidget::repaint() - 立即重绘
foreign func qWidgetRepaint(ptr: Int64): Unit
// QWidget::setFocus() - 设置焦点（OtherFocusReason）
foreign func qWidgetSetFocus(ptr: Int64): Unit
// QWidget::setFocusPolicy() - 设置焦点策略
foreign func qWidgetSetFocusPolicy(ptr: Int64, policy: Int32): Unit
// QWidget::hasFocus() - 是否有焦点
foreign func qWidgetHasFocus(ptr: Int64): Int32
// QApplication::focusWidget() - 当前焦点控件
foreign func qApplicationFocusWidget(): Int64

/// 设置控件位置和大小
public func setWidgetGeometry(widgetPtr: Int64, x: Int32, y: Int32, width: Int32, height: Int32): Unit {
    unsafe { qWidgetSetGeometry(widgetPtr, x, y, width, height) }
}

/// 设置父控件
public func setWidgetParent(widgetPtr: Int64, parentPtr: Int64): Unit {
    unsafe { qWidgetSetParent(widgetPtr, parentPtr) }
}

/// 读取控件当前宽度（像素）。
/// 供跨包使用：`foreign func` 无法跨包可见，此前各包只能自行重复声明
/// `qWidgetWidth`/`qWidgetHeight`，见 docs/internal/cjmonitor-findings.md P0-3。
public func widgetWidth(widgetPtr: Int64): Int32 {
    unsafe { qWidgetWidth(widgetPtr) }
}

/// 读取控件当前高度（像素）。供跨包使用，见 `widgetWidth`
public func widgetHeight(widgetPtr: Int64): Int32 {
    unsafe { qWidgetHeight(widgetPtr) }
}

/// 设置控件的 objectName（QSS 的 `#id` 选择器依赖它）。
/// 供任意控件指针使用：控件类各自独立封装，无法通过继承获得该方法
/// （见 docs/internal/cjmonitor-findings.md P0-4）。
public func setWidgetObjectName(widgetPtr: Int64, name: String): Unit {
    withCString(name) {c => unsafe { qWidgetSetObjectName(widgetPtr, c) }}
}

// QWidget 样式表和扩展功能（公共FFI声明在common.cj中集中管理，信号FFI在signal.cj中声明）

/// 基础窗口部件
/// 支持资源管理，可使用 try-with-resources 自动释放
public class QWidget <: QtWidget {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    /// 是否拥有原生对象所有权（fromPtr 包装的指针为 false，close() 只标记关闭不删除）
    private var owned: Bool = true

    /// 从原生指针包装 QWidget（不拥有所有权，close() 不删除底层对象）
    public static func fromPtr(p: Int64): QWidget {
        let w = QWidget()
        // 释放临时构造产生的原生 QWidget（init() 已真实分配），避免每次调用泄漏一个原生对象
        untrackObject(w.ptr)
        unsafe { qWidgetDelete(w.ptr) }
        w.ptr = p
        w.owned = false
        // 借用包装同样要注册存活表（`findChild` / `QUiLoader.load` 都走这里）：
        // 不注册的话，"未注册 ⇒ 视为存活"的规则会被地址复用时的陈旧死条目推翻，
        // 新建的借用包装会被 isValid()/checkValid() 误判为已失效（见 reverse_invalidation_test.cj）。
        trackObject(p)
        return w
    }

    /// 从原生指针包装 QWidget（拥有所有权，close() 删除底层对象）
    /// 用于 QUiLoader.load 等返回无父顶层控件的场景，避免对象泄漏
    public static func fromPtrOwned(p: Int64): QWidget {
        let w = QWidget()
        // 释放临时构造产生的原生 QWidget（init() 已真实分配），避免每次调用泄漏一个原生对象
        untrackObject(w.ptr)
        unsafe { qWidgetDelete(w.ptr) }
        w.ptr = p
        w.owned = true
        trackObject(p)
        return w
    }

    /// 按 objectName 递归查找子控件（未找到返回无效 QWidget，用 isValid() 判断）
    public func findChild(name: String): QWidget {
        checkValid()
        unsafe {
            let cstr = LibC.mallocCString(name)
            let childPtr = qWidgetFindChild(ptr, cstr)
            LibC.free(cstr)
            return QWidget.fromPtr(childPtr)
        }
    }

    /// 创建窗口部件
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            ptr = qWidgetCreate()
            if (ptr == 0) {
                throw CreateFailedException("QWidget 创建失败")
            }
        }
        trackObject(ptr)
    }

    /// 从指针创建（用于继承）
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    protected init(ptr: Int64) {
        if (ptr == 0) {
            throw CreateFailedException("QWidget 指针无效")
        }
        this.ptr = ptr
        trackObject(ptr)
    }

    /// 显示窗口
    public func show(): Unit {
        checkValid()
        unsafe {
            qWidgetShow(ptr)
        }
    }

    /// 隐藏窗口
    public func hide(): Unit {
        checkValid()
        unsafe {
            qWidgetHide(ptr)
        }
    }

    /// 设置窗口标题（Qt 惯用名，与 `setTitle` 等价）
    public func setWindowTitle(title: String): Unit {
        setTitle(title)
    }

    /// 设置窗口标题
    public func setTitle(title: String): Unit {
        checkValid()
        unsafe {
            let cstr = LibC.mallocCString(title)
            qWidgetSetTitle(ptr, cstr)
            LibC.free(cstr)
        }
    }

    /// 调整窗口大小
    public func resize(width: Int32, height: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetResize(ptr, width, height)
        }
    }

    /// 设置窗口位置和大小
    public func setGeometry(x: Int32, y: Int32, width: Int32, height: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetSetGeometry(ptr, x, y, width, height)
        }
    }

    /// 设置布局
    public func setLayout(layoutPtr: Int64): Unit {
        checkValid()
        unsafe {
            qWidgetSetLayout(ptr, layoutPtr)
        }
    }

    /// 移动控件到指定位置
    public func move(x: Int32, y: Int32): Unit {
        checkValid();
        unsafe { qWidgetMove(ptr, x, y) }
    }
    /// 获取X坐标
    public func x(): Int32 {
        checkValid();
        unsafe { qWidgetX(ptr) }
    }
    /// 获取Y坐标
    public func y(): Int32 {
        checkValid();
        unsafe { qWidgetY(ptr) }
    }
    /// 设置固定大小
    public func setFixedSize(width: Int32, height: Int32): Unit {
        checkValid();
        unsafe { qWidgetSetFixedSize(ptr, width, height) }
    }
    /// 设置窗口图标
    public func setWindowIcon(iconPath: String): Unit {
        checkValid();
        unsafe {
            let cstr = LibC.mallocCString(iconPath);
            qWidgetSetWindowIcon(ptr, cstr);
            LibC.free(cstr)
        }
    }

    /// 设置窗口标志位（如去除系统标题栏）
    public func setWindowFlags(flags: Int32): Unit {
        checkValid();
        unsafe { qWidgetSetWindowFlags(ptr, flags) }
    }

    /// 读回当前窗口标志（可与 `WindowFlags.*` 按位与断言；自测/排障用）
    public func windowFlags(): Int32 {
        checkValid();
        unsafe { qWidgetWindowFlags(ptr) }
    }

    /// 设置控件/窗口属性（`attr` 取 `WidgetAttribute` 常量）
    ///
    /// 典型用途：无边框半透明卡片（`WidgetAttribute.TranslucentBackground`）、
    /// 弹出时不抢焦点（`WidgetAttribute.ShowWithoutActivating`）。
    public func setAttribute(attribute: Int32, on!: Bool = true): Unit {
        checkValid();
        unsafe { qWidgetSetAttribute(ptr, attribute, if (on) {
            1
        } else {
            0
        }) }
    }

    /// 按内容自适应尺寸（`resize()` 的反面：先让控件自己算）
    /// 无边框卡片在 `move()` 到位前必须先得到自身大小，否则定位只能靠猜。
    public func adjustSize(): Unit {
        checkValid();
        unsafe { qWidgetAdjustSize(ptr) }
    }

    /// 读回控件属性（与 `setAttribute` 配套，可断言属性确实生效）
    public func testAttribute(attribute: Int32): Bool {
        checkValid();
        unsafe { qWidgetTestAttribute(ptr, attribute) == 1 }
    }

    /// 获取原生指针
    public func getPtr(): Int64 {
        return ptr
    }

    /// 是否已关闭
    public func isClosed(): Bool {
        return closed
    }

    /// 检查对象有效性
    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// 检查有效性，无效时抛出异常
    /// throws: NullPointerException 空指针访问时抛出
    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QWidget 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QWidget 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QWidget 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象
    public func close(): Unit {
        if (!closed && ptr != 0) {
            // 统一注销本对象名下 Capture 闭包（避免 gVoidRegistry 滞留闭包与捕获对象图）
            unregisterObjectVoidCallbacks(ptr)
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qSignalCleanup(ptr)
                if (owned) {
                    qWidgetDelete(ptr)
                }
            }
            closed = true
            ptr = 0
        }
    }

    /// 删除窗口（兼容旧API）
    public func delete(): Unit {
        close()
    }

    /// 终结器 - 已禁用
    /// 注意：仓颉 GC 调用终结器的时机不确定，可能在 Qt 对象仍被使用时提前删除导致崩溃
    /// 请在不需要时显式调用 delete() 或 close() 释放资源
    // ~init() {
    //     if (!closed && ptr != 0) {
    //         unsafe {
    //             qSignalCleanup(ptr)
    //             qWidgetDelete(ptr)
    //         }
    //         closed = true
    //         ptr = 0
    //     }
    // }

    // ========== 样式表和扩展功能 ==========

    /// 设置样式表
    public func setStyleSheet(styleSheet: String): Unit {
        checkValid()
        unsafe {
            let cstr = LibC.mallocCString(styleSheet)
            qWidgetSetStyleSheet(ptr, cstr)
            LibC.free(cstr)
        }
    }

    /// 获取样式表
    public func styleSheet(): String {
        checkValid()
        unsafe {
            let cstr = qWidgetStyleSheet(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 设置 objectName（QSS 的 `#id` 选择器依赖它）
    public func setObjectName(name: String): Unit {
        checkValid()
        setWidgetObjectName(ptr, name)
    }

    /// 设置启用状态
    public func setEnabled(enabled: Bool): Unit {
        checkValid()
        unsafe {
            qWidgetSetEnabled(ptr, if (enabled) {
                1
            } else {
                0
            })
        }
    }

    /// 是否启用
    public func isEnabled(): Bool {
        checkValid()
        unsafe {
            return qWidgetIsEnabled(ptr) == 1
        }
    }

    /// 设置焦点（ClickFocus 链路断开时的兜底）
    public func setFocus(): Unit {
        checkValid()
        unsafe { qWidgetSetFocus(ptr) }
    }

    /// 设置焦点策略（0=NoFocus 1=TabFocus 2=ClickFocus 3=StrongFocus 4=WheelFocus）
    public func setFocusPolicy(policy: Int32): Unit {
        checkValid()
        unsafe { qWidgetSetFocusPolicy(ptr, policy) }
    }

    /// 是否有焦点
    public func hasFocus(): Bool {
        checkValid()
        unsafe { return qWidgetHasFocus(ptr) == 1 }
    }

    /// 设置可见性
    public func setVisible(visible: Bool): Unit {
        checkValid()
        unsafe {
            qWidgetSetVisible(ptr, if (visible) {
                1
            } else {
                0
            })
        }
    }

    /// 是否可见
    public func isVisible(): Bool {
        checkValid()
        unsafe {
            return qWidgetIsVisible(ptr) == 1
        }
    }

    /// 设置工具提示
    public func setToolTip(toolTip: String): Unit {
        checkValid()
        unsafe {
            let cstr = LibC.mallocCString(toolTip)
            qWidgetSetToolTip(ptr, cstr)
            LibC.free(cstr)
        }
    }

    /// 设置最小尺寸
    public func setMinimumSize(width: Int32, height: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetSetMinimumSize(ptr, width, height)
        }
    }

    /// 设置最大尺寸
    public func setMaximumSize(width: Int32, height: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetSetMaximumSize(ptr, width, height)
        }
    }

    /// 设置尺寸策略（水平/垂直），参数为 SizePolicy 常量，如 SizePolicy.Expanding
    public func setSizePolicy(horizontal: Int32, vertical: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetSetSizePolicy(ptr, horizontal, vertical)
        }
    }

    /// 设置尺寸策略（水平/垂直相同），参数为 SizePolicy 常量
    public func setSizePolicy(both: Int32): Unit {
        setSizePolicy(both, both)
    }

    /// 获取水平尺寸策略（返回 SizePolicy 常量值）
    public func sizePolicyHorizontal(): Int32 {
        checkValid()
        unsafe {
            return qWidgetSizePolicyH(ptr)
        }
    }

    /// 获取垂直尺寸策略（返回 SizePolicy 常量值）
    public func sizePolicyVertical(): Int32 {
        checkValid()
        unsafe {
            return qWidgetSizePolicyV(ptr)
        }
    }

    /// 获取宽度
    public func width(): Int32 {
        checkValid()
        unsafe {
            return qWidgetWidth(ptr)
        }
    }

    /// 获取高度
    public func height(): Int32 {
        checkValid()
        unsafe {
            return qWidgetHeight(ptr)
        }
    }

    /// 更新窗口
    public func update(): Unit {
        checkValid()
        unsafe {
            qWidgetUpdate(ptr)
        }
    }

    /// 重绘窗口
    public func repaint(): Unit {
        checkValid()
        unsafe {
            qWidgetRepaint(ptr)
        }
    }

    /// DPI感知的调整窗口大小（逻辑像素）
    public func resizeDp(logicalWidth: Int32, logicalHeight: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetResize(ptr, QScreen.logicalToPhysical(logicalWidth), QScreen.logicalToPhysical(logicalHeight))
        }
    }

    /// DPI感知的设置最小尺寸（逻辑像素）
    public func setMinimumSizeDp(logicalWidth: Int32, logicalHeight: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetSetMinimumSize(ptr, QScreen.logicalToPhysical(logicalWidth), QScreen.logicalToPhysical(logicalHeight))
        }
    }

    /// DPI感知的设置最大尺寸（逻辑像素）
    public func setMaximumSizeDp(logicalWidth: Int32, logicalHeight: Int32): Unit {
        checkValid()
        unsafe {
            qWidgetSetMaximumSize(ptr, QScreen.logicalToPhysical(logicalWidth), QScreen.logicalToPhysical(logicalHeight))
        }
    }

    /// 设置控件销毁回调
    public func setOnDestroyed(callback: VoidCallback): Unit {
        checkValid()
        unsafe {
            qWidgetConnectDestroyed(ptr, callback)
        }
    }

    /// 设置控件销毁回调（可捕获局部变量；P1c 闭包捕获）
    /// 闭包注册到对象名下，close() 时自动注销，避免注册表滞留
    public func setOnDestroyedCapture(callback: () -> Unit): Unit {
        checkValid()
        let id = registerObjectVoidCallback(ptr, callback)
        unsafe {
            qWidgetConnectDestroyedId(ptr, id)
        }
    }

    /// 断开控件销毁信号
    public func disconnectDestroyed(): Unit {
        if (ptr != 0) {
            unsafe {
                qWidgetDisconnectDestroyed(ptr)
            }
        }
    }

    /// 设置窗口关闭回调（可捕获局部变量；事件过滤器拦截 QEvent::Close）
    /// 返回注册表 id，断开连接时传给 disconnectClose 以清理闭包注册
    public func setOnCloseCapture(callback: () -> Unit): Int64 {
        checkValid()
        let id = registerObjectVoidCallback(ptr, callback)
        unsafe {
            qWidgetConnectCloseId(ptr, id)
        }
        return id
    }

    /// 断开窗口关闭回调
    public func disconnectClose(callbackId: Int64): Unit {
        let objectPtr = ptr
        if (objectPtr != 0) {
            unsafe {
                qWidgetDisconnectClose(objectPtr)
            }
        }
        if (callbackId != 0) {
            unregisterObjectVoidCallback(objectPtr, callbackId)
        }
    }

    /// 断开该控件的全部信号（destroyed）
    public func disconnect(): Unit {
        disconnectDestroyed()
    }
}

// ============================================================
// WindowFlags - 窗口标志常量
// ============================================================

/// Qt::WindowType / Qt::WindowFlags 常量
///
/// **取值以 Qt 头文件为准**（`QtCore/qnamespace.h` 的 `enum WindowType` / `WindowFlags`，
/// 本库对照 Qt 6.9.1 逐个核对）。历史版本里 `WindowStaysOnTopHint` 等 4 个常量写成了自造值，
/// 与 Qt 不符（`setWindowFlags(WindowFlags.WindowStaysOnTopHint)` 实际请求的是"标题提示"），已修正。
public class WindowFlags {
    // ---- WindowType ----
    public static let Widget: Int32 = 0 // 0x00000000（Qt 默认：有父即子控件，无父即窗口）
    public static let Window: Int32 = 1 // 0x00000001
    public static let Dialog: Int32 = 2 // 0x00000002
    public static let Popup: Int32 = 9 // 0x00000008 | Window
    public static let Tool: Int32 = 10 // Popup | Dialog：小型工具窗，不在任务栏显示
    public static let ToolTip: Int32 = 12 // Popup | Sheet：提示窗（无边框、不抢焦点）

    // ---- WindowFlags ----
    public static let FramelessWindowHint: Int32 = 2048 // 0x00000800：无系统边框（无边框卡片必需）
    public static let WindowTitleHint: Int32 = 4096 // 0x00001000
    public static let WindowStaysOnTopHint: Int32 = 262144 // 0x00040000：置顶（★ 旧值 4096 是 WindowTitleHint）
    public static let WindowMinimizeButtonHint: Int32 = 16384 // 0x00004000（★ 旧值 8）
    public static let WindowMaximizeButtonHint: Int32 = 32768 // 0x00008000（★ 旧值 16）
    public static let WindowCloseButtonHint: Int32 = 134217728 // 0x08000000（★ 旧值 32）
    public static let WindowTransparentForInput: Int32 = 524288 // 0x00080000：鼠标穿透
    public static let WindowDoesNotAcceptFocus: Int32 = 2097152 // 0x00200000：不接受焦点
}

/// Qt::WidgetAttribute 常量（Qt6 起定义在 `QtCore/qnamespace.h`）
///
/// 与 `WindowFlags` 配套：无边框窗口只有再加上 `TranslucentBackground`，
/// 圆角/阴影之外的区域才会真透明（否则四角会被窗口底色填满）。
public class WidgetAttribute {
    public static let TransparentForMouseEvents: Int32 = 51 // WA_TransparentForMouseEvents
    public static let QuitOnClose: Int32 = 76 // WA_QuitOnClose：该窗口关闭是否参与"最后一个窗口关闭即退出"

    /// WA_StyledBackground：**让 QSS 的 background 真正绘制**
    ///
    /// 纯 `QWidget`（非 QLabel/QPushButton 这类"有自己 paintEvent 的标准控件"）不会自动画
    /// 样式表背景；配合 `WA_TranslucentBackground` 时表现为"窗口在、位置对、但背景全透明"——
    /// 只剩里面的文字/图标，看着就像"提示没显示"（M5 实测踩到，用 PrintWindow 抓图确认）。
    public static let StyledBackground: Int32 = 93 // WA_StyledBackground
    public static let ShowWithoutActivating: Int32 = 98 // WA_ShowWithoutActivating：显示时不抢焦点
    public static let TranslucentBackground: Int32 = 120 // WA_TranslucentBackground：背景可透明（圆角前提）
}
