package cjqt6.richwidgets

import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.widgets.*

// ============================================================
// InlineToast - 窗口内轻提示（锚点窗口的**子控件**卡片）
// ------------------------------------------------------------
// 为什么需要它：`Toast` 是**独立无边框半透明顶层窗口**
// （FramelessWindowHint + Tool + WindowStaysOnTopHint + WA_TranslucentBackground），
// 显示要经过窗口管理器合成 —— 在部分环境（远程桌面 / 多屏 / 特定驱动或合成设置）实测
// 会出现「窗口确实创建了、坐标也对、`isVisible()` 也是 true，但屏幕上就是看不到」，
// 从而表现为"点了按钮没有任何提示"。
//
// 本类把卡片做成**锚点窗口的子控件**（QLabel + QSS 圆角，走普通控件绘制路径），
// 只要锚点窗口能正常显示，它就一定看得见。代价有两点，选型时要清楚：
//   1. 卡片**不能超出锚点窗口边界**（位置在窗口内的九宫格上）；
//   2. 锚点窗口移动 / 缩放后，卡片不会自动跟随，需要应用在 resize/move 时调 `reposition()`
//      （或用 `Toast` 那种独立顶层窗口形态）。
//
// API 形状与 `Toast` 保持一致（四类型快捷入口 + 九宫格位置 + `show/close`），
// 迁移时把 `Toast.xxx(...)` 换成 `InlineToast.xxx(anchor, ...)` 即可。
//
// ★ 尺寸为什么不用 `adjustSize()`：QSS 的 padding/border 要等控件真正 show()、
//   样式 polish 完成后才参与尺寸计算，当场 `adjustSize()` 会算小 —— 于是"按右边界定位"
//   算出的位置偏右，卡片随后被撑大又被窗口右侧裁掉（demo 实测踩到）。
//   这里改用 `QFontMetrics` 精确量文本宽度来定尺寸，定位因此是确定值。
// ============================================================

/// 卡片与锚点窗口边缘的距离（像素）
let INLINE_MARGIN: Int32 = 16

/// 单行卡片高度（像素）
let INLINE_HEIGHT: Int32 = 40

/// 需要换行时的卡片高度（像素）
let INLINE_HEIGHT_WRAP: Int32 = 60

/// 卡片宽度下限 / 上限（像素）
let INLINE_MIN_WIDTH: Int32 = 168
let INLINE_MAX_WIDTH: Int32 = 420

/// 卡片左右内边距合计（由文本宽推卡片宽时用）
let INLINE_PADDING: Int32 = 32

/// 卡片根控件的 objectName（排障用：FindChild / 样式作用域）
let INLINE_CARD_OBJECT: String = "cjqt6InlineToastCard"

/// 用**应用默认字体**量文本像素宽。
///
/// 卡片 QSS 刻意不设 `font-size`，用的就是应用默认字体，因此这里量出来的一致。
/// `QFontMetrics(0)`：native 侧对空指针回落到 `QFontMetrics(QFont())`（应用默认字体）。
func inlineTextWidth(text: String): Int32 {
    let fm = QFontMetrics(0)
    let w = fm.horizontalAdvance(text)
    fm.close()
    w
}

/// 窗口内轻提示：卡片是锚点窗口的子控件，不经过窗口管理器合成
public class InlineToast {
    private let card: QLabel
    private let anchor: QtWidget
    private let kind: Int32
    private let durationMs: Int32
    private var position: Int32
    private let timer: QTimer
    // 回调延迟到 show() 注册：init 阶段成员尚未全部初始化，闭包内调用成员方法会编译不过
    private var conn: ?SignalConnection = None
    private var registered: Bool = false
    private var closed: Bool = false
    private var released: Bool = false
    private var shown: Bool = false
    /// 锚点窗口是否持有本卡片（子控件由父窗口连带销毁，故 close() 要先判存活）
    private var cardAlive: Bool = true

    /// 创建提示（默认隐藏，`show()` 后显示并开始倒计时）
    ///
    /// - anchor: 承载卡片的窗口（卡片会成为它的子控件）
    /// - message: 文案
    /// - durationMs: 停留时长（毫秒），到点自动隐藏
    /// - kind: 类型（`ToastType.*`），决定图标字形与配色
    /// - position: 位置（`ToastPosition.*` 九宫格，**窗口内**）
    /// 注：构造不检查 GUI 线程（与 `Toast` 一致）—— 只是创建控件与算位置；
    /// 真正需要 GUI 线程的是 `show()`（显示子控件、启动计时器）。
    public init(anchor: QtWidget, message: String, durationMs: Int32, kind!: Int32 = ToastType.Info,
        position!: Int32 = ToastPosition.TopRight) {
        this.anchor = anchor
        this.kind = kind
        this.durationMs = durationMs
        this.position = position
        this.card = QLabel()
        this.timer = QTimer()

        let skin = skinOf(kind)
        let text = "${skin.glyph}  ${message}"
        card.setText(text)
        card.setAlignment(Alignment.Default.value)
        // ---- 尺寸：文本宽 + 内边距（精确，不依赖 adjustSize 的时序）----
        let textW = inlineTextWidth(text)
        var w = textW + INLINE_PADDING
        if (w < INLINE_MIN_WIDTH) {
            w = INLINE_MIN_WIDTH
        }
        if (w > INLINE_MAX_WIDTH) {
            w = INLINE_MAX_WIDTH
        }
        let maxW = anchor.width() - INLINE_MARGIN * 2
        if (maxW > 80 && w > maxW) {
            w = maxW
        }
        var h = INLINE_HEIGHT
        if (textW + INLINE_PADDING > w) {
            // 宽度被夹住了，放不下就换行（高一点，避免文字被裁）
            card.setWordWrap(true)
            h = INLINE_HEIGHT_WRAP
        }
        card.setFixedSize(w, h)
        card.setObjectName(INLINE_CARD_OBJECT)
        // ★ 关键一步：变成锚点窗口的**子控件**（不是独立顶层窗口，因此不经过窗口合成）
        setWidgetParent(card.getPtr(), anchor.getPtr())
        card.setStyleSheet(
            "QLabel { background-color: ${skin.bg.css()}; border: 1px solid ${skin.border.css()};" +
                " border-radius: 8px; color: ${skin.fg.css()}; padding-left: 12px; padding-right: 12px; }")
        // ★ 必须设停留时长：QTimer 默认间隔是 0，start() 后立刻超时 ——
        //   漏了这句会表现为"卡片创建了、坐标尺寸都对，但瞬间被隐藏"（实测踩到）。
        timer.setInterval(durationMs)
        applyPosition()
    }

    // ========== 显示 / 关闭 ==========

    /// 显示并开始倒计时
    public func show(): Unit {
        checkGuiThread("InlineToast.show")
        if (closed || released || !cardAlive) {
            return
        }
        if (!registered) {
            // 回调内只做"停表 + 隐藏 + 置标志"，不得 close()/disconnect()（P1-5）
            conn = Some(timer.setOnTimeoutCapture({=> handleTimeout()}))
            registered = true
        }
        applyPosition() // 锚点尺寸可能已变
        card.show()
        // 注：本库未导出 QWidget::raise()，卡片靠"创建时机晚于锚点里的其它子控件"位于其上；
        //     若有更晚创建的同级控件盖住卡片，需要显式把它挪到下面或改用顶层 `Toast`。
        shown = true
        timer.start()
    }

    /// 立即关闭并释放（幂等；倒计时结束只隐藏，释放统一走本方法）
    public func close(): Unit {
        if (!closed) {
            timer.stop()
            if (cardAlive) {
                card.hide()
            }
            closed = true
        }
        shown = false
        release()
    }

    /// 是否正在显示（本类自己的状态位）
    public func isShown(): Bool {
        shown
    }

    /// Qt 侧是否可见（`QLabel.isVisible()`；锚点窗口不可见时子控件也不可见）
    public func isVisible(): Bool {
        cardAlive && card.isVisible()
    }

    /// 是否已结束（倒计时到点或手动 `close()`）
    public func isClosed(): Bool {
        closed
    }

    /// 运行时改位置（显示中调用会立即重排）
    public func setPosition(pos: Int32): Unit {
        position = pos
        applyPosition()
    }

    /// 重新按当前锚点窗口的尺寸/位置摆一次卡片。
    ///
    /// **锚点窗口移动或缩放后需要调用它**（子控件是相对父窗口定位的，
    /// Qt 不会自动把我们摆到"新的右上角"）。
    public func reposition(): Unit {
        if (!cardAlive) {
            return
        }
        applyPosition()
    }

    /// 位置基准窗口（只读；创建时确定）
    public func getAnchor(): QtWidget {
        anchor
    }

    // ========== 查询（自测 / 排障用） ==========

    /// 卡片左边界（相对锚点窗口）
    public func x(): Int32 {
        card.x()
    }

    /// 卡片上边界（相对锚点窗口）
    public func y(): Int32 {
        card.y()
    }

    /// 卡片宽度
    public func width(): Int32 {
        card.width()
    }

    /// 卡片高度
    public func height(): Int32 {
        card.height()
    }

    /// 当前位置常量
    public func currentPosition(): Int32 {
        position
    }

    /// 类型常量
    public func kindOf(): Int32 {
        kind
    }

    /// 文案（含图标字形前缀）
    public func message(): String {
        card.text()
    }

    /// 卡片控件指针
    public func getPtr(): Int64 {
        card.getPtr()
    }

    // ========== 内部 ==========

    /// 倒计时到点：停表 + 隐藏 + 置标志（不做任何释放，见 P1-5）
    private func handleTimeout(): Unit {
        if (!closed) {
            timer.stop()
            if (cardAlive) {
                card.hide()
            }
            closed = true
        }
        shown = false
    }

    /// 释放连接与计时器（幂等），只允许在回调之外调用
    private func release(): Unit {
        if (released) {
            return
        }
        released = true
        if (let Some(c) <- conn) {
            c.disconnect()
            conn = None
        }
        timer.close()
        if (cardAlive) {
            // 卡片是锚点窗口的子控件：父窗口先销毁时它已被连带删除，
            // 此时只能 untrack 置空，绝不能 delete（否则 double-free / UAF）
            if (isObjectAlive(card.getPtr())) {
                card.close()
            } else {
                untrackObject(card.getPtr())
            }
            cardAlive = false
        }
    }

    /// 按九宫格把卡片摆到锚点窗口内（子控件坐标系 = 相对父窗口）
    private func applyPosition(): Unit {
        let aw = anchor.width()
        let ah = anchor.height()
        card.move(toastX(0, aw, card.width(), position, INLINE_MARGIN),
            toastY(0, ah, card.height(), position, INLINE_MARGIN))
    }

    // ============================================================
    // 静态便捷入口（与 `Toast` 的形状一致：四类型 + 去重/清空）
    // ============================================================

    /// 最近一条静态提示（保持引用，避免倒计时期间被回收）
    private static var latest: ?InlineToast = None

    /// 静态入口的默认锚点（应用启动时设一次，之后调用可省略 anchor）
    private static var defaultAnchor: ?QtWidget = None

    /// 静态入口的默认位置（默认右上）
    private static var defaultPosition: Int32 = ToastPosition.TopRight

    /// 设置静态入口的默认锚点（通常是主窗口）
    public static func setDefaultAnchor(anchor: ?QtWidget): Unit {
        defaultAnchor = anchor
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

    /// 最近一条静态提示实例（自测 / 排障用）
    public static func latestInstance(): ?InlineToast {
        latest
    }

    /// 关闭并释放最近一条静态提示（幂等）
    public static func clear(): Unit {
        if (let Some(t) <- latest) {
            t.close()
        }
        latest = None
    }

    /// 显示一条普通提示（锚点用 `setDefaultAnchor` 设过的那一个）
    public static func info(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showOn(defaultAnchor, message, durationMs, ToastType.Info, resolvePosition(position))
    }

    /// 显示一条成功提示（默认锚点）
    public static func success(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showOn(defaultAnchor, message, durationMs, ToastType.Success, resolvePosition(position))
    }

    /// 显示一条警告提示（默认锚点）
    public static func warning(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showOn(defaultAnchor, message, durationMs, ToastType.Warning, resolvePosition(position))
    }

    /// 显示一条错误提示（默认锚点）
    public static func error(message: String, durationMs!: Int32 = 2000, position!: Int32 = -1): Unit {
        showOn(defaultAnchor, message, durationMs, ToastType.Error, resolvePosition(position))
    }

    /// 在指定窗口上显示一条提示（显式传锚点，无需 `setDefaultAnchor`）
    public static func showOn(anchor: QtWidget, message: String, durationMs!: Int32 = 2000,
        kind!: Int32 = ToastType.Info, position!: Int32 = -1): Unit {
        showOn(Some(anchor), message, durationMs, kind, resolvePosition(position))
    }

    /// -1 → 用静态默认位置
    private static func resolvePosition(position: Int32): Int32 {
        if (position < 0) {
            return defaultPosition
        }
        position
    }

    /// 内部：创建并显示一条提示，替换掉上一条
    private static func showOn(anchor: ?QtWidget, message: String, durationMs: Int32, kind: Int32, position: Int32): Unit {
        match (anchor) {
            case Some(a) =>
                if (let Some(prev) <- latest) {
                    prev.close()
                }
                let toast = InlineToast(a, message, durationMs, kind: kind, position: position)
                latest = Some(toast)
                toast.show()
            case None =>
                // 没设锚点就别静默失败 —— 明确告诉调用方怎么修
                eprintln(
                "[cjqt6.InlineToast] 未指定锚点窗口：先调 InlineToast.setDefaultAnchor(Some(window))，或用 InlineToast.showOn(window, message) 显式传入")
        }
    }
}
