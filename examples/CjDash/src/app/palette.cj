package CjDash.app

// ============================================================
// 调色板 —— 深/浅两套
// 单一数据源：QSS（app/theme.cj）与后续自绘指标卡（ui/metric_card.cj，M3）都从这里取色，
// 避免"QSS 与自绘两处色值漂移"（CjMonitor 踩过，见其 theme.cj 注释）。
// ============================================================

/// RGB 颜色分量（0~255）
public struct Rgb {
    public let r: Int32
    public let g: Int32
    public let b: Int32

    public init(r: Int32, g: Int32, b: Int32) {
        this.r = r
        this.g = g
        this.b = b
    }

    /// 转为 "#RRGGBB"，供 QSS 使用
    public func hex(): String {
        "#" + hexDigit(r / 16) + hexDigit(r % 16) + hexDigit(g / 16) + hexDigit(g % 16) + hexDigit(b / 16) + hexDigit(
            b % 16)
    }
}

func hexDigit(v: Int32): String {
    match (v) {
        case 10 => "A"
        case 11 => "B"
        case 12 => "C"
        case 13 => "D"
        case 14 => "E"
        case 15 => "F"
        case _ => "${v}"
    }
}

/// 一套主题色
public struct Palette {
    public let bgBase: Rgb
    public let bgPanel: Rgb
    public let bgElevated: Rgb
    public let border: Rgb
    public let textPrimary: Rgb
    public let textSecondary: Rgb
    public let textMuted: Rgb
    public let accent: Rgb
    public let onAccent: Rgb
    public let ok: Rgb
    public let warn: Rgb
    public let danger: Rgb

    public init(bgBase!: Rgb, bgPanel!: Rgb, bgElevated!: Rgb, border!: Rgb, textPrimary!: Rgb, textSecondary!: Rgb,
        textMuted!: Rgb, accent!: Rgb, onAccent!: Rgb, ok!: Rgb, warn!: Rgb, danger!: Rgb) {
        this.bgBase = bgBase
        this.bgPanel = bgPanel
        this.bgElevated = bgElevated
        this.border = border
        this.textPrimary = textPrimary
        this.textSecondary = textSecondary
        this.textMuted = textMuted
        this.accent = accent
        this.onAccent = onAccent
        this.ok = ok
        this.warn = warn
        this.danger = danger
    }
}

/// 深色：窗口底 → 面板 → 抬升面三层，配青绿主色
public let DARK: Palette = Palette(
    bgBase: Rgb(14, 16, 19), // #0E1013 窗口底
    bgPanel: Rgb(24, 26, 32), // #181A20 面板
    bgElevated: Rgb(31, 35, 43), // #1F232B 抬升面（表格行/输入框）
    border: Rgb(42, 47, 58), // #2A2F3A 描边
    textPrimary: Rgb(230, 234, 242), // #E6EAF2 主文字
    textSecondary: Rgb(154, 164, 178), // #9AA4B2 次文字
    textMuted: Rgb(91, 100, 112), // #5B6470 弱文字
    accent: Rgb(0, 217, 181), // #00D9B5 主色（青）
    onAccent: Rgb(14, 16, 19), // 主色上的文字
    ok: Rgb(61, 214, 140), // #3DD68C
    warn: Rgb(255, 190, 61), // #FFBE3D
    danger: Rgb(255, 92, 92) // #FF5C5C
)

/// 浅色：白底灰面，同一主色（保证深浅切换后视觉语言一致）
public let LIGHT: Palette = Palette(
    bgBase: Rgb(245, 246, 249), // #F5F6F9 窗口底
    bgPanel: Rgb(255, 255, 255), // #FFFFFF 面板
    bgElevated: Rgb(238, 240, 245), // #EEF0F5 抬升面
    border: Rgb(210, 215, 224), // #D2D7E0 描边
    textPrimary: Rgb(28, 32, 40), // #1C2028 主文字
    textSecondary: Rgb(88, 96, 110), // #58606E 次文字
    textMuted: Rgb(138, 146, 160), // #8A92A0 弱文字
    accent: Rgb(0, 158, 134), // #009E86 主色（浅色下压暗一档保可读）
    onAccent: Rgb(255, 255, 255),
    ok: Rgb(31, 168, 105), // #1FA869
    warn: Rgb(200, 138, 20), // #C88A14
    danger: Rgb(206, 55, 55) // #CE3737
)

/// 按深浅标志取调色板
public func paletteOf(dark: Bool): Palette {
    if (dark) {
        DARK
    } else {
        LIGHT
    }
}
