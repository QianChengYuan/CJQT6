package cjqt6.richwidgets

import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.paint.*
import cjqt6.widgets.*

// ============================================================
// Toast - 轻提示（无边框卡片 + 九宫格定位）
// ------------------------------------------------------------
// 形态：一个**无边框顶层窗口**（FramelessWindowHint + Tool + WindowStaysOnTopHint），
// 内部用 QHBoxLayout 排「圆形图标 + 文案 + 关闭按钮」，卡片底板**自绘**（圆角 + 1px 描边）。
//
// ★ 为什么底板必须自绘（Qt 6.9.1 实测，用独立探针对比 4 种写法）：
//   `WA_TranslucentBackground` 下 Qt **不会**为纯 QWidget 绘制 QSS 的 background
//   （加不加 `WA_StyledBackground` 都一样：`grab()` 出来卡片中心是全透明的 `0x00000000`）。
//   而"不透明 + QSS"虽然能画，却把圆角变成直角；只有"自绘 paintEvent + 半透明"能同时拿到
//   圆角与真透明。自绘前的症状是"窗口在、位置对、但只剩图标和文字浮在空中"——
//   看起来就像轻提示根本没显示。
//
// 位置：九宫格（左上/上/右上/左/中/右/左下/下/右下）。
// **定位基准是"锚点控件"**（通常是应用主窗口，用 `setAnchor` / 静态 `setDefaultAnchor` 指定）——
// 轻提示是"应用内的通知"，贴在主窗口边上才符合直觉；未设锚点（或锚点已失效）时退回
// 主屏可用区域（`QScreen.primaryAvailableGeometry()`，已排除任务栏）。
//
// 线程与销毁纪律（沿用 P1-5）：
//   - `show()` 创建/显示顶层窗口，必须在 QApplication 所属线程调用（否则抛
//     `GuiThreadViolationException`）；`close()` 可在任意线程调用；
//   - **回调内只做"停表 + 隐藏 + 置标志"，绝不 `close()/disconnect()`** ——
//     那会在事件源派发过程中销毁它自己（表现为用例挂起）。释放统一走 `close()`。
// ============================================================

/// 卡片根控件的 objectName（排障用：FindChild / 样式作用域）
private let CARD_OBJECT: String = "cjqt6ToastCard"

/// 底板层（QLabel）的 objectName
private let BACKDROP_OBJECT: String = "cjqt6ToastBackdrop"

/// 卡片圆角半径（自绘底板用）
private let CARD_RADIUS: Float32 = 8.0

/// RGB 三元组（内部）
///
/// 一份数据两处用：喂 `QPainter`（`QColor(r,g,b)`）与写子控件 QSS（`rgb(r,g,b)`，Qt 样式表支持）。
struct ToastRgb {
    let r: Int32
    let g: Int32
    let b: Int32

    init(r!: Int32, g!: Int32, b!: Int32) {
        this.r = r
        this.g = g
        this.b = b
    }

    /// QSS 颜色字面量（Qt 样式表支持 `rgb(r, g, b)`，比手拼 #rrggbb 少一次进制转换）
    func css(): String {
        "rgb(${r}, ${g}, ${b})"
    }

    func color(): QColor {
        QColor(r, g, b)
    }
}

/// 默认外边距（提示窗与屏幕可用区边缘的距离，像素）
private let DEFAULT_MARGIN: Int32 = 24

// ============================================================
// 位置常量（九宫格）
// ============================================================

/// 轻提示显示位置（相对主屏可用区）
public class ToastPosition {
    public static let TopLeft: Int32 = 0
    public static let Top: Int32 = 1
    public static let TopRight: Int32 = 2
    public static let CenterLeft: Int32 = 3
    public static let Center: Int32 = 4
    public static let CenterRight: Int32 = 5
    public static let BottomLeft: Int32 = 6
    public static let Bottom: Int32 = 7
    public static let BottomRight: Int32 = 8

    /// 位置名（日志 / 断言信息用）
    public static func name(pos: Int32): String {
        if (pos == TopLeft) {
            return "TopLeft"
        }
        if (pos == Top) {
            return "Top"
        }
        if (pos == TopRight) {
            return "TopRight"
        }
        if (pos == CenterLeft) {
            return "CenterLeft"
        }
        if (pos == Center) {
            return "Center"
        }
        if (pos == CenterRight) {
            return "CenterRight"
        }
        if (pos == BottomLeft) {
            return "BottomLeft"
        }
        if (pos == Bottom) {
            return "Bottom"
        }
        if (pos == BottomRight) {
            return "BottomRight"
        }
        return "Unknown"
    }
}

// ============================================================
// 类型常量（图标 + 配色）
// ============================================================

/// 轻提示类型：决定图标字形与整卡配色
public class ToastType {
    public static let Info: Int32 = 0
    public static let Success: Int32 = 1
    public static let Warning: Int32 = 2
    public static let Error: Int32 = 3

    /// 类型名（日志 / 断言信息用）
    public static func name(kind: Int32): String {
        if (kind == Success) {
            return "Success"
        }
        if (kind == Warning) {
            return "Warning"
        }
        if (kind == Error) {
            return "Error"
        }
        return "Info"
    }
}

/// 一套配色 + 图标字形（内部使用）
struct ToastSkin {
    let bg: ToastRgb
    let border: ToastRgb
    let fg: ToastRgb
    let iconBg: ToastRgb
    let glyph: String
    let closeFg: ToastRgb

    init(bg!: ToastRgb, border!: ToastRgb, fg!: ToastRgb, iconBg!: ToastRgb, glyph!: String, closeFg!: ToastRgb) {
        this.bg = bg
        this.border = border
        this.fg = fg
        this.iconBg = iconBg
        this.glyph = glyph
        this.closeFg = closeFg
    }
}

/// 取某类型的配色（浅色卡片 + 实心圆图标，与主流组件库的 message/notification 一致）
func skinOf(kind: Int32): ToastSkin {
    if (kind == ToastType.Success) {
        return ToastSkin(bg: ToastRgb(r: 240, g: 249, b: 235), border: ToastRgb(r: 225, g: 243, b: 216),
            fg: ToastRgb(r: 63, g: 102, b: 0), iconBg: ToastRgb(r: 82, g: 196, b: 26), glyph: "✓",
            closeFg: ToastRgb(r: 155, g: 179, b: 122))
    }
    if (kind == ToastType.Warning) {
        return ToastSkin(bg: ToastRgb(r: 253, g: 246, b: 236), border: ToastRgb(r: 250, g: 236, b: 216),
            fg: ToastRgb(r: 138, g: 90, b: 0), iconBg: ToastRgb(r: 250, g: 173, b: 20), glyph: "!",
            closeFg: ToastRgb(r: 194, g: 162, b: 115))
    }
    if (kind == ToastType.Error) {
        return ToastSkin(bg: ToastRgb(r: 254, g: 240, b: 240), border: ToastRgb(r: 253, g: 226, b: 226),
            fg: ToastRgb(r: 168, g: 7, b: 26), iconBg: ToastRgb(r: 245, g: 34, b: 45), glyph: "✕",
            closeFg: ToastRgb(r: 201, g: 138, b: 143))
    }
    return ToastSkin(bg: ToastRgb(r: 244, g: 244, b: 245), border: ToastRgb(r: 233, g: 233, b: 235),
        fg: ToastRgb(r: 48, g: 49, b: 51), iconBg: ToastRgb(r: 144, g: 147, b: 153), glyph: "i",
        closeFg: ToastRgb(r: 168, g: 171, b: 178))
}

// 九宫格的"横向 / 纵向"归属判定
func isLeftSide(pos: Int32): Bool {
    pos == ToastPosition.TopLeft || pos == ToastPosition.CenterLeft || pos == ToastPosition.BottomLeft
}

func isRightSide(pos: Int32): Bool {
    pos == ToastPosition.TopRight || pos == ToastPosition.CenterRight || pos == ToastPosition.BottomRight
}

func isTopSide(pos: Int32): Bool {
    pos == ToastPosition.TopLeft || pos == ToastPosition.Top || pos == ToastPosition.TopRight
}

func isBottomSide(pos: Int32): Bool {
    pos == ToastPosition.BottomLeft || pos == ToastPosition.Bottom || pos == ToastPosition.BottomRight
}

/// 按位置算左上角 x（可用区 ax..ax+aw，卡片宽 w）
func toastX(ax: Int32, aw: Int32, w: Int32, pos: Int32, margin: Int32): Int32 {
    if (isLeftSide(pos)) {
        return ax + margin
    }
    if (isRightSide(pos)) {
        return ax + aw - w - margin
    }
    ax + (aw - w) / 2
}

/// 按位置算左上角 y
func toastY(ay: Int32, ah: Int32, h: Int32, pos: Int32, margin: Int32): Int32 {
    if (isTopSide(pos)) {
        return ay + margin
    }
    if (isBottomSide(pos)) {
        return ay + ah - h - margin
    }
    ay + (ah - h) / 2
}

// ============================================================
// Toast
// ============================================================

/// 轻提示：无边框卡片，倒计时结束后自动消失，可指定九宫格位置
///
/// **线程要求**：`show()` 会创建并显示**顶层窗口**，必须在 `QApplication` 所属线程调用
/// （非 GUI 线程抛 `GuiThreadViolationException`）；`close()` 可在任意线程调用
/// （桥接层按线程归属决定「立即 delete」或 `deleteLater`，见 `native/includes/bridge_delete.h`）。
public class Toast {
    /// 无边框顶层卡片（自绘底板，承载图标 / 文案 / 关闭按钮）
    private let card: QEventWidget
    /// 底板层：铺满卡片的 **QLabel**，用 QSS 画圆角底
    ///
    /// 为什么底不是只靠父窗口自绘：实测（用户机器 + 纯 C++ 探针对照）父窗口的
    /// `paintEvent` 未必每次都被触达（子控件重绘可以独立于父控件），于是出现
    /// "只剩图标文字、没有底板"甚至"看不到卡片"。把底交给**标准控件 QLabel** 后，
    /// 它与卡片里的文字走同一条绘制路径 —— 文字能画出来，底板就一定能画出来。
    private let backdrop: QLabel
    private let iconLabel: QLabel
    private let textLabel: QLabel
    private let closeBtn: QPushButton
    private let timer: QTimer
    /// 显示后"补一拍"重绘用的短定时器
    ///
    /// 半透明分层窗口在 `show()` 之后，合成表面/字体度量往往要到下一个事件循环拍才就绪；
    /// 只在这一拍里 `repaint()` 可能什么都没画到（症状：窗口在、屏幕上看不到 / 要再点一下才出现）。
    /// 这里延迟一拍再补一次重绘 + 底板对齐，成本只有一次重绘。
    private let refreshTimer: QTimer
    private var refreshConn: ?SignalConnection = None
    /// 补重绘已执行步数（补 3 拍后停止）
    private var refreshSteps: Int32 = 0
    private let kind: Int32
    private let durationMs: Int32
    private let margin: Int32 = DEFAULT_MARGIN
    private var position: Int32
    /// 位置基准控件（通常是主窗口）；None 则用主屏可用区
    private var anchorWidget: ?QtWidget = None
    // 回调连接延迟到 show() 注册：init 阶段成员尚未全部初始化，
    // 闭包内调用成员方法会触发仓颉「成员未完成初始化」编译错误。
    private var conn: ?SignalConnection = None
    private var closeConn: ?SignalConnection = None
    private var registered: Bool = false
    private var closed: Bool = false
    // 连接与计时器是否已释放。释放动作**只能在回调之外**发生（见 P1-5）。
    private var released: Bool = false
    private var shown: Bool = false
    /// 底板自绘次数（自测用：断言"卡片确实画过"）
    private var paints: Int64 = 0

    /// 创建提示（默认隐藏，`show()` 后显示并开始倒计时）
    ///
    /// - message: 文案
    /// - durationMs: 停留时长（毫秒），到点自动消失
    /// - kind: 类型（`ToastType.*`），决定图标与配色
    /// - position: 位置（`ToastPosition.*` 九宫格）
    public init(message: String, durationMs: Int32, kind!: Int32 = ToastType.Info, position!: Int32 = ToastPosition.Top) {
        this.kind = kind
        this.position = position
        this.durationMs = durationMs
        this.card = QEventWidget()
        this.backdrop = QLabel()
        this.iconLabel = QLabel()
        this.textLabel = QLabel()
        this.closeBtn = QPushButton()
        this.timer = QTimer()
        this.refreshTimer = QTimer()

        // ---- 无边框顶层窗口 ----
        // Frameless：无系统边框；Tool：不进任务栏、不抢主窗口焦点；
        // StaysOnTop：压在其它窗口之上（旧版本 WindowStaysOnTopHint 常量写错，已修正为 0x40000）。
        card.setWindowFlags(WindowFlags.FramelessWindowHint | WindowFlags.Tool | WindowFlags.WindowStaysOnTopHint)
        // 半透明背景是无边框圆角的前提；ShowWithoutActivating 让弹出提示不打断用户当前输入
        // ★ 兼容模式（`setOpaqueCard(true)`）下**不设半透明**：分层窗口在部分环境只有
        //   应用在前台才被合成，会表现为"提示要先用鼠标点一下窗口才出现"（实测）。
        if (!opaqueCard) {
            card.setAttribute(WidgetAttribute.TranslucentBackground)
        }
        card.setAttribute(WidgetAttribute.ShowWithoutActivating)
        // QuitOnClose=false：提示是"附属浮层"，不能因为它还开着就让整个应用不退出
        // （否则关掉主窗口后进程仍活着、轮询继续跑）
        card.setAttribute(WidgetAttribute.QuitOnClose, on: false)
        card.setObjectName(CARD_OBJECT) // 便于排障（FindChild / 样式作用域）

        // ★ 底板自绘：半透明窗口下 Qt 不为纯 QWidget 画 QSS 背景（见文件头说明），
        //   用 capture 版绘制回调 —— 闭包可按实例捕获自己的配色，多实例不会互相画错。
        card.setOnPaintCapture({_: Int64, painterPtr: Int64 => paintCard(painterPtr)})

        // ---- 内容 ----
        // ★ 底板层先建（子控件 z 序按创建顺序 → 它在图标/文案/关闭按钮之下）
        backdrop.setObjectName(BACKDROP_OBJECT)

        let skin = skinOf(kind)
        iconLabel.setText(skin.glyph)
        iconLabel.setAlignment(Alignment.Center.value)
        iconLabel.setFixedSize(18, 18)
        textLabel.setText(message)
        textLabel.setWordWrap(true)
        textLabel.setMaximumSize(360, 600) // 长文案换行，短文案保持一行
        closeBtn.setText("✕")
        closeBtn.setFlat(true)
        closeBtn.setFixedSize(18, 18) // QPushButton 未实现 QtWidgetCore，setFixedSize 由本包显式补的那份默认实现提供

        let layout = QHBoxLayout()
        layout.setMargins(Margins(14, 10, 10, 10))
        layout.setSpacing(10)
        layout.addWidget(iconLabel)
        layout.addWidget(textLabel, 1) // 文案吃掉剩余宽度
        layout.addWidget(closeBtn)
        card.setLayout(layout.getPtr())

        timer.setInterval(durationMs)
        refreshTimer.setInterval(60) // 补一拍（见字段注释）

        // 成员全部就绪后才能调成员方法
        applyStyle()
        card.adjustSize() // 先按内容算尺寸，才能算位置
        applyPosition()
    }

    // ========== 显示 / 关闭 ==========

    /// 显示并开始倒计时（首次调用时注册自动关闭与「×」回调）
    /// throws: GuiThreadViolationException 在非 QApplication 所属线程调用时抛出
    public func show(): Unit {
        checkGuiThread("Toast.show")
        if (closed || released) {
            // 底层窗口/计时器已释放，实例不可复用
            return
        }
        if (!registered) {
            // 回调只做最小工作（见 handleTimeout / handleCloseClick）：
            // 不得 disconnect()，也不得关闭自身 QTimer
            conn = Some(timer.setOnTimeoutCapture({=> handleTimeout()}))
            closeConn = Some(closeBtn.setOnClickCapture({=> handleCloseClick()}))
            refreshConn = Some(refreshTimer.setOnTimeoutCapture({=> handleRefresh()}))
            registered = true
        }
        // ★ 尺寸/位置**在 show 之前**算好（与"已验证可见"的纯 C++ 探针同序）：
        //   半透明分层窗口在 show 之后再 resize 容易留下空的合成表面（实测探针里会放大成 640x480）。
        card.adjustSize()
        syncBackdrop() // 底板层铺满卡片
        applyPosition()
        card.show()
        syncBackdrop() // 显示后尺寸可能微调，再对齐一次
        card.repaint() // 立即画一帧，不赌 expose 事件的时序（否则可能"窗口在、内容没画"）
        card.update() // 再排一帧：真实桌面下 expose 到达后一定重画一次（分层窗口时序不稳）
        // 再补三拍（60ms / 300ms / 1s）：分层窗口的合成表面/窗口管理器映射常滞后，
        // 只在上面的同步重绘里画，容易出现"窗口在、屏幕上看不到 / 要再点一下才出现"
        refreshSteps = 0
        refreshTimer.setInterval(60)
        refreshTimer.start()
        shown = true
        timer.start()
    }

    /// 运行时改位置（显示中调用会立即重排；未显示时只记下来）
    public func setPosition(pos: Int32): Unit {
        position = pos
        applyPosition()
    }

    /// 设置位置基准控件（通常是应用主窗口）；传 `None` 恢复"相对主屏可用区"
    ///
    /// 只影响定位与断言，不改变窗口归属：提示仍是独立的无边框顶层窗口。
    /// 应用启动时设一次即可，或用静态入口 `Toast.setDefaultAnchor(...)` 全局指定。
    public func setAnchor(target: ?QtWidget): Unit {
        anchorWidget = target
        applyPosition()
    }

    /// 当前位置基准控件（未设则 None）
    public func getAnchor(): ?QtWidget {
        anchorWidget
    }

    /// 当前是否可见（`Toast` 自己的状态位）
    public func isShown(): Bool {
        shown
    }

    /// Qt 侧窗口是否可见（`QWidget.isVisible()`）
    ///
    /// 与 `isShown()` 的区别：`isShown()` 只反映我们的状态位，`isVisible()` 问的是窗口系统。
    /// 注意：卡片是**半透明分层窗口**，某些截屏方式（BitBlt 类）抓不到它 —— 自测用本方法判定
    /// "确实显示了"，而不是靠截图比对。
    public func isVisible(): Bool {
        card.isVisible()
    }

    /// 立即关闭并释放（幂等；倒计时结束不会自动释放，释放统一由调用方 / `clear()` 触发）
    /// **可在任意线程调用**：对象销毁已由桥接层按线程归属兜底（P1-5 根治）。
    public func close(): Unit {
        if (!closed) {
            timer.stop()
            card.hide()
            closed = true
        }
        shown = false
        release()
    }

    /// 是否已结束（倒计时到点或用户点了「×」都会置位）
    public func isClosed(): Bool {
        closed
    }

    // ========== 查询（自测 / 排障用） ==========

    /// 当前窗口标志（可自查无边框 / 置顶是否生效）
    public func windowFlags(): Int32 {
        card.windowFlags()
    }

    /// 是否已设为无边框
    public func isFrameless(): Bool {
        (windowFlags() & WindowFlags.FramelessWindowHint) != 0
    }

    /// 是否已设为置顶
    public func isStaysOnTop(): Bool {
        (windowFlags() & WindowFlags.WindowStaysOnTopHint) != 0
    }

    /// 当前左上角 x（屏幕坐标）
    public func x(): Int32 {
        card.x()
    }

    /// 当前左上角 y（屏幕坐标）
    public func y(): Int32 {
        card.y()
    }

    /// 卡片当前宽度
    public func width(): Int32 {
        card.width()
    }

    /// 卡片当前高度
    public func height(): Int32 {
        card.height()
    }

    /// 当前位置常量
    public func currentPosition(): Int32 {
        position
    }

    /// 当前类型常量
    public func kindOf(): Int32 {
        kind
    }

    /// 文案（自测用）
    public func message(): String {
        textLabel.text()
    }

    /// 关闭按钮（供自定义样式 / 自动化测试驱动点击）
    public func closeButton(): QPushButton {
        closeBtn
    }

    /// 卡片窗口指针（供自定义层级 / 测试）
    public func getPtr(): Int64 {
        card.getPtr()
    }

    // ========== 内部 ==========

    /// 倒计时到点：停表 + 隐藏 + 置标志。
    /// **不得**在此调用 `close()` / `disconnect()` / `timer.close()`（P1-5）。
    private func handleTimeout(): Unit {
        if (!closed) {
            timer.stop()
            card.hide()
            closed = true
        }
        shown = false
    }

    /// 补几拍：轻推 1px + 重新对齐底板 + 重绘（只做重绘/移动，不做任何释放，见 P1-5）
    ///
    /// 为什么不是简单地 `repaint()`：实测在部分环境（用户机器：浮层"点了按钮才出现"），
    /// `show()` 之后这个分层窗口不会被窗口管理器重新映射/合成 —— 此时**任何重绘都画不上去**，
    /// 必须让窗口管理器重算窗口（`move` 一次即可触发）才会显示。所以这里按 60ms / 300ms / 1s
    /// 各补一次"轻推 + 重绘"，把"需要用户点一下"这件事自动化掉。
    private func handleRefresh(): Unit {
        refreshTimer.stop()
        if (closed || released) {
            return
        }
        let (x, y) = (card.x(), card.y())
        card.move(x + 1, y) // 轻推：触发窗口管理器重算该分层窗口
        card.move(x, y)
        syncBackdrop()
        card.repaint()
        card.update()
        refreshSteps += 1
        if (refreshSteps < 3) {
            // 再排两拍（间隔递增），避免"补得太早、合成表面还没就绪"
            refreshTimer.setInterval(if (refreshSteps == 1) {
                300
            } else {
                1000
            })
            refreshTimer.start()
        }
    }

    /// 用户点「×」：同样只做停表 + 隐藏；释放留给回调之外
    private func handleCloseClick(): Unit {
        if (!closed) {
            timer.stop()
            card.hide()
            closed = true
        }
        shown = false
    }

    /// 释放连接与计时器（幂等）。**只能在回调之外调用**（P1-5）
    private func release(): Unit {
        if (released) {
            return
        }
        released = true
        if (let Some(c) <- conn) {
            c.disconnect()
            conn = None
        }
        if (let Some(c) <- closeConn) {
            c.disconnect()
            closeConn = None
        }
        timer.close()
        if (let Some(c) <- refreshConn) {
            c.disconnect()
            refreshConn = None
        }
        refreshTimer.close()
        // 先逐个关子控件、再关顶层窗口。
        // 反过来的话（只 card.close()）：子对象被父窗口连带销毁，而我们的包装只会
        // 「标记失效」、条目仍留在 native 存活表里（G14 的取舍）——长跑时存活表持续增长
        // （实测 51 轮轮询 / 10 条提示：70 → 81）。先关子控件即逐个 untrack，表保持平稳。
        backdrop.close()
        iconLabel.close()
        textLabel.close()
        closeBtn.close()
        card.close()
    }

    /// 按当前类型刷一遍配色（图标用实心圆 + 白字，文案与关闭按钮各取主题色）
    private func applyStyle(): Unit {
        let skin = skinOf(kind)
        // 底板：交给 QLabel 用 QSS 画（半透明窗口下纯 QWidget 的 QSS background 不画，
        // 但 QLabel/QPushButton 这类**标准控件**会画 —— 这正是"底板层"存在的理由）。
        // 父窗口仍保留自绘 `paintCard` 作为双保险（两者同色，视觉无差异）。
        // 兼容模式（不透明窗口）：方块卡片铺满窗口，不留透明圆角 —— 避免四角露出窗口底色
        let radius = if (opaqueCard) {
            "0px"
        } else {
            "8px"
        }
        backdrop.setStyleSheet(
            "QLabel { background-color: ${skin.bg.css()}; border: 1px solid ${skin.border.css()};" +
                " border-radius: ${radius}; }")
        iconLabel.setStyleSheet(
            "QLabel { background-color: ${skin.iconBg.css()}; color: #ffffff; border-radius: 9px;" +
                " font-size: 12px; font-weight: bold; }")
        textLabel.setStyleSheet("QLabel { color: ${skin.fg.css()}; font-size: 13px; background: transparent; }")
        closeBtn.setStyleSheet(
            "QPushButton { background: transparent; border: none; color: ${skin.closeFg.css()};" +
                " font-size: 14px; padding: 0; }" + "QPushButton:hover { color: ${skin.fg.css()}; }")
    }

    /// 自绘卡片底板：圆角矩形 + 1px 描边
    ///
    /// 借用 native 给的 painter 指针（`QPainter.fromPtr`，**不要** `close()`——那是借来的实例）；
    /// 尺寸取窗口当前大小，圆角半径与 QSS 侧保持一致。多实例各自捕获自己的配色，不会互相画错。
    private func paintCard(painterPtr: Int64): Unit {
        paints = paints + 1
        let w = card.width()
        let h = card.height()
        if (w <= 2 || h <= 2) {
            return
        }
        let skin = skinOf(kind)
        let painter = QPainter.fromPtr(painterPtr)
        painter.setRenderHint(RenderHint.Antialiasing.value)
        painter.setBrush(QBrush(skin.bg.color()))
        painter.setPen(QPen(skin.border.color()))
        // 内缩 1px：整数坐标下描边才落在像素内，圆角两侧不会被裁掉
        painter.drawRoundedRect(0, 0, w - 1, h - 1, CARD_RADIUS, CARD_RADIUS)
    }

    /// 底板自绘次数（自测用：证明"卡片确实被画过"，而不是只有子控件在画）
    public func paintCount(): Int64 {
        paints
    }

    /// 立即重绘卡片（同步；自测里没有事件循环时用，主题改色后也可主动调用）
    public func repaint(): Unit {
        card.repaint()
    }

    /// 定位基准矩形：优先锚点控件（屏幕坐标），锚点未设/已失效则退回主屏可用区
    private func anchorRect(): (Int32, Int32, Int32, Int32) {
        var target: ?QtWidget = anchorWidget
        match (target) {
            case Some(_) => ()
            case None => target = defaultAnchor
        }
        match (target) {
            case Some(w) =>
                if (w.isValid() && w.width() > 0 && w.height() > 0) {
                    return (w.x(), w.y(), w.width(), w.height())
                }
            case None => ()
        }
        QScreen.primaryAvailableGeometry()
    }

    /// 按九宫格位置把卡片移到基准矩形（锚点窗口 / 主屏可用区）的对应角/边
    private func applyPosition(): Unit {
        let (ax, ay, aw, ah) = anchorRect()
        card.move(toastX(ax, aw, card.width(), position, margin), toastY(ay, ah, card.height(), position, margin))
        syncBackdrop()
    }

    /// 让底板层铺满卡片尺寸
    ///
    /// 底板层不参与布局（否则会把图标/文案挤走），所以它的几何由卡片尺寸直接给出：
    /// 卡片尺寸一变（`adjustSize()` 前后、字体/换行变化）就要同步一次。
    private func syncBackdrop(): Unit {
        let w = card.width()
        let h = card.height()
        if (w > 0 && h > 0) {
            backdrop.move(0, 0)
            backdrop.setFixedSize(w, h)
        }
    }

    // ============================================================
    // 静态便捷入口
    // ------------------------------------------------------------
    // 把「持有最近实例」与「同内容时间窗去重」收进组件层，调用方不必自己记账。
    // 位置可逐个提示指定，也可用 setDefaultPosition 设全局默认（传 -1 表示用默认位置）。
    // ============================================================

    /// 最近一次通过静态入口显示的提示（保持引用，避免倒计时期间被回收）
    private static var latest: ?Toast = None

    /// 去重窗口内已显示过的文案（空串表示窗口已过期）
    private static var lastMessage: String = ""

    /// 去重窗口计时器
    private static var dedupTimer: ?QTimer = None

    /// 静态入口的默认位置（默认顶部居中）
    private static var defaultPosition: Int32 = ToastPosition.Top

    /// 静态入口的默认位置基准控件（通常是主窗口）；None 则用主屏可用区
    private static var defaultAnchor: ?QtWidget = None

    /// 设置静态入口的默认锚点（应用启动时设一次，之后所有提示都相对它定位）
    public static func setDefaultAnchor(anchor: ?QtWidget): Unit {
        defaultAnchor = anchor
    }

    /// 是否使用"不透明卡片窗口"（兼容模式，默认关）
    private static var opaqueCard: Bool = false

    /// 兼容模式开关：卡片窗口**不再用半透明**（`WA_TranslucentBackground`）
    ///
    /// 为什么需要它：实测（用户机器）**半透明分层窗口只有应用在前台时才被合成显示** ——
    /// 表现为"轻提示不显示，先用鼠标点一下窗口就冒出来了"。关掉半透明后卡片窗口变成普通
    /// 窗口，**任何情况下都能显示**；代价是圆角退化为直角、四角不再透明。
    /// 用法：应用启动时 `Toast.setOpaqueCard(true)` 设一次即可。
    public static func setOpaqueCard(enabled: Bool): Unit {
        opaqueCard = enabled
    }

    /// 当前是否为不透明卡片（兼容模式）
    public static func isOpaqueCard(): Bool {
        opaqueCard
    }

    /// 当前静态入口的默认锚点
    public static func getDefaultAnchor(): ?QtWidget {
        defaultAnchor
    }

    /// 设置静态入口的默认位置（`ToastPosition.*`）
    public static func setDefaultPosition(pos: Int32): Unit {
        defaultPosition = pos
    }

    /// 当前静态入口的默认位置
    public static func getDefaultPosition(): Int32 {
        defaultPosition
    }

    /// 最近一条静态提示实例（无则 None）
    ///
    /// 自测/回归用：静态入口内部会把实例收起来（`latest`），拿到它就能断言
    /// "底板自绘次数、窗口可见性、最终位置"这类只有实例才暴露的证据。
    public static func latestInstance(): ?Toast {
        latest
    }

    /// 最近一条静态提示的类型（无提示时返回 -1；自测可观测性用）
    public static func latestKind(): Int32 {
        match (latest) {
            case Some(t) => t.kindOf()
            case None => -1
        }
    }

    /// 最近一条静态提示的位置（无提示时返回 -1；自测可观测性用）
    public static func latestPosition(): Int32 {
        match (latest) {
            case Some(t) => t.currentPosition()
            case None => -1
        }
    }

    /// 显示一条普通提示
    public static func info(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showStatic(message, durationMs, ToastType.Info, resolvePosition(position))
    }

    /// 显示一条成功提示
    public static func success(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showStatic(message, durationMs, ToastType.Success, resolvePosition(position))
    }

    /// 显示一条警告提示
    public static func warning(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showStatic(message, durationMs, ToastType.Warning, resolvePosition(position))
    }

    /// 显示一条错误提示
    public static func error(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showStatic(message, durationMs, ToastType.Error, resolvePosition(position))
    }

    /// 在指定位置显示一条提示（通用入口）
    public static func showAt(message: String, position!: Int32 = -1, durationMs!: Int32 = 2000,
        kind!: Int32 = ToastType.Info): Unit {
        showStatic(message, durationMs, kind, resolvePosition(position))
    }

    /// 带内容去重的提示：同一 message 在 windowMs 内只显示一次。
    /// windowMs 到期后记录自动清空，相同文案可再次显示。
    public static func showThrottled(message: String, windowMs!: Int32 = 5000, durationMs!: Int32 = 2000,
        position!: Int32 = -1, kind!: Int32 = ToastType.Info): Unit {
        if (message == lastMessage) {
            return
        }
        lastMessage = message
        // 上一次窗口的计时器在此处（回调之外）关闭，是安全的
        if (let Some(prevTimer) <- dedupTimer) {
            prevTimer.close()
        }
        let timer = QTimer()
        timer.setInterval(windowMs)
        dedupTimer = Some(timer)
        // 只引用静态成员，不捕获局部变量。
        // 注意：回调内只复位状态、不释放任何 Qt 对象——释放统一走 close()（P1-5）。
        timer.setOnTimeoutCapture(
            {
                =>
                    lastMessage = ""
                    if (let Some(t) <- dedupTimer) {
                        t.stop()
                    }
            }
        )
        timer.start()
        showStatic(message, durationMs, kind, resolvePosition(position))
    }

    /// 关闭并释放最近一条静态提示（幂等）。
    /// 用途：退出前清理，或手动打断当前提示；同时复位去重窗口。
    public static func clear(): Unit {
        if (let Some(t) <- latest) {
            t.close()
        }
        latest = None
        if (let Some(dt) <- dedupTimer) {
            dt.stop()
            dt.close()
        }
        dedupTimer = None
        lastMessage = ""
    }

    /// -1 → 用静态默认位置
    private static func resolvePosition(position: Int32): Int32 {
        if (position < 0) {
            return defaultPosition
        }
        position
    }

    /// 内部：创建并显示一条提示，替换掉上一条
    private static func showStatic(message: String, durationMs: Int32, kind: Int32, position: Int32): Unit {
        if (let Some(prev) <- latest) {
            prev.close()
        }
        let toast = Toast(message, durationMs, kind: kind, position: position)
        latest = Some(toast)
        toast.show()
    }
}
