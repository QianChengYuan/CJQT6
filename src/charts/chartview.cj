package cjqt6.charts

import cjqt6.core.*

// ============================================================
// QChartView FFI 声明
// ============================================================

foreign func qChartViewCreate(): Int64

foreign func qChartViewDelete(ptr: Int64): Unit

foreign func qChartViewSetChart(ptr: Int64, chartPtr: Int64): Unit

foreign func qChartViewSetRenderHint(ptr: Int64, hint: Int32, enabled: Int32): Unit

foreign func qChartViewRenderHint(ptr: Int64, hint: Int32): Int32

// widget 基类方法（foreign func 默认包私有，跨包需重新声明，链接同一符号）
foreign func qWidgetShow(ptr: Int64): Unit

foreign func qWidgetResize(ptr: Int64, width: Int32, height: Int32): Unit

// ============================================================
// QChartView - 图表视图 widget
//
// 显示 QChart 的 QGraphicsView 子类。使用方式：
//   let view = QChartView()
//   view.setChart(chart)
//   view.resize(640, 480)
//   view.show()
//
// 所有权：setChart 后 view 接管 chart 所有权，view 析构时级联释放 chart 及其 series/axis。
// ============================================================

public class QChartView {
    private var ptr: Int64 = 0
    private var closed: Bool = false

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    private func checkValid(): Unit {
        if (ptr == 0 || closed) {
            throw ResourceDisposedException("QChartView already deleted")
        }
    }

    /// 创建图表视图
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe { ptr = qChartViewCreate() }
        if (ptr == 0) {
            throw CreateFailedException("QChartView create failed")
        }
        trackObject(ptr)
    }

    /// 设置要显示的图表；设置后 view 接管 chart 所有权
    public func setChart(chart: QChart): Unit {
        checkValid()
        unsafe { qChartViewSetChart(ptr, chart.getPtr()) }
    }

    /// 设置极坐标图；设置后 view 接管 polar 所有权
    public func setChart(polar: QPolarChart): Unit {
        checkValid()
        unsafe { qChartViewSetChart(ptr, polar.getPtr()) }
    }

    /// 开启/关闭渲染提示（抗锯齿等）
    ///
    /// `hint` 传 `RenderHint.Xxx.value`（见 `cjqt6.paint`），如
    /// `view.setRenderHint(RenderHint.Antialiasing.value)` 开启抗锯齿。
    public func setRenderHint(hint: Int32, enabled!: Bool = true): Unit {
        checkValid()
        unsafe { qChartViewSetRenderHint(ptr, hint, if (enabled) {
            1
        } else {
            0
        }) }
    }

    /// 查询某渲染提示是否已开启
    public func renderHint(hint: Int32): Bool {
        checkValid()
        unsafe { qChartViewRenderHint(ptr, hint) != 0 }
    }

    /// 显示窗口
    public func show(): Unit {
        checkValid()
        unsafe { qWidgetShow(ptr) }
    }

    /// 调整窗口大小
    public func resize(width: Int32, height: Int32): Unit {
        checkValid()
        unsafe { qWidgetResize(ptr, width, height) }
    }

    public func getPtr(): Int64 {
        ptr
    }

    /// 释放资源；会级联释放已 setChart 的 QChart 及其 series/axis
    public func close(): Unit {
        if (!closed && ptr != 0) {
            untrackObject(ptr)
            unsafe { qChartViewDelete(ptr) }
            ptr = 0
            closed = true
        }
    }
}
