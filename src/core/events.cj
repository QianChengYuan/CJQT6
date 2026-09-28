package cjqt6.core

import std.collection.HashMap
import std.sync.Mutex

// ============================================================
// 事件处理 FFI声明
// ============================================================

// EventWidget 创建和管理
foreign func qEventWidgetCreate(): Int64

foreign func qEventWidgetGetPtr(id: Int64): Int64

foreign func qEventWidgetDelete(ptr: Int64): Unit

// 鼠标事件回调 (button/buttons, x, y)
foreign func qEventWidgetSetOnMousePress(ptr: Int64, callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit

foreign func qEventWidgetSetOnMouseMove(ptr: Int64, callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit

foreign func qEventWidgetSetOnMouseRelease(ptr: Int64, callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit

// 键盘事件回调 (key, modifiers, unicode)
foreign func qEventWidgetSetOnKeyPress(ptr: Int64, callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit

foreign func qEventWidgetSetOnKeyRelease(ptr: Int64, callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit

// 绘制事件回调 (painterPtr)
foreign func qEventWidgetSetOnPaint(ptr: Int64, callback: CFunc<(Int64) -> Unit>): Unit

// 绘制「捕获版」：dispatcher 收到 (widgetPtr, painterPtr)
foreign func qEventWidgetSetOnPaintCapture(ptr: Int64, dispatcher: CFunc<(Int64, Int64) -> Unit>): Unit

// 滚轮事件回调 (delta, x, y)
foreign func qEventWidgetSetOnWheel(ptr: Int64, callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit

// 滚轮「捕获版」回调设置（dispatcher 首参为控件指针，作为闭包表的 key）
foreign func qEventWidgetSetOnWheelCapture(ptr: Int64, dispatcher: CFunc<(Int64, Int32, Int32, Int32) -> Unit>): Unit

// 回调清理函数
foreign func qEventWidgetClearPaintCallback(ptr: Int64): Unit

foreign func qEventWidgetClearWheelCallback(ptr: Int64): Unit

// 合成滚轮事件投递（自动化测试 / 脚本驱动用：无真实鼠标输入时驱动滚轮逻辑）
foreign func qEventWidgetSendWheel(ptr: Int64, delta: Int32, x: Int32, y: Int32): Unit

foreign func qEventWidgetClearMousePressCallback(ptr: Int64): Unit

foreign func qEventWidgetClearMouseMoveCallback(ptr: Int64): Unit

foreign func qEventWidgetClearMouseReleaseCallback(ptr: Int64): Unit

foreign func qEventWidgetClearKeyPressCallback(ptr: Int64): Unit

foreign func qEventWidgetClearKeyReleaseCallback(ptr: Int64): Unit

foreign func qEventWidgetClearAllCallbacks(ptr: Int64): Unit

foreign func qEventWidgetSetFocus(ptr: Int64): Unit

// 鼠标按钮常量
foreign func qMouseButtonLeft(): Int32

foreign func qMouseButtonRight(): Int32

foreign func qMouseButtonMiddle(): Int32

// 键盘按键常量
foreign func qKeyEscape(): Int32

foreign func qKeyTab(): Int32

foreign func qKeyBackspace(): Int32

foreign func qKeyReturn(): Int32

foreign func qKeyEnter(): Int32

foreign func qKeyInsert(): Int32

foreign func qKeyDelete(): Int32

foreign func qKeyPause(): Int32

foreign func qKeyPrint(): Int32

foreign func qKeyHome(): Int32

foreign func qKeyEnd(): Int32

foreign func qKeyLeft(): Int32

foreign func qKeyUp(): Int32

foreign func qKeyRight(): Int32

foreign func qKeyDown(): Int32

foreign func qKeyPageUp(): Int32

foreign func qKeyPageDown(): Int32

foreign func qKeyShift(): Int32

foreign func qKeyControl(): Int32

foreign func qKeyMeta(): Int32

foreign func qKeyAlt(): Int32

foreign func qKeyCapsLock(): Int32

foreign func qKeyNumLock(): Int32

foreign func qKeyScrollLock(): Int32

foreign func qKeyF1(): Int32

foreign func qKeyF2(): Int32

foreign func qKeyF3(): Int32

foreign func qKeyF4(): Int32

foreign func qKeyF5(): Int32

foreign func qKeyF6(): Int32

foreign func qKeyF7(): Int32

foreign func qKeyF8(): Int32

foreign func qKeyF9(): Int32

foreign func qKeyF10(): Int32

foreign func qKeyF11(): Int32

foreign func qKeyF12(): Int32

foreign func qKeySpace(): Int32

// 修饰键常量
foreign func qModifierShift(): Int32

foreign func qModifierControl(): Int32

foreign func qModifierAlt(): Int32

foreign func qModifierMeta(): Int32

// ============================================================
// 鼠标按钮常量类
// ============================================================
public class MouseButton {
    public static func left(): Int32 {
        unsafe { qMouseButtonLeft() }
    }

    public static func right(): Int32 {
        unsafe { qMouseButtonRight() }
    }

    public static func middle(): Int32 {
        unsafe { qMouseButtonMiddle() }
    }
}

// ============================================================
// 键盘按键常量类
// ============================================================
public class Key {
    public static func escape(): Int32 {
        unsafe { qKeyEscape() }
    }
    public static func tab(): Int32 {
        unsafe { qKeyTab() }
    }
    public static func backspace(): Int32 {
        unsafe { qKeyBackspace() }
    }
    public static func enter(): Int32 {
        unsafe { qKeyReturn() }
    }
    public static func returnKey(): Int32 {
        unsafe { qKeyEnter() }
    }
    public static func insert(): Int32 {
        unsafe { qKeyInsert() }
    }
    public static func delete(): Int32 {
        unsafe { qKeyDelete() }
    }
    public static func pause(): Int32 {
        unsafe { qKeyPause() }
    }
    public static func print(): Int32 {
        unsafe { qKeyPrint() }
    }
    public static func home(): Int32 {
        unsafe { qKeyHome() }
    }
    public static func end(): Int32 {
        unsafe { qKeyEnd() }
    }
    public static func left(): Int32 {
        unsafe { qKeyLeft() }
    }
    public static func up(): Int32 {
        unsafe { qKeyUp() }
    }
    public static func right(): Int32 {
        unsafe { qKeyRight() }
    }
    public static func down(): Int32 {
        unsafe { qKeyDown() }
    }
    public static func pageUp(): Int32 {
        unsafe { qKeyPageUp() }
    }
    public static func pageDown(): Int32 {
        unsafe { qKeyPageDown() }
    }
    public static func shift(): Int32 {
        unsafe { qKeyShift() }
    }
    public static func control(): Int32 {
        unsafe { qKeyControl() }
    }
    public static func meta(): Int32 {
        unsafe { qKeyMeta() }
    }
    public static func alt(): Int32 {
        unsafe { qKeyAlt() }
    }
    public static func capsLock(): Int32 {
        unsafe { qKeyCapsLock() }
    }
    public static func numLock(): Int32 {
        unsafe { qKeyNumLock() }
    }
    public static func scrollLock(): Int32 {
        unsafe { qKeyScrollLock() }
    }
    public static func space(): Int32 {
        unsafe { qKeySpace() }
    }

    // F键
    public static func f1(): Int32 {
        unsafe { qKeyF1() }
    }
    public static func f2(): Int32 {
        unsafe { qKeyF2() }
    }
    public static func f3(): Int32 {
        unsafe { qKeyF3() }
    }
    public static func f4(): Int32 {
        unsafe { qKeyF4() }
    }
    public static func f5(): Int32 {
        unsafe { qKeyF5() }
    }
    public static func f6(): Int32 {
        unsafe { qKeyF6() }
    }
    public static func f7(): Int32 {
        unsafe { qKeyF7() }
    }
    public static func f8(): Int32 {
        unsafe { qKeyF8() }
    }
    public static func f9(): Int32 {
        unsafe { qKeyF9() }
    }
    public static func f10(): Int32 {
        unsafe { qKeyF10() }
    }
    public static func f11(): Int32 {
        unsafe { qKeyF11() }
    }
    public static func f12(): Int32 {
        unsafe { qKeyF12() }
    }

    // 字母键 (ASCII码)
    public static func a(): Int32 {
        65
    }
    public static func b(): Int32 {
        66
    }
    public static func c(): Int32 {
        67
    }
    public static func d(): Int32 {
        68
    }
    public static func e(): Int32 {
        69
    }
    public static func f(): Int32 {
        70
    }
    public static func g(): Int32 {
        71
    }
    public static func h(): Int32 {
        72
    }
    public static func i(): Int32 {
        73
    }
    public static func j(): Int32 {
        74
    }
    public static func k(): Int32 {
        75
    }
    public static func l(): Int32 {
        76
    }
    public static func m(): Int32 {
        77
    }
    public static func n(): Int32 {
        78
    }
    public static func o(): Int32 {
        79
    }
    public static func p(): Int32 {
        80
    }
    public static func q(): Int32 {
        81
    }
    public static func r(): Int32 {
        82
    }
    public static func s(): Int32 {
        83
    }
    public static func t(): Int32 {
        84
    }
    public static func u(): Int32 {
        85
    }
    public static func v(): Int32 {
        86
    }
    public static func w(): Int32 {
        87
    }
    public static func x(): Int32 {
        88
    }
    public static func y(): Int32 {
        89
    }
    public static func z(): Int32 {
        90
    }

    // 数字键
    public static func num0(): Int32 {
        48
    }
    public static func num1(): Int32 {
        49
    }
    public static func num2(): Int32 {
        50
    }
    public static func num3(): Int32 {
        51
    }
    public static func num4(): Int32 {
        52
    }
    public static func num5(): Int32 {
        53
    }
    public static func num6(): Int32 {
        54
    }
    public static func num7(): Int32 {
        55
    }
    public static func num8(): Int32 {
        56
    }
    public static func num9(): Int32 {
        57
    }
}

// ============================================================
// 修饰键常量类
// ============================================================
public class Modifier {
    public static func shift(): Int32 {
        unsafe { qModifierShift() }
    }
    public static func control(): Int32 {
        unsafe { qModifierControl() }
    }
    public static func alt(): Int32 {
        unsafe { qModifierAlt() }
    }
    public static func meta(): Int32 {
        unsafe { qModifierMeta() }
    }

    // 检查是否包含Shift
    public static func hasShift(modifiers: Int32): Bool {
        (modifiers & shift()) != 0
    }

    // 检查是否包含Ctrl
    public static func hasControl(modifiers: Int32): Bool {
        (modifiers & control()) != 0
    }

    // 检查是否包含Alt
    public static func hasAlt(modifiers: Int32): Bool {
        (modifiers & alt()) != 0
    }

    // 检查是否包含Meta
    public static func hasMeta(modifiers: Int32): Bool {
        (modifiers & meta()) != 0
    }
}

// ============================================================
// 滚轮「捕获版」回调注册表（缺口 G11）
// ------------------------------------------------------------
// CFunc 不能捕获局部变量，因此 setOnWheel(callback: CFunc<...>) 的闭包只能访问全局变量。
// setOnWheelCapture 接受普通闭包：按控件指针登记在下表，native 侧只保存顶层调度器；
// 滚轮事件到达时以控件指针为 key 回调调度器，调度器查表调用闭包。
// 闭包随控件 close() 注销（见 QEventWidget.close），避免对象图滞留。
// 锁内只取出闭包、锁外调用：回调体内再注册/注销不会重入死锁。
// ============================================================

private let gWheelHandlers = HashMap<Int64, (Int32, Int32, Int32) -> Unit>()
private let gWheelHandlersLock = Mutex()
private let gWheelDispatcher: CFunc<(Int64, Int32, Int32, Int32) -> Unit> = {
    key: Int64, delta: Int32, x: Int32, y: Int32 =>
        var cb: ?((Int32, Int32, Int32) -> Unit) = None
        synchronized(gWheelHandlersLock) {
            cb = gWheelHandlers.get(key)
        }
        match (cb) {
            case Some(f) => f(delta, x, y)
            case None => ()
        }
}

// ============================================================
// QEventWidget - 支持事件的Widget
// ============================================================
// 绘制「捕获版」注册表：与滚轮捕获版同一套路 —— native 只存一个顶层调度器，
// 绘制时把**控件指针 + painter 指针**一起回传，调度器按控件指针查表调用闭包。
// 这是"多实例各自自绘"的前提（`setOnPaint` 的 CFunc 拿不到控件身份，只能全库共用一个回调）。
private let gPaintHandlers = HashMap<Int64, (Int64, Int64) -> Unit>()
private let gPaintHandlersLock = Mutex()
private let gPaintDispatcher: CFunc<(Int64, Int64) -> Unit> = {
    key: Int64, painterPtr: Int64 =>
        var cb: ?((Int64, Int64) -> Unit) = None
        synchronized(gPaintHandlersLock) {
            cb = gPaintHandlers.get(key)
        }
        match (cb) {
            case Some(f) => f(key, painterPtr)
            case None => ()
        }
}

public class QEventWidget <: QtWidget {
    private let id: Int64
    private var ptr: Int64 = 0
    private var closed: Bool = false

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            id = qEventWidgetCreate()
            ptr = qEventWidgetGetPtr(id)
            if (ptr == 0) {
                throw CreateFailedException("QEventWidget 创建失败")
            }
        }
        trackObject(ptr)
    }

    public func getPtr(): Int64 {
        ptr
    }

    public func getId(): Int64 {
        id
    }

    /// 是否已关闭（资源已释放）
    public func isClosed(): Bool {
        closed
    }

    /// 检查对象有效性（未关闭且指针有效）
    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// 检查有效性，无效时抛出异常
    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    /// throws: NullPointerException 空指针访问时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("QEventWidget 已经被释放")
        }
        if (ptr == 0) {
            throw NullPointerException("QEventWidget 指针为空")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QEventWidget 底层 Qt 对象已失效")
        }
    }

    /// 关闭资源，释放Qt对象（幂等）
    public func close(): Unit {
        if (!closed && ptr != 0) {
            // 注销本控件名下的滚轮/绘制捕获闭包（无论底层对象是否还活着，都要避免闭包滞留注册表）
            synchronized(gWheelHandlersLock) {
                gWheelHandlers.remove(ptr)
            }
            synchronized(gPaintHandlersLock) {
                gPaintHandlers.remove(ptr)
            }
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qEventWidgetClearAllCallbacks(ptr)
                qEventWidgetDelete(ptr)
            }
            ptr = 0
            closed = true
        }
    }

    public func delete(): Unit {
        close()
    }

    // ========== 继承自QWidget的方法 ==========

    public func show(): Unit {
        unsafe {
            qWidgetShow(ptr)
        }
    }

    public func hide(): Unit {
        unsafe {
            qWidgetHide(ptr)
        }
    }

    public func setTitle(title: String): Unit {
        unsafe {
            var cstr = LibC.mallocCString(title)
            qWidgetSetTitle(ptr, cstr)
            LibC.free(cstr)
        }
    }

    public func resize(width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetResize(ptr, width, height)
        }
    }

    public func setGeometry(x: Int32, y: Int32, width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetSetGeometry(ptr, x, y, width, height)
        }
    }

    public func setLayout(layoutPtr: Int64): Unit {
        unsafe {
            qWidgetSetLayout(ptr, layoutPtr)
        }
    }

    // ========== 通用控件能力（与 QWidget 对齐，见 docs/internal/cjmonitor-findings.md P0-2） ==========
    // 说明：本类是自绘（setOnPaint）的唯一入口，此前缺少尺寸/样式/可见性能力，
    // 导致自绘画布无法设最小尺寸、无法取自身宽高做坐标换算。以下方法复用
    // native 既有的 qWidget* 导出（声明集中在 core/common.cj），无需改桥接层。

    /// 设置样式表
    public func setStyleSheet(styleSheet: String): Unit {
        unsafe {
            let cstr = LibC.mallocCString(styleSheet)
            qWidgetSetStyleSheet(ptr, cstr)
            LibC.free(cstr)
        }
    }

    /// 设置 objectName（QSS 的 `#id` 选择器依赖它）
    public func setObjectName(name: String): Unit {
        withCString(name) {c => unsafe { qWidgetSetObjectName(ptr, c) }}
    }

    /// 获取样式表
    public func styleSheet(): String {
        unsafe {
            let cstr = qWidgetStyleSheet(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 设置最小尺寸（自绘控件必须设下限，否则放入布局会被压扁）
    public func setMinimumSize(width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetSetMinimumSize(ptr, width, height)
        }
    }

    /// 设置最大尺寸
    public func setMaximumSize(width: Int32, height: Int32): Unit {
        unsafe {
            qWidgetSetMaximumSize(ptr, width, height)
        }
    }

    /// 设置可见性
    public func setVisible(visible: Bool): Unit {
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
        unsafe {
            return qWidgetIsVisible(ptr) == 1
        }
    }

    /// 设置启用状态
    public func setEnabled(enabled: Bool): Unit {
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
        unsafe {
            return qWidgetIsEnabled(ptr) == 1
        }
    }

    /// 当前宽度（像素）。自绘回调内做坐标换算时取画布宽度
    public func width(): Int32 {
        unsafe {
            qWidgetWidth(ptr)
        }
    }

    /// 当前高度（像素）。自绘回调内做坐标换算时取画布高度
    public func height(): Int32 {
        unsafe {
            qWidgetHeight(ptr)
        }
    }

    // ========== 鼠标事件 ==========

    public func setOnMousePress(callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnMousePress(ptr, callback)
        }
    }

    public func setOnMouseMove(callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnMouseMove(ptr, callback)
        }
    }

    public func setOnMouseRelease(callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnMouseRelease(ptr, callback)
        }
    }

    // ========== 键盘事件 ==========

    public func setOnKeyPress(callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnKeyPress(ptr, callback)
        }
    }

    public func setOnKeyRelease(callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnKeyRelease(ptr, callback)
        }
    }

    // ========== 绘制事件 ==========

    public func setOnPaint(callback: CFunc<(Int64) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnPaint(ptr, callback)
        }
    }

    /// 立即重绘（同步调用 `paintEvent`）
    ///
    /// 与 `update()`（异步、排队等事件循环）相对：自测里没有事件循环，只有 `repaint()`
    /// 才能同步拿到"画过一帧"的结果（配合绘制计数断言）。
    public func repaint(): Unit {
        checkValid()
        unsafe { qWidgetRepaint(ptr) }
    }

    /// 设置控件/窗口属性（`WidgetAttribute.*`）
    ///
    /// `QtWidgetCore` 接口里放不下这个方法（带可选命名参数，仓颉不允许出现在抽象函数里），
    /// 故各类自带一份；语义与 `QWidget.setAttribute` 完全一致。
    public func setAttribute(attribute: Int32, on!: Bool = true): Unit {
        checkValid()
        unsafe {
            qWidgetSetAttribute(ptr, attribute, if (on) {
                1
            } else {
                0
            })
        }
    }

    /// 绘制回调（**可捕获局部变量**版）：参数依次为 `widgetPtr`、`painterPtr`
    ///
    /// 与 `setOnPaint` 的区别：闭包可以捕获局部变量（例如"这个控件自己的配色/数据"），
    /// 因而是**多实例自绘**的唯一可行途径 —— `setOnPaint` 的 CFunc 只有一个 painter 指针，
    /// 无法区分"现在是哪个实例在画"，多个同类控件只能共用一个全局回调（见 G19）。
    /// 闭包按控件登记，控件 `close()`/被销毁时自动注销。
    public func setOnPaintCapture(callback: (Int64, Int64) -> Unit): Unit {
        checkValid()
        synchronized(gPaintHandlersLock) {
            gPaintHandlers[ptr] = callback
        }
        unsafe { qEventWidgetSetOnPaintCapture(ptr, gPaintDispatcher) }
    }

    // ========== 滚轮事件 ==========

    /// 滚轮回调（CFunc 版；闭包不能捕获局部变量，需要捕获时用 `setOnWheelCapture`）
    ///
    /// 参数依次为：滚轮垂直增量 delta（上滚为正、下滚为负，通常 ±120 的倍数）、事件位置 x、y。
    ///
    /// **装了回调即视为该控件自行处理滚轮**：事件会被 accept，不再冒泡到父级滚动区
    /// （适合 Ctrl+滚轮缩放自绘图表这类场景）；未装回调时保持 Qt 默认行为
    /// （ignore → 由父级处理，例如 QScrollArea 滚动）。
    public func setOnWheel(callback: CFunc<(Int32, Int32, Int32) -> Unit>): Unit {
        unsafe {
            qEventWidgetSetOnWheel(ptr, callback)
        }
    }

    /// 滚轮回调（**可捕获局部变量**版）
    ///
    /// 与 `setOnWheel` 的唯一区别是闭包可以捕获局部变量（如当前缩放级别、数据源 id），
    /// 不必再自建"指针 → 上下文"全局表；两者可同时设置（都会按注册顺序被调用，CFunc 在前）。
    /// 闭包按控件指针登记，控件 `close()` 时自动注销。
    ///
    /// 参数与 `setOnWheel` 相同：delta、x、y。
    public func setOnWheelCapture(callback: (Int32, Int32, Int32) -> Unit): Unit {
        checkValid()
        synchronized(gWheelHandlersLock) {
            gWheelHandlers[ptr] = callback
        }
        unsafe { qEventWidgetSetOnWheelCapture(ptr, gWheelDispatcher) }
    }

    /// 投递一个合成滚轮事件给本控件（自动化测试 / 脚本驱动用）
    ///
    /// 用于在没有真实鼠标输入时驱动滚轮逻辑（如缩放、滚动断言）。
    /// 走 `QCoreApplication::sendEvent`，与桥接层鼠标钩子合成事件的方式一致。
    public func sendWheel(delta: Int32, x: Int32, y: Int32): Unit {
        unsafe { qEventWidgetSendWheel(ptr, delta, x, y) }
    }

    // ========== 清除回调方法 ==========

    public func clearPaintCallback(): Unit {
        unsafe { qEventWidgetClearPaintCallback(ptr) }
    }

    /// 清除滚轮回调（直连与捕获版一并清除）
    public func clearWheelCallback(): Unit {
        synchronized(gWheelHandlersLock) {
            gWheelHandlers.remove(ptr)
        }
        unsafe { qEventWidgetClearWheelCallback(ptr) }
    }

    public func clearMousePressCallback(): Unit {
        unsafe { qEventWidgetClearMousePressCallback(ptr) }
    }

    public func clearMouseMoveCallback(): Unit {
        unsafe { qEventWidgetClearMouseMoveCallback(ptr) }
    }

    public func clearMouseReleaseCallback(): Unit {
        unsafe { qEventWidgetClearMouseReleaseCallback(ptr) }
    }

    public func clearKeyPressCallback(): Unit {
        unsafe { qEventWidgetClearKeyPressCallback(ptr) }
    }

    public func clearKeyReleaseCallback(): Unit {
        unsafe { qEventWidgetClearKeyReleaseCallback(ptr) }
    }

    public func clearAllCallbacks(): Unit {
        synchronized(gWheelHandlersLock) {
            gWheelHandlers.remove(ptr)
        }
        unsafe { qEventWidgetClearAllCallbacks(ptr) }
    }

    // ========== 更新重绘 ==========

    public func update(): Unit {
        unsafe {
            qWidgetUpdate(ptr)
        }
    }

    // ========== 焦点 ==========

    public func setFocus(): Unit {
        unsafe {
            qEventWidgetSetFocus(ptr)
        }
    }
}
