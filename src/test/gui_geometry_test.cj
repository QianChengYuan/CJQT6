package cjqt6.test

import cjqt6.gui.*
import std.unittest.*

// =====================================================================
// 几何值类型测试（G9）
//
// 这些类型是**纯仓颉值类型**：不持有 native 指针、不进对象存活表、没有 close()。
// 它们存在的意义是让 M3/M4 的绘制与排版代码从"下标算术 + 硬编码页边距"
// 变成可读的语义操作（Point.offset / Rect.adjusted / RectF.fromTuple）。
// =====================================================================

@Test
class GuiGeometryTests {
    @TestCase
    func testPointBasics() {
        let p = Point(3, 4)
        @Expect(p.x, 3)
        @Expect(p.y, 4)
        // 值语义：offset 返回新对象，不改自身
        @Expect(p.offset(2, -1), Point(5, 3))
        @Expect(p, Point(3, 4))
        @Expect(p == Point(3, 4), true)
        @Expect(p != Point(3, 5), true)
        @Expect(p.toIntArray().size, 2)
        @Expect(p.toIntArray()[0], 3)
        @Expect(p.toIntArray()[1], 4)
    }

    @TestCase
    func testPointFBasics() {
        let p = PointF(1.5, 2.5)
        @Expect(p.offset(0.5, 0.5), PointF(2.0, 3.0))
        @Expect(p.toPoint(), Point(2, 3))
        @Expect(p == PointF(1.5, 2.5), true)
    }

    @TestCase
    func testRectBasicsAndAdjusted() {
        let r = Rect(0, 0, 100, 200)
        @Expect(r.left(), 0)
        @Expect(r.top(), 0)
        @Expect(r.right(), 100)
        @Expect(r.bottom(), 200)
        @Expect(r.center(), Point(50, 100))

        let inner = r.adjusted(10, 20, -10, -20)
        @Expect(inner.x, 10)
        @Expect(inner.y, 20)
        @Expect(inner.width, 80)
        @Expect(inner.height, 160)

        @Expect(r.contains(Point(0, 0)), true)
        @Expect(r.contains(Point(99, 199)), true)
        // 右下边界为开区间（与 Qt QRect::contains 一致）
        @Expect(r.contains(Point(100, 199)), false)
        @Expect(r.contains(Point(0, 200)), false)
        @Expect(r.contains(Point(-1, 0)), false)

        @Expect(r.toIntArray().size, 4)
        @Expect(r.toIntArray()[2], 100)
        @Expect(r == Rect(0, 0, 100, 200), true)
    }

    /// G9 的核心收益：把 CjMonitor 里 `left=48 / right=548` 那类硬编码页边距
    /// 换成"基于可打印区域 + adjusted"
    @TestCase
    func testRectFPrinterLayoutPattern() {
        // 模拟 QPrinter.pageRect(PrinterUnit.point()) 的四元组（A4 点单位约 595 x 842）
        let page = RectF.fromTuple((0.0, 0.0, 595.0, 842.0))
        @Expect(page.right(), 595.0)
        @Expect(page.bottom(), 842.0)

        // 四周各留 48 的版心区域 —— 替代硬编码的 48 / 548
        let area = page.adjusted(48.0, 48.0, -48.0, -48.0)
        @Expect(area.x, 48.0)
        @Expect(area.y, 48.0)
        @Expect(area.width, 499.0)
        @Expect(area.height, 746.0)
        @Expect(area.right(), 547.0)

        @Expect(page.contains(PointF(10.0, 10.0)), true)
        @Expect(page.contains(PointF(600.0, 10.0)), false)
        @Expect(area.toRect().width, 499)
        @Expect(area.toIntArray()[3], 746)
        @Expect(page.toIntArray()[2], 595)
    }

    @TestCase
    func testPointsToIntArray() {
        let pts = [Point(1, 2), Point(3, 4), Point(5, 6)]
        let flat = pointsToIntArray(pts)
        @Expect(flat.size, 6)
        @Expect(flat[0], 1)
        @Expect(flat[1], 2)
        @Expect(flat[2], 3)
        @Expect(flat[3], 4)
        @Expect(flat[4], 5)
        @Expect(flat[5], 6)
        // 空数组不崩
        @Expect(pointsToIntArray(Array<Point>()).size, 0)
    }
}
