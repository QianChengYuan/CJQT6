package CjDash.ui

import std.collection.*
import cjqt6.core.*
import cjqt6.paint.*
import CjDash.app.*
import CjDash.chart.*

// ============================================================
// M3 自绘指标板（本项目最有价值的部分）
// ------------------------------------------------------------
// CJQT6 的自绘入口是 `QEventWidget` + `setOnPaint`，回调签名 `CFunc<(Int64) -> Unit>`
// —— **只有一个 painter 指针参数，且不能捕获局部变量**。
//
// 设计取舍：**一个宿主控件一次画完所有卡片**，而不是"每张卡一个 QEventWidget"。
// 原因：`setOnPaint` 没有 capture 版，若每卡一个控件，就需要 N 个顶层回调 + N 份全局状态
// （见方案 0.3 的 G19）。单宿主还能顺便演示"布局自算 + 命中测试 + 面积图"。
//
// 用到本轮补齐的能力：G2 圆角矩形、G3 多边形、G11 滚轮（装了回调即 accept，不再冒泡到父级滚动区）。
// ============================================================

// 模块级引用（CFunc 回调不能捕获局部变量）
var gBoard: ?MetricBoard = None

/// 顶层绘制回调：painter 指针 → 交给指标板绘制
let onBoardPaint: CFunc<(Int64) -> Unit> = {
    painterPtr: Int64 => if (let Some(b) <- gBoard) {
        b.paintPtr(painterPtr)
    }
}

/// 点击 → 选中卡片（下钻占位）
let onBoardPress: CFunc<(Int32, Int32, Int32) -> Unit> = {
    button: Int32, x: Int32, y: Int32 => if (let Some(b) <- gBoard) {
        b.selectAt(x)
    }
}

/// 滚轮 → 缩放迷你图窗口（G11；装了回调即 accept，父级滚动区不再抢滚轮）
let onBoardWheel: CFunc<(Int32, Int32, Int32) -> Unit> = {
    delta: Int32, x: Int32, y: Int32 => if (let Some(b) <- gBoard) {
        b.zoomBy(delta)
    }
}

/// 一张指标卡的数据（自绘输入）
public struct CardData {
    public let spec: MetricSpec
    public let value: Float64
    /// 正序历史值（窗口由调用方按缩放裁剪）
    public let history: ArrayList<Float64>
    /// 已采样本数
    public let samples: Int32

    public init(spec!: MetricSpec, value!: Float64, history!: ArrayList<Float64>, samples!: Int32) {
        this.spec = spec
        this.value = value
        this.history = history
        this.samples = samples
    }

    /// 是否越过告警阈值（越界即卡片变红）
    public func isAlert(): Bool {
        value > spec.threshold
    }

    /// 窗口内均值
    public func average(): Float64 {
        if (history.size == 0) {
            return 0.0
        }
        var sum = 0.0
        for (v in history) {
            sum = sum + v
        }
        sum / Float64(history.size)
    }
}

public class MetricBoard {
    public let widget: QEventWidget

    private var cards: ArrayList<CardData> = ArrayList<CardData>()
    private var selected: Int32 = -1
    private var zoomPoints: Int64 = 12 // 迷你图窗口（滚轮可调）
    private var paints: Int64 = 0 // 累计重绘次数（自测用）

    public init() {
        this.widget = QEventWidget()
        widget.setMinimumSize(680, 168) // 自绘控件不设下限会被布局压扁
        widget.setOnPaint(onBoardPaint)
        widget.setOnMousePress(onBoardPress)
        widget.setOnWheel(onBoardWheel)
        gBoard = this
    }

    /// 使用新数据刷新（重绘由 Qt 调度）
    /// 触发一次重绘（M5 主题切换用：卡片配色在 paint 时实时读 `Theme.palette()`）
    public func repaint(): Unit {
        widget.update()
    }

    public func updateCards(cards: ArrayList<CardData>): Unit {
        this.cards = cards
        if (Int64(selected) >= cards.size) {
            selected = -1
        }
        widget.update()
    }

    public func cardCount(): Int32 {
        Int32(cards.size)
    }

    public func selectedIndex(): Int32 {
        selected
    }

    public func paintCount(): Int64 {
        paints
    }

    public func zoomWindow(): Int64 {
        zoomPoints
    }

    /// 直接设定缩放窗口（自测用）
    public func setZoomWindow(n: Int64): Unit {
        zoomPoints = clampZoom(n)
    }

    /// 滚轮缩放：上滚看更细（窗口更小），下滚看更全
    public func zoomBy(delta: Int32): Unit {
        var n = zoomPoints
        if (delta > 0) {
            n = n - 2
        } else if (delta < 0) {
            n = n + 2
        }
        let next = clampZoom(n)
        if (next != zoomPoints) {
            zoomPoints = next
            refreshDashboard() // 同包：让仪表盘按新窗口重新裁剪历史
            setStatusMessage("迷你图窗口：${zoomPoints} 个采样点")
        }
    }

    /// 释放自绘宿主（gBoard 置空，避免回调仍指向已销毁控件）
    public func dispose(): Unit {
        gBoard = None
        widget.close()
    }

    /// 点击命中测试并选中（-1 = 空白）
    public func selectAt(x: Int32): Unit {
        selected = hitTest(x)
        if (selected >= 0 && Int64(selected) < cards.size) {
            let card = cards[Int64(selected)]
            setStatusMessage("选中指标：${card.spec.title} · 均值 ${fmt1(card.average())}")
        } else {
            setStatusMessage("点击了空白处")
        }
        widget.update()
    }

    /// 绘制入口：native 借给我们一个 painter 指针
    public func paintPtr(painterPtr: Int64): Unit {
        paints = paints + 1
        let painter = QPainter.fromPtr(painterPtr) // 借用实例；close() 是 no-op（不调用）
        paint(painter)
    }

    /// 实际绘制（公开出来便于自测直接驱动）
    public func paint(painter: QPainter): Unit {
        let pal = Theme.palette()
        let w = widget.width()
        let h = widget.height()
        if (w <= 4 || h <= 4) {
            return
        }

        painter.setRenderHint(RenderHint.Antialiasing.value)
        painter.setRenderHint(RenderHint.TextAntialiasing.value)

        // 底板圆角（G2）
        painter.setBrush(QBrush(rgb(pal.bgPanel)))
        painter.setPenColor(clear())
        painter.drawRoundedRect(0, 0, w, h, 10.0f32, 10.0f32)

        let n = Int32(cards.size)
        if (n == 0) {
            drawCenteredText(painter, w, h, "暂无采样数据 —— 点「刷新」取数或等待下一次轮询", pal)
            return
        }

        let gap: Int32 = 12
        let cardW = (w - gap * (n + 1)) / n
        let cardH = h - gap * 2
        var i: Int32 = 0
        while (i < n) {
            drawCard(painter, cards[Int64(i)], gap + i * (cardW + gap), gap, cardW, cardH, i == selected, pal)
            i = i + 1
        }
    }

    // ============================================================
    // 内部绘制
    // ============================================================

    private func drawCard(painter: QPainter, c: CardData, x: Int32, y: Int32, w: Int32, h: Int32, sel: Bool,
        pal: Palette): Unit {
        let alert = c.isAlert()

        // 卡片底 + 描边（选中描主色，告警描危险色）
        painter.setBrush(QBrush(rgb(pal.bgElevated)))
        var border = pal.border
        if (alert) {
            border = pal.danger
        }
        if (sel) {
            border = pal.accent
        }
        painter.setPenColor(rgb(border))
        painter.drawRoundedRect(x, y, w, h, 8.0f32, 8.0f32)

        // 标题
        let titleFont = QFont("Microsoft YaHei UI", 11)
        painter.setFont(titleFont)
        painter.setPenColor(rgb(pal.textMuted))
        painter.drawTextRect(x + 14, y + 10, w - 28, 18, TextAlignment.Left.value, c.spec.title)
        titleFont.delete()

        // 数值（越阈值变红）
        let valueFont = QFont("Microsoft YaHei UI", 26)
        valueFont.setBold(true)
        painter.setFont(valueFont)
        var valueColor = pal.textPrimary
        if (alert) {
            valueColor = pal.danger
        }
        painter.setPenColor(rgb(valueColor))
        painter.drawTextRect(x + 14, y + 30, w - 28, 38, TextAlignment.Left.value, fmt1(c.value) + c.spec.unit)
        valueFont.delete()

        // 迷你面积图（G3：多边形；坐标手算成交错数组 —— G9 只提供了值类型，不做 QPoint）
        drawSparkline(painter, c, x + 14, y + h - 58, w - 28, 42, alert, pal)

        // 脚注
        let noteFont = QFont("Microsoft YaHei UI", 9)
        painter.setFont(noteFont)
        painter.setPenColor(rgb(pal.textMuted))
        let note = "${c.samples} 点 · 阈值 ${fmt1(c.spec.threshold)}${c.spec.unit}"
        painter.drawTextRect(x + 14, y + h - 16, w - 28, 14, TextAlignment.Left.value, note)
        noteFont.delete()
    }

    private func drawSparkline(painter: QPainter, c: CardData, x: Int32, y: Int32, w: Int32, h: Int32, alert: Bool,
        pal: Palette): Unit {
        if (c.history.size < 2) {
            return
        }
        let line = sparklinePoints(c.history, x, y, w, h)

        // 面积填充（补基线闭合）
        var fillColor = pal.accent
        if (alert) {
            fillColor = pal.danger
        }
        painter.setBrush(QBrush(rgb(fillColor)))
        painter.setPenColor(clear())
        painter.drawPolygon(sparklineArea(line, x, y + h, w))

        // 折线
        painter.setPenColor(rgb(fillColor))
        painter.drawPolyline(line)
    }

    private func drawCenteredText(painter: QPainter, w: Int32, h: Int32, text: String, pal: Palette): Unit {
        let font = QFont("Microsoft YaHei UI", 12)
        painter.setFont(font)
        painter.setPenColor(rgb(pal.textMuted))
        painter.drawTextRect(0, 0, w, h, TextAlignment.Center.value, text)
        font.delete()
    }

    private func hitTest(x: Int32): Int32 {
        let n = Int32(cards.size)
        if (n == 0) {
            return -1
        }
        let gap: Int32 = 12
        let cardW = (widget.width() - gap * (n + 1)) / n
        var i: Int32 = 0
        while (i < n) {
            let cx = gap + i * (cardW + gap)
            if (x >= cx && x < cx + cardW) {
                return i
            }
            i = i + 1
        }
        -1
    }

    private func clampZoom(n: Int64): Int64 {
        if (n < 4) {
            return 4
        }
        if (n > 60) {
            return 60
        }
        n
    }
}
