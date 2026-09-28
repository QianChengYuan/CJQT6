package cjqt6.gui

// ============================================================
// GUI布局相关类型定义
// ============================================================

/// 对齐方式（可组合标志）
public struct Alignment {
    public let value: Int32

    public init(v: Int32) {
        value = v
    }

    // 水平对齐
    public static let Left: Alignment = Alignment(0x0001)
    public static let Right: Alignment = Alignment(0x0002)
    public static let HCenter: Alignment = Alignment(0x0004)

    // 垂直对齐
    public static let Top: Alignment = Alignment(0x0020)
    public static let Bottom: Alignment = Alignment(0x0040)
    public static let VCenter: Alignment = Alignment(0x0080)

    // 常用组合
    public static let Center: Alignment = Alignment(0x0084) // HCenter | VCenter
    public static let TopLeft: Alignment = Alignment(0x0021) // Left | Top
    public static let TopRight: Alignment = Alignment(0x0022) // Right | Top
    public static let BottomLeft: Alignment = Alignment(0x0041) // Left | Bottom
    public static let BottomRight: Alignment = Alignment(0x0042) // Right | Bottom
    public static let Default: Alignment = Alignment(0x0081) // Left | VCenter

    /// 位或运算 - 组合对齐标志
    public operator func |(other: Alignment): Alignment {
        Alignment(value | other.value)
    }

    /// 检查是否包含某标志
    public func has(flag: Alignment): Bool {
        (value & flag.value) != 0
    }

    /// 是否水平居中
    public func isHCenter(): Bool {
        has(HCenter)
    }
    /// 是否垂直居中
    public func isVCenter(): Bool {
        has(VCenter)
    }
    /// 是否完全居中
    public func isCenter(): Bool {
        isHCenter() && isVCenter()
    }
}

/// 方向枚举
public enum Orientation {
    | Horizontal
    | Vertical

    public prop value: Int32 {
        get() {
            match (this) {
                case Horizontal => 1
                case Vertical => 2
            }
        }
    }

    public static func fromValue(v: Int32): Orientation {
        match (v) {
            case 1 => Horizontal
            case 2 => Vertical
            case _ => Horizontal
        }
    }

    public operator func ==(other: Orientation): Bool {
        this.value == other.value
    }

    public operator func !=(other: Orientation): Bool {
        this.value != other.value
    }
}

/// 布局边距
public struct Margins {
    public let left: Int32
    public let top: Int32
    public let right: Int32
    public let bottom: Int32

    public init(left: Int32, top: Int32, right: Int32, bottom: Int32) {
        this.left = left
        this.top = top
        this.right = right
        this.bottom = bottom
    }

    public init(all: Int32) {
        left = all
        top = all
        right = all
        bottom = all
    }
}

/// 点坐标
public struct Point <: Equatable<Point> {
    public let x: Int32
    public let y: Int32

    public init(x: Int32, y: Int32) {
        this.x = x
        this.y = y
    }

    /// 偏移得到新点（值语义，不改自身）
    public func offset(dx: Int32, dy: Int32): Point {
        Point(x + dx, y + dy)
    }

    /// 转为底层绘制接口使用的交错数组 `[x, y]`
    public func toIntArray(): Array<Int32> {
        [x, y]
    }

    public operator func ==(other: Point): Bool {
        x == other.x && y == other.y
    }

    public operator func !=(other: Point): Bool {
        !(this == other)
    }
}

/// 点坐标（浮点版，对应 Qt 的 QPointF）
public struct PointF <: Equatable<PointF> {
    public let x: Float64
    public let y: Float64

    public init(x: Float64, y: Float64) {
        this.x = x
        this.y = y
    }

    public func offset(dx: Float64, dy: Float64): PointF {
        PointF(x + dx, y + dy)
    }

    /// 转为整数点（四舍五入）
    public func toPoint(): Point {
        Point(Int32(x + 0.5), Int32(y + 0.5))
    }

    public operator func ==(other: PointF): Bool {
        x == other.x && y == other.y
    }

    public operator func !=(other: PointF): Bool {
        !(this == other)
    }
}

/// 尺寸
public struct Size {
    public let width: Int32
    public let height: Int32

    public init(width: Int32, height: Int32) {
        this.width = width
        this.height = height
    }
}

/// 矩形区域
public struct Rect <: Equatable<Rect> {
    public let x: Int32
    public let y: Int32
    public let width: Int32
    public let height: Int32

    public init(x: Int32, y: Int32, width: Int32, height: Int32) {
        this.x = x
        this.y = y
        this.width = width
        this.height = height
    }

    public func left(): Int32 {
        x
    }
    public func top(): Int32 {
        y
    }
    public func right(): Int32 {
        x + width
    }
    public func bottom(): Int32 {
        y + height
    }
    public func center(): Point {
        Point(x + width / 2, y + height / 2)
    }

    /// 四边内缩/外扩得到新矩形（值语义）。
    ///
    /// **语义同 Qt `QRect::adjusted`**：四个参数分别加到左/上/右/下四条边上
    /// （即 `width += r - l`、`height += b - t`），所以"四周各收 48 的页边距"写
    /// `rect.adjusted(48, 48, -48, -48)` —— 这正是 CjMonitor PDF 报告里
    /// `left=48 / right=548` 硬编码想表达的意思。
    public func adjusted(l: Int32, t: Int32, r: Int32, b: Int32): Rect {
        Rect(x + l, y + t, width + r - l, height + b - t)
    }

    /// 点是否落在矩形内（左上闭、右下开，与 Qt QRect::contains 一致）
    public func contains(p: Point): Bool {
        p.x >= x && p.x < x + width && p.y >= y && p.y < y + height
    }

    /// 转为 `[x, y, width, height]`
    public func toIntArray(): Array<Int32> {
        [x, y, width, height]
    }

    /// 转为浮点矩形
    public func toRectF(): RectF {
        RectF(Float64(x), Float64(y), Float64(width), Float64(height))
    }

    public operator func ==(other: Rect): Bool {
        x == other.x && y == other.y && width == other.width && height == other.height
    }

    public operator func !=(other: Rect): Bool {
        !(this == other)
    }
}

/// 矩形区域（浮点版，对应 Qt 的 QRectF）
public struct RectF <: Equatable<RectF> {
    public let x: Float64
    public let y: Float64
    public let width: Float64
    public let height: Float64

    public init(x: Float64, y: Float64, width: Float64, height: Float64) {
        this.x = x
        this.y = y
        this.width = width
        this.height = height
    }

    public func left(): Float64 {
        x
    }
    public func top(): Float64 {
        y
    }
    public func right(): Float64 {
        x + width
    }
    public func bottom(): Float64 {
        y + height
    }
    public func center(): PointF {
        PointF(x + width / 2.0, y + height / 2.0)
    }

    /// 四边内缩/外扩得到新矩形（值语义），参数含义同 `Rect.adjusted`（Qt 语义：加到四条边上）
    public func adjusted(l: Float64, t: Float64, r: Float64, b: Float64): RectF {
        RectF(x + l, y + t, width + r - l, height + b - t)
    }

    public func contains(p: PointF): Bool {
        p.x >= x && p.x < x + width && p.y >= y && p.y < y + height
    }

    /// 转为 `[x, y, width, height]`（四舍五入取整）
    public func toIntArray(): Array<Int32> {
        [Int32(x + 0.5), Int32(y + 0.5), Int32(width + 0.5), Int32(height + 0.5)]
    }

    /// 转为整数矩形（四舍五入）
    public func toRect(): Rect {
        Rect(Int32(x + 0.5), Int32(y + 0.5), Int32(width + 0.5), Int32(height + 0.5))
    }

    /// 由四元组构造 —— 便于直接接住 `QPrinter.pageRect(unit)` / `paperRect(unit)` 的返回值
    public static func fromTuple(t: (Float64, Float64, Float64, Float64)): RectF {
        let (x, y, w, h) = t
        RectF(x, y, w, h)
    }

    public operator func ==(other: RectF): Bool {
        x == other.x && y == other.y && width == other.width && height == other.height
    }

    public operator func !=(other: RectF): Bool {
        !(this == other)
    }
}

/// 把点数组摊平成底层绘制接口使用的交错数组 `[x0, y0, x1, y1, ...]`
public func pointsToIntArray(points: Array<Point>): Array<Int32> {
    let out = Array<Int32>(points.size * 2, repeat: 0)
    for (i in 0..points.size) {
        out[i * 2] = points[i].x
        out[i * 2 + 1] = points[i].y
    }
    out
}

/// 刻度位置常量（对应 QSlider::TickPosition）
/// NoTicks=0 无刻度, TicksAbove=1 上方, TicksBelow=2 下方,
/// TicksLeft=3 左侧, TicksRight=4 右侧, TicksBothSides=5 两侧
public class TickPosition {
    /// 无刻度
    public static let NoTicks: Int32 = 0
    /// 刻度在上方（水平滑动条）或右侧（垂直滑动条）
    public static let TicksAbove: Int32 = 1
    /// 刻度在下方（水平滑动条）或左侧（垂直滑动条）
    public static let TicksBelow: Int32 = 2
    /// 刻度在左侧（垂直滑动条）
    public static let TicksLeft: Int32 = 3
    /// 刻度在右侧（垂直滑动条）
    public static let TicksRight: Int32 = 4
    /// 刻度在两侧
    public static let TicksBothSides: Int32 = 5
}

/// 边框形状常量（对应 QFrame::Shape）
/// NoFrame=0 无边框, Box=1 矩形框, Panel=2 面板,
/// WinPanel=3 Windows风格面板, HLine=4 水平线, VLine=5 垂直线, StyledPanel=6 样式面板
public class FrameShape {
    /// 无边框
    public static let NoFrame: Int32 = 0
    /// 矩形边框
    public static let Box: Int32 = 1
    /// 面板边框
    public static let Panel: Int32 = 2
    /// Windows风格面板边框
    public static let WinPanel: Int32 = 3
    /// 水平分隔线
    public static let HLine: Int32 = 4
    /// 垂直分隔线
    public static let VLine: Int32 = 5
    /// 样式化面板边框
    public static let StyledPanel: Int32 = 6
}

/// 边框阴影常量（对应 QFrame::Shadow）
/// Plain=16 平面, Raised=32 凸起, Sunken=48 凹陷
public class FrameShadow {
    /// 平面（无边框阴影效果）
    public static let Plain: Int32 = 16
    /// 凸起效果
    public static let Raised: Int32 = 32
    /// 凹陷效果
    public static let Sunken: Int32 = 48
}

/// 水平文本对齐（简洁数字常量，方便调用，避免记 Qt 长位标志）
/// 数字约定：0=居中, 1=左对齐, 2=右对齐
/// 默认左对齐由 Qt 原生保障（QLineEdit/QTextEdit 默认即左对齐）
public class HAlign {
    /// 居中对齐
    public static let Center: Int32 = 0
    /// 左对齐（Qt 默认行为）
    public static let Left: Int32 = 1
    /// 右对齐
    public static let Right: Int32 = 2

    /// 转换为 Qt 对齐位标志（Int32），供各控件 setAlignment 使用
    /// 非左/中/右的非法值回落为左对齐（水平默认）
    public static func toAlignment(align: Int32): Int32 {
        if (align == Center) {
            return Alignment.Center.value
        } else if (align == Left) {
            return Alignment.Default.value
        } else if (align == Right) {
            return Alignment.Right.value + Alignment.VCenter.value
        } else {
            return Alignment.Default.value
        }
    }
}
