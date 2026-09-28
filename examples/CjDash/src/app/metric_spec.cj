package CjDash.app

// ============================================================
// 指标规格（M5 从 `chart` 移来，落到 `app`）
// ------------------------------------------------------------
// 迁移原因：**告警判定也要读阈值**。若规格留在 `chart`，`app/alerts.cj` 就得依赖 `chart`，
// 而 `chart` 又要用 `app` 的主题/调色板 → 包循环。规格本就是"应用级配置"，
// 指标卡（ui→app）、趋势折线（chart→app）、PDF 报告（report→app）、告警（app）四方共用。
// ============================================================

/// 指标规格：名称 / 展示名 / 单位 / 告警阈值
public struct MetricSpec {
    public let name: String
    public let title: String
    public let unit: String
    public let threshold: Float64

    public init(name!: String, title!: String, unit!: String, threshold!: Float64) {
        this.name = name
        this.title = title
        this.unit = unit
        this.threshold = threshold
    }
}

/// 本示例关注的三个指标
public let METRIC_SPECS: Array<MetricSpec> = [
    MetricSpec(name: "temperature", title: "温度", unit: "℃", threshold: 28.0),
    MetricSpec(name: "humidity", title: "湿度", unit: "%", threshold: 88.0),
    MetricSpec(name: "pressure", title: "气压", unit: "hPa", threshold: 1026.0)
]

/// 按名称取规格；找不到返回 None
public func specOf(name: String): ?MetricSpec {
    for (s in METRIC_SPECS) {
        if (s.name == name) {
            return Some(s)
        }
    }
    None
}
