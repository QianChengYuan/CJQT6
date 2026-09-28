package CjDash.ui

import std.collection.*
import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.widgets.*
import CjDash.app.*
import CjDash.chart.*
import CjDash.data.*
import CjDash.qml.*

// ============================================================
// M3 仪表盘页：自绘指标板 + 折线趋势图
// ------------------------------------------------------------
// 数据来源：`MetricStore.latest()`（时间倒序）→ 按指标名分组 → 卡片 + 折线。
// 迷你图窗口由指标板的滚轮缩放决定（`MetricBoard.zoomWindow()`），滚轮后指标板会
// 回调同包的 `refreshDashboard()` 重新裁剪历史。
// ============================================================

// 模块级引用（CFunc 回调不能捕获局部变量）
var gDashboard: ?DashboardTab = None

public func dashboard(): ?DashboardTab {
    gDashboard
}

/// 重建仪表盘（供指标板滚轮缩放后回调；同包内调用）
public func refreshDashboard(): Unit {
    if (let Some(d) <- gDashboard) {
        d.refresh()
    }
}

/// 主题切换后广播给数据视图（M5 深浅色联动）—— QSS 管不到自绘、QChart 与 QML 页
public func applyThemeToViews(): Unit {
    if (let Some(d) <- gDashboard) {
        d.applyTheme()
    }
    if (let Some(sp) <- settingsPage()) {
        sp.applyTheme() // QML 页换皮肤文件（G21/G22：推不进值，只能换文件重载）
    }
}

public class DashboardTab {
    public let page: QWidget
    public let board: MetricBoard
    public let trend: TrendChart
    public let summary: QLabel

    private var disposed: Bool = false

    public init() {
        this.board = MetricBoard()
        this.trend = TrendChart()
        this.summary = QLabel()

        this.page = QWidget()
        let layout = QVBoxLayout()
        layout.addWidget(board.widget.getPtr())
        layout.addWidget(trend.view.getPtr(), 1)
        layout.addWidget(summary.getPtr())
        page.setLayout(layout.getPtr())

        refresh()
        gDashboard = this
    }

    /// 从存储取最近采样，重建卡片与折线
    public func refresh(): Unit {
        let limit: Int32 = 240
        let metrics = match (store()) {
            case Some(s) => s.latest(limit)
            case None => ArrayList<Metric>()
        }
        let cards = ArrayList<CardData>()

        var i = 0
        while (i < METRIC_SPECS.size) {
            let spec = METRIC_SPECS[i]
            // metrics 为时间倒序 → 倒着遍历得到正序
            let values = ArrayList<Float64>()
            var k = metrics.size - 1
            while (k >= 0) {
                let m = metrics[k]
                if (m.name == spec.name) {
                    values.add(m.value)
                }
                k = k - 1
            }
            if (values.size > 0) {
                // 只把窗口内的点交给迷你图
                let hist = ArrayList<Float64>()
                var start = values.size - board.zoomWindow()
                if (start < 0) {
                    start = 0
                }
                var j = start
                while (j < values.size) {
                    hist.add(values[j])
                    j = j + 1
                }
                cards.add(CardData(spec: spec, value: values[values.size - 1], history: hist,
                    samples: Int32(values.size)))
            }
            i = i + 1
        }

        board.updateCards(cards)
        trend.update(metrics)
        let head = "最近 ${metrics.size} 条采样 · 迷你图窗口 ${board.zoomWindow()} 点"
        summary.setText(head + " · 滚轮缩放，点击卡片查看均值")
    }

    /// M5 主题联动：折线图换 QChart 主题，再 `refresh()` 把显式折线色盖回去
    /// （`QChart.setTheme` 会重排系列配色）；指标板是自绘的（paint 时实时读 `Theme.palette()`），
    /// 只需触发重绘 `update()`。
    public func applyTheme(): Unit {
        trend.applyTheme()
        refresh()
        board.repaint()
    }

    /// 主题应用次数（转发折线图的计数，自测用）
    public func themeApplyCount(): Int32 {
        trend.themeApplyCount()
    }

    /// 释放：view 接管 chart（chart 又接管 series），board 是自绘宿主
    public func dispose(): Unit {
        if (disposed) {
            return
        }
        gDashboard = None
        trend.dispose()
        board.dispose()
        summary.close()
        page.close()
        disposed = true
    }
}
