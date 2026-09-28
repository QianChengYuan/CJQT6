package CjDash.chart

import std.collection.*
import cjqt6.charts.*
import cjqt6.gui.*
import cjqt6.paint.*
import CjDash.app.*
import CjDash.data.*

// ============================================================
// M3 趋势图：把采样按「指标名」拆成多条折线（charts 模块）
// ------------------------------------------------------------
// 所有权（方案 3.1 的提醒）：`chart.addSeries(series)` 之后 chart 接管 series，
// `view.setChart(chart)` 之后 view 接管 chart —— **都不要手动 close()**；
// 折线**创建一次后复用**（`clear()` + 重填），不每轮重建（重建会让 native 存活表缓慢增长）。
//
// ★ 坐标轴：**手动 `QChart.addAxis` + `series.attachAxis`**（不能靠 `createDefaultAxes()`）。
//   Qt 6.9.1 实测（`native/probe_*` 同款探针）：`createDefaultAxes()` 建出来的轴**固定是 0..1**，
//   它**不按数据算范围** —— 表现为"点都在 series 里、图上却没有折线"。这里按各指标量纲
//   分别建 y 轴（℃ / % / hPa 数量级差 50 倍，共用一条轴会把小的两条压成直线）。
// x 轴用「距窗口起点的分钟数」：直接喂 Unix 秒会显示 1.7e9 这种读不出来的刻度。
// ============================================================

/// 折线配色（与 app/palette.cj 的语义色一致）
private let SERIES_COLORS: Array<(Int32, Int32, Int32)> = [(0, 217, 181), (34, 195, 230), (124, 92, 255)]

// 指标规格（MetricSpec / METRIC_SPECS）已迁到 `CjDash.app`（M5：告警判定也要读阈值）

public class TrendChart {
    public let view: QChartView

    private let chart: QChart
    /// 复用的折线（最多 = METRIC_SPECS.size 条）
    private let seriesList: ArrayList<QLineSeries> = ArrayList<QLineSeries>()
    /// 共用 x 轴（分钟）
    private let axisX: QValueAxis
    /// 每指标一条 y 轴（量纲不同，不能共用）
    private let axesY: ArrayList<QValueAxis> = ArrayList<QValueAxis>()
    // 注意：字段名不能与方法名同名（仓颉：变量与函数不能重名），故用 xxxTotal
    private var seriesTotal: Int32 = 0
    private var pointTotal: Int32 = 0
    /// 主题应用次数（自测用）
    private var themeApplies: Int32 = 0

    public init() {
        this.chart = QChart()
        chart.setTitle("趋势（x = 距窗口起点分钟）")

        // ---- 坐标轴：手动建 + 后面逐个 attachAxis（见文件头注释）----
        this.axisX = QValueAxis()
        axisX.setTickCount(5)
        axisX.setLabelFormat("%.1f")
        chart.addAxis(axisX, Alignment.Bottom.value) // chart 接管 axis 所有权

        var i: Int64 = 0
        while (i < METRIC_SPECS.size) {
            let axisY = QValueAxis()
            axisY.setTickCount(5)
            axisY.setLabelFormat("%.0f")
            if (i == 0) {
                chart.addAxis(axisY, Alignment.Left.value) // 第一条（温度）放左边
            } else {
                chart.addAxis(axisY, Alignment.Right.value) // 其余放右边
            }
            axesY.add(axisY)
            i = i + 1
        }

        this.view = QChartView()
        view.setChart(chart) // 收「对象」，不是 getPtr()
        view.setRenderHint(RenderHint.Antialiasing.value) // G4：抗锯齿已补齐
        view.setRenderHint(RenderHint.TextAntialiasing.value)
        view.resize(760, 280)
    }

    /// 已建折线条数（自测用）
    public func seriesCount(): Int32 {
        seriesTotal
    }

    /// 折线上的采样点数（**本地计数**；只反映"我们打算画多少点"）
    public func pointCount(): Int32 {
        pointTotal
    }

    /// 第 `idx` 条折线在 **Qt 侧的真实点数**（自测用）
    ///
    /// 必要性：`pointCount()` 是我们自己的累加器，Qt 侧 series 为空时它照样是正数 ——
    /// 这正是"图上没折线但自测全绿"的漏洞来源。断言必须落到这里。
    /// x 轴当前范围（从 Qt 侧读回；自测断言"范围确实按数据设进去了"）
    public func xAxisRange(): (Float64, Float64) {
        (axisX.min(), axisX.max())
    }

    /// 第 `idx` 个指标的 y 轴当前范围（从 Qt 侧读回）
    public func yAxisRange(idx: Int32): (Float64, Float64) {
        let i = Int64(idx)
        if (i < 0 || i >= axesY.size) {
            return (0.0, 0.0)
        }
        (axesY[i].min(), axesY[i].max())
    }

    public func seriesPointCountAt(idx: Int32): Int32 {
        let i = Int64(idx)
        if (i < 0 || i >= seriesList.size) {
            return -1
        }
        seriesList[i].count()
    }

    /// 主题应用次数（自测用）
    public func themeApplyCount(): Int32 {
        themeApplies
    }

    /// 跟随应用主题（M5 深浅色联动）：QChart 主题随 `Theme` 切换
    ///
    /// 注意 `QChart.setTheme` 会**重排系列配色**，所以切换后必须再 `update(metrics)`
    /// 才能把显式设置的折线色恢复回来（见 `applyThemeToViews`）。
    public func applyTheme(): Unit {
        if (Theme.isDark()) {
            chart.setTheme(ChartTheme.dark)
        } else {
            chart.setTheme(ChartTheme.light)
        }
        themeApplies = themeApplies + 1
    }

    /// 用最近采样刷新折线（`metrics` 为时间倒序，来自 `MetricStore.latest`）
    ///
    /// **折线是复用的**（`clear()` 后重新 append），不每次 `removeAllSeries()` 重建：
    /// 重建会在 native 存活表里留下陈旧条目（对象被 chart 删掉、仓颉侧只标记失效不删条目，
    /// 见 G14 的取舍），每轮刷新 +3 条，长跑应用会缓慢累积 —— 复用既省分配又让存活表保持平稳。
    public func update(metrics: ArrayList<Metric>): Unit {
        seriesTotal = 0
        pointTotal = 0
        var maxX: Float64 = 0.0

        var i: Int64 = 0
        while (i < METRIC_SPECS.size) {
            let spec = METRIC_SPECS[i]
            let series = ensureSeries(i)
            series.setName(spec.title) // 图例名
            if (i < SERIES_COLORS.size) {
                let c = SERIES_COLORS[i]
                series.setColor(c[0], c[1], c[2])
            }
            series.clear()

            // 倒序遍历 → 得到时间正序的序列
            let values = ArrayList<Float64>()
            let stamps = ArrayList<Int64>()
            var k = metrics.size - 1
            while (k >= 0) {
                let m = metrics[k]
                if (m.name == spec.name) {
                    values.add(m.value)
                    stamps.add(m.ts)
                }
                k = k - 1
            }
            if (values.size > 0) {
                let base = stamps[0]
                var lo = values[0]
                var hi = values[0]
                var j: Int64 = 0
                while (j < values.size) {
                    // ★ 只有 (Float64, Float64) 重载，整数要先显式转换
                    let x = Float64(stamps[j] - base) / 60.0
                    let y = values[j]
                    series.append(x, y)
                    if (x > maxX) {
                        maxX = x
                    }
                    if (y < lo) {
                        lo = y
                    }
                    if (y > hi) {
                        hi = y
                    }
                    j = j + 1
                }
                // 本指标的 y 轴按数据收缩：上下各留 5% 余量；零跨度（恒定值）给 ±1 兜底
                var span = hi - lo
                if (span < 0.0001) {
                    lo = lo - 1.0
                    hi = hi + 1.0
                    span = hi - lo
                }
                let pad = span * 0.05
                if (i < Int64(axesY.size)) {
                    axesY[i].setRange(lo - pad, hi + pad)
                }
                seriesTotal = seriesTotal + 1
                pointTotal = pointTotal + Int32(values.size)
            }
            i = i + 1
        }

        // x 轴：0 → 窗口内最大分钟数（点全落在同一分钟内时给 0..1 兜底）
        if (maxX < 0.0001) {
            maxX = 1.0
        }
        axisX.setRange(0.0, maxX)
        chart.setTitle("趋势（x = 距窗口起点分钟，共 ${pointTotal} 点）")
    }

    /// 取第 idx 条折线（首次调用时创建并交给 chart 接管，之后一直复用）
    private func ensureSeries(idx: Int64): QLineSeries {
        if (idx < seriesList.size) {
            return seriesList[idx]
        }
        let s = QLineSeries()
        chart.addSeries(s) // 收对象；chart 接管所有权，我们只保留包装以便复用
        s.attachAxis(axisX) // ★ 手动建的轴必须逐个绑定，否则序列不绘制
        if (idx < Int64(axesY.size)) {
            s.attachAxis(axesY[idx])
        }
        seriesList.add(s)
        s
    }

    /// 释放：view 接管 chart、chart 接管 series，只需释放 view 这一层
    public func dispose(): Unit {
        view.close()
    }
}
