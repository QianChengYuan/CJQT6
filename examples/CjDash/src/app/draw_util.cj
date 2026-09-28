package CjDash.app

import std.collection.*
import cjqt6.paint.*

// ============================================================
// 自绘小工具（M3 指标板与 M4 PDF 报告共用）
// ------------------------------------------------------------
// 放在 `CjDash.app` 而不是 `ui`：`report` 包也要画折线，若放进 `ui`，
// `report → ui` 会与 `ui → report`（导出按钮）形成包循环。
// ============================================================

/// RGB → QColor
public func rgb(c: Rgb): QColor {
    QColor(c.r, c.g, c.b)
}

/// 全透明（"无描边"用；★ 只有 rgba，没有 rgb）
public func clear(): QColor {
    QColor.rgba(0, 0, 0, 0)
}

/// 折线点：把数值序列归一化到 `x..x+w` / `y..y+h`，返回交错坐标 [x0,y0,x1,y1,...]
public func sparklinePoints(values: ArrayList<Float64>, x: Int32, y: Int32, w: Int32, h: Int32): Array<Int32> {
    let n = values.size
    if (n < 2) {
        return Array<Int32>(0, repeat: 0)
    }
    var lo = values[0]
    var hi = values[0]
    for (v in values) {
        if (v < lo) {
            lo = v
        }
        if (v > hi) {
            hi = v
        }
    }
    var span = hi - lo
    if (span < 0.0001) {
        span = 1.0
    }
    let pts = ArrayList<Int32>()
    var i: Int64 = 0
    while (i < n) {
        let px = x + Int32(Int64(w) * i / (n - 1))
        let ratio = (values[i] - lo) / span
        let py = y + h - Int32(Float64(h) * ratio)
        pts.add(px)
        pts.add(py)
        i = i + 1
    }
    toIntArray(pts)
}

/// 在折线两端补基线，形成可填充的面积多边形
public func sparklineArea(line: Array<Int32>, x: Int32, baselineY: Int32, w: Int32): Array<Int32> {
    let out = ArrayList<Int32>()
    var i: Int64 = 0
    while (i < line.size) {
        out.add(line[i])
        i = i + 1
    }
    out.add(x + w)
    out.add(baselineY)
    out.add(x)
    out.add(baselineY)
    toIntArray(out)
}

public func toIntArray(src: ArrayList<Int32>): Array<Int32> {
    let arr = Array<Int32>(src.size, repeat: 0)
    var i: Int64 = 0
    while (i < src.size) {
        arr[i] = src[i]
        i = i + 1
    }
    arr
}

/// 保留一位小数（沿用 CjMonitor `common/sample.cj` 的写法，避免引入额外依赖）
public func fmt1(v: Float64): String {
    let scaled = v * 10.0
    let rounded = if (scaled >= 0.0) {
        Int64(scaled + 0.5)
    } else {
        Int64(scaled - 0.5)
    }
    let neg = rounded < 0
    let abs = if (neg) {
        -rounded
    } else {
        rounded
    }
    let head = abs / 10
    let tail = abs % 10
    let body = "${head}.${tail}"
    if (neg) {
        "-" + body
    } else {
        body
    }
}
