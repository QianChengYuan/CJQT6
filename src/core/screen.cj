package cjqt6.core

// ============================================================
// QScreen - 屏幕信息
// ============================================================

foreign func qScreenPrimaryDpiX(): Float64

foreign func qScreenPrimaryDpiY(): Float64

foreign func qScreenPrimaryPhysicalDpiX(): Float64

foreign func qScreenPrimaryPhysicalDpiY(): Float64

foreign func qScreenPrimaryDevicePixelRatio(): Float64

foreign func qScreenPrimaryWidth(): Int32

foreign func qScreenPrimaryHeight(): Int32

foreign func qScreenPrimaryRefreshRate(): Float64

// 主屏可用区域（工作区，排除任务栏 / Dock）
foreign func qScreenPrimaryAvailableX(): Int32

foreign func qScreenPrimaryAvailableY(): Int32

foreign func qScreenPrimaryAvailableWidth(): Int32

foreign func qScreenPrimaryAvailableHeight(): Int32

/// 主屏幕信息查询，提供主屏分辨率、DPI、刷新率等静态查询（静态方法，无需实例化）
public class QScreen {
    public static func primaryDpiX(): Float64 {
        unsafe { return qScreenPrimaryDpiX() }
    }

    public static func primaryDpiY(): Float64 {
        unsafe { return qScreenPrimaryDpiY() }
    }

    public static func primaryPhysicalDpiX(): Float64 {
        unsafe { return qScreenPrimaryPhysicalDpiX() }
    }

    public static func primaryPhysicalDpiY(): Float64 {
        unsafe { return qScreenPrimaryPhysicalDpiY() }
    }

    public static func primaryDevicePixelRatio(): Float64 {
        unsafe { return qScreenPrimaryDevicePixelRatio() }
    }

    public static func primaryWidth(): Int32 {
        unsafe { return qScreenPrimaryWidth() }
    }

    public static func primaryHeight(): Int32 {
        unsafe { return qScreenPrimaryHeight() }
    }

    public static func primaryRefreshRate(): Float64 {
        unsafe { return qScreenPrimaryRefreshRate() }
    }

    /// 主屏可用区左上角 X（工作区，已排除任务栏 / Dock）
    public static func primaryAvailableX(): Int32 {
        unsafe { return qScreenPrimaryAvailableX() }
    }

    /// 主屏可用区左上角 Y
    public static func primaryAvailableY(): Int32 {
        unsafe { return qScreenPrimaryAvailableY() }
    }

    /// 主屏可用区宽度（工作区宽度；与 `primaryWidth()` 的整屏宽度可能不同）
    public static func primaryAvailableWidth(): Int32 {
        unsafe { return qScreenPrimaryAvailableWidth() }
    }

    /// 主屏可用区高度
    public static func primaryAvailableHeight(): Int32 {
        unsafe { return qScreenPrimaryAvailableHeight() }
    }

    /// 主屏可用区几何 (x, y, width, height)
    ///
    /// 贴边/贴角定位应当用它而不是 `primaryWidth()/primaryHeight()`：
    /// 整屏尺寸包含任务栏占用的区域，按它把窗口贴到屏幕底部会被任务栏压住。
    public static func primaryAvailableGeometry(): (Int32, Int32, Int32, Int32) {
        (primaryAvailableX(), primaryAvailableY(), primaryAvailableWidth(), primaryAvailableHeight())
    }

    /// DPI缩放因子（primaryDevicePixelRatio的语义化别名）
    public static func scaleFactor(): Float64 {
        primaryDevicePixelRatio()
    }

    /// 逻辑像素转物理像素
    public static func logicalToPhysical(logical: Int32): Int32 {
        Int32(Float64(logical) * scaleFactor())
    }

    /// 物理像素转逻辑像素
    public static func physicalToLogical(physical: Int32): Int32 {
        Int32(Float64(physical) / scaleFactor())
    }
}
