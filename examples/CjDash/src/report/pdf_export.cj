package CjDash.report

import std.collection.*
import cjqt6.print.*
import cjqt6.paint.*
import CjDash.app.*
import CjDash.chart.*
import CjDash.data.*

// ============================================================
// M4 PDF 导出（print 模块）
// ------------------------------------------------------------
// 照抄 CjMonitor 已验证的实现（`examples/CjMonitor/src/report/report_data.cj`）：
//   - `OutputFormat.pdfFormat()` / `PageSize.a4()` / `PageOrientation.portrait()`
//     都是**静态方法**（不是 `A4.value` 那种常量）；
//   - `QPainter(printer.getPtr())` 直接把 painter 绑到打印设备 —— **同一套 QPainter 代码
//     既画屏幕也画 PDF**，最容易暴露坐标系 / DPR 差异；
//   - 版心用 `pageRectF(PrinterUnit.point()).adjusted(...)`（G5+G9 已补齐），不硬编码 48/548；
//   - 翻页用 `printer.newPage()`（QPainter 侧没有 newPage）。
//
// 三页：① 摘要与统计 ② 趋势折线（手绘）③ 最近采样明细
// ============================================================

// ---- 打印用配色（纸张是白的，不能用深色主题那套底）----
private let PDF_TEXT: Rgb = Rgb(28, 32, 40)
private let PDF_MUTED: Rgb = Rgb(110, 118, 130)
private let PDF_ACCENT: Rgb = Rgb(0, 158, 134)
private let PDF_DANGER: Rgb = Rgb(206, 55, 55)
private let PDF_LINE: Rgb = Rgb(210, 215, 224)

/// 指标统计（报告的一行）
public struct MetricStat {
    public let spec: MetricSpec
    public let latest: Float64
    public let avg: Float64
    public let max: Float64
    public let min: Float64
    public let samples: Int32
    public let overThreshold: Int32
    /// 正序历史值（画趋势用）
    public let series: ArrayList<Float64>

    public init(spec!: MetricSpec, latest!: Float64, avg!: Float64, max!: Float64, min!: Float64, samples!: Int32,
        overThreshold!: Int32, series!: ArrayList<Float64>) {
        this.spec = spec
        this.latest = latest
        this.avg = avg
        this.max = max
        this.min = min
        this.samples = samples
        this.overThreshold = overThreshold
        this.series = series
    }
}

/// 从存储取最近 `limit` 条采样并按指标聚合
public func buildReportData(limit: Int32): ArrayList<MetricStat> {
    let stats = ArrayList<MetricStat>()
    let metrics = match (store()) {
        case Some(s) => s.latest(limit)
        case None => ArrayList<Metric>()
    }
    var i = 0
    while (i < METRIC_SPECS.size) {
        let spec = METRIC_SPECS[i]
        let values = ArrayList<Float64>() // 时间正序
        var k = metrics.size - 1
        while (k >= 0) {
            let m = metrics[k]
            if (m.name == spec.name) {
                values.add(m.value)
            }
            k = k - 1
        }
        if (values.size > 0) {
            var sum = 0.0
            var hi = values[0]
            var lo = values[0]
            var over: Int32 = 0
            for (v in values) {
                sum = sum + v
                if (v > hi) {
                    hi = v
                }
                if (v < lo) {
                    lo = v
                }
                if (v > spec.threshold) {
                    over = over + 1
                }
            }
            stats.add(
                MetricStat(spec: spec, latest: values[values.size - 1], avg: sum / Float64(values.size), max: hi,
                    min: lo, samples: Int32(values.size), overThreshold: over, series: values))
        }
        i = i + 1
    }
    stats
}

/// 导出三页 PDF 报告；成功返回 true
public func exportReportPdf(path: String, limit: Int32): Bool {
    let stats = buildReportData(limit)
    let details = match (store()) {
        case Some(s) => s.latest(20)
        case None => ArrayList<Metric>()
    }

    let printer = QPrinter()
    printer.setOutputFormat(OutputFormat.pdfFormat())
    printer.setOutputFileName(path)
    printer.setPageSize(PageSize.a4())
    printer.setOrientation(PageOrientation.portrait())

    let painter = QPainter(printer.getPtr()) // 直接绑定打印设备
    if (!painter.isActive()) {
        painter.close()
        printer.close()
        return false
    }

    // G5+G9：可打印区域 → 浮点矩形 → adjusted 取版心
    // 注意：pageRectF 的 unit 是**命名参数**（`pageRectF(unit!: Int32 = 1)`），
    // 必须写 `unit: PrinterUnit.point()`（方案 4.1 里的旧写法会报 missing argument prefix）
    let area = printer.pageRectF(unit: PrinterUnit.point()).adjusted(48.0, 48.0, -48.0, -48.0)
    let left = Int32(area.x)
    let right = Int32(area.right())
    let top = Int32(area.y)
    let bottom = Int32(area.bottom())

    var ok = true
    ok = drawSummaryPage(painter, left, right, top, bottom, stats, limit)
    if (ok && !printer.newPage()) {
        ok = false
    }
    if (ok) {
        ok = drawTrendPage(painter, left, right, top, bottom, stats)
    }
    if (ok && !printer.newPage()) {
        ok = false
    }
    if (ok) {
        ok = drawDetailPage(painter, left, right, top, bottom, details)
    }

    painter.close()
    printer.close()
    ok
}

// ============================================================
// 各页绘制
// ============================================================

/// 第 1 页：标题 / 元信息 / 指标统计表
func drawSummaryPage(painter: QPainter, left: Int32, right: Int32, top: Int32, bottom: Int32,
    stats: ArrayList<MetricStat>, limit: Int32): Bool {
    let titleFont = QFont("Microsoft YaHei UI", 18)
    titleFont.setBold(true)
    let headFont = QFont("Microsoft YaHei UI", 11)
    headFont.setBold(true)
    let bodyFont = QFont("Microsoft YaHei UI", 10)
    let smallFont = QFont("Microsoft YaHei UI", 9)

    var y = top + 24
    painter.setFont(titleFont)
    painter.setPenColor(rgb(PDF_TEXT))
    painter.drawText(left, y, "CjDash 数据巡检报告")
    y = y + 12
    painter.setPenColor(rgb(PDF_ACCENT))
    painter.drawLine(left, y, right, y)
    y = y + 30

    painter.setFont(bodyFont)
    painter.setPenColor(rgb(PDF_MUTED))
    painter.drawText(left, y, "生成时间：${nowStamp()}")
    y = y + 20
    painter.drawText(left, y, "数据源：${DATA_SOURCES.size} 个　统计窗口：最近 ${limit} 条采样")
    y = y + 20
    var total: Int32 = 0
    var alerts: Int32 = 0
    for (s in stats) {
        total = total + s.samples
        alerts = alerts + s.overThreshold
    }
    painter.drawText(left, y, "采样点合计：${total}　越阈值次数：${alerts}")
    y = y + 36

    // 表头
    painter.setFont(headFont)
    painter.setPenColor(rgb(PDF_TEXT))
    painter.drawText(left, y, "指标")
    painter.drawText(left + 110, y, "最新")
    painter.drawText(left + 190, y, "均值")
    painter.drawText(left + 270, y, "最小")
    painter.drawText(left + 340, y, "最大")
    painter.drawText(left + 410, y, "阈值")
    painter.drawText(left + 480, y, "越阈")
    y = y + 8
    painter.setPenColor(rgb(PDF_LINE))
    painter.drawLine(left, y, right, y)
    y = y + 22

    painter.setFont(bodyFont)
    for (s in stats) {
        let over = s.overThreshold > 0
        if (over) {
            painter.setPenColor(rgb(PDF_DANGER))
        } else {
            painter.setPenColor(rgb(PDF_TEXT))
        }
        painter.drawText(left, y, s.spec.title)
        painter.drawText(left + 110, y, fmt1(s.latest) + s.spec.unit)
        painter.drawText(left + 190, y, fmt1(s.avg))
        painter.drawText(left + 270, y, fmt1(s.min))
        painter.drawText(left + 340, y, fmt1(s.max))
        painter.drawText(left + 410, y, "${fmt1(s.spec.threshold)}${s.spec.unit}")
        painter.drawText(left + 480, y, "${s.overThreshold} / ${s.samples}")
        y = y + 22
    }

    painter.setFont(smallFont)
    painter.setPenColor(rgb(PDF_MUTED))
    painter.drawText(left, bottom - 6, "CjDash 0.1.0 · 第 1 页（共 3 页）· 由 QPrinter 直接生成")

    titleFont.delete()
    headFont.delete()
    bodyFont.delete()
    smallFont.delete()
    true
}

/// 第 2 页：每条指标一张手绘趋势图（面积 + 折线）
func drawTrendPage(painter: QPainter, left: Int32, right: Int32, top: Int32, bottom: Int32, stats: ArrayList<MetricStat>): Bool {
    let titleFont = QFont("Microsoft YaHei UI", 16)
    titleFont.setBold(true)
    let bodyFont = QFont("Microsoft YaHei UI", 10)
    let smallFont = QFont("Microsoft YaHei UI", 9)

    let width = right - left
    var y = top + 22
    painter.setFont(titleFont)
    painter.setPenColor(rgb(PDF_TEXT))
    painter.drawText(left, y, "趋势（窗口内）")
    y = y + 12
    painter.setPenColor(rgb(PDF_ACCENT))
    painter.drawLine(left, y, right, y)
    y = y + 26

    let plotH: Int32 = 96
    painter.setFont(bodyFont)
    for (s in stats) {
        let over = s.overThreshold > 0
        painter.setPenColor(rgb(PDF_TEXT))
        let head = "${s.spec.title}　最新 ${fmt1(s.latest)}${s.spec.unit}"
        painter.drawText(left, y, head + "　均值 ${fmt1(s.avg)}　越阈 ${s.overThreshold} 次")
        y = y + 8

        // 图框
        painter.setPenColor(rgb(PDF_LINE))
        painter.drawLine(left, y + plotH, right, y + plotH)
        if (s.series.size >= 2) {
            let line = sparklinePoints(s.series, left, y, width, plotH)
            var fill = PDF_ACCENT
            if (over) {
                fill = PDF_DANGER
            }
            painter.setBrush(QBrush(rgb(fill)))
            painter.setPenColor(clear())
            painter.drawPolygon(sparklineArea(line, left, y + plotH, width))
            painter.setPenColor(rgb(fill))
            painter.drawPolyline(line)
        }
        y = y + plotH + 28
    }

    painter.setFont(smallFont)
    painter.setPenColor(rgb(PDF_MUTED))
    painter.drawText(left, bottom - 6, "折线与指标卡共用同一套绘图工具（app/draw_util.cj）· 第 2 页（共 3 页）")

    titleFont.delete()
    bodyFont.delete()
    smallFont.delete()
    true
}

/// 第 3 页：最近采样明细
func drawDetailPage(painter: QPainter, left: Int32, right: Int32, top: Int32, bottom: Int32, details: ArrayList<Metric>): Bool {
    let titleFont = QFont("Microsoft YaHei UI", 16)
    titleFont.setBold(true)
    let bodyFont = QFont("Microsoft YaHei UI", 10)
    let smallFont = QFont("Microsoft YaHei UI", 9)

    var y = top + 22
    painter.setFont(titleFont)
    painter.setPenColor(rgb(PDF_TEXT))
    painter.drawText(left, y, "最近采样明细（${details.size} 条，时间倒序）")
    y = y + 12
    painter.setPenColor(rgb(PDF_ACCENT))
    painter.drawLine(left, y, right, y)
    y = y + 24

    painter.setFont(bodyFont)
    painter.setPenColor(rgb(PDF_TEXT))
    painter.drawText(left, y, "时间戳")
    painter.drawText(left + 130, y, "指标")
    painter.drawText(left + 280, y, "数值")
    painter.drawText(left + 380, y, "单位")
    y = y + 8
    painter.setPenColor(rgb(PDF_LINE))
    painter.drawLine(left, y, right, y)
    y = y + 20

    painter.setFont(bodyFont)
    painter.setPenColor(rgb(PDF_TEXT))
    for (m in details) {
        painter.drawText(left, y, "${m.ts}")
        painter.drawText(left + 130, y, m.name)
        painter.drawText(left + 280, y, fmt1(m.value))
        painter.drawText(left + 380, y, m.unit)
        y = y + 18
        if (y > bottom - 40) {
            break // 单页放不下就停（M4 不做自动续页）
        }
    }

    painter.setFont(smallFont)
    painter.setPenColor(rgb(PDF_MUTED))
    painter.drawText(left, bottom - 6, "第 3 页（共 3 页）")

    titleFont.delete()
    bodyFont.delete()
    smallFont.delete()
    true
}
