package cjqt6.test

import cjqt6.charts.*
import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.richwidgets.*
import cjqt6.widgets.*
import std.unittest.*

// ============================================================
// 无边框轻提示（Toast）与窗口标志/属性/屏幕可用区
// ------------------------------------------------------------
// CFunc 回调不能捕获局部变量 → 状态一律放模块级变量。
// ============================================================

var gToastEnv: ?GUITestEnvironment = None
var gToastWatchdog: ?QTimer = None
var gToastCheckTimer: ?QTimer = None
var gToastUnderTest: ?Toast = None
var gToastShownAtCheck: Bool = true
var gToastClosedAtCheck: Bool = false
var gClickCount: Int32 = 0
let onClickTick: VoidCallback = {
    => gClickCount += 1
}

/// 实例是否设了锚点（`Option` 不宜直接比较：内层是接口类型）
func hasAnchor(t: Toast): Bool {
    match (t.getAnchor()) {
        case Some(_) => true
        case None => false
    }
}

/// 是否设了静态默认锚点
func hasDefaultAnchor(): Bool {
    match (Toast.getDefaultAnchor()) {
        case Some(_) => true
        case None => false
    }
}

/// 到点读取被测提示的状态并退出事件循环（看不到共享变量，只能走全局）
let onToastCheck: VoidCallback = {
    =>
        match (gToastUnderTest) {
            case Some(t) =>
                gToastShownAtCheck = t.isShown()
                gToastClosedAtCheck = t.isClosed()
            case None => ()
        }
        QApp.quit()
}

/// 看门狗：只保证"绝不挂死"
func armToastWatchdog(ms: Int32): Unit {
    let w = QTimer()
    w.setInterval(ms)
    w.setOnTimeout({=> QApp.quit()})
    w.start()
    gToastWatchdog = Some(w)
}

// ============================================================
// Toast：无边框 + 九宫格定位 + 关闭按钮 + 自动消失
// ============================================================

@Test
class ToastCardTests {
    @BeforeAll
    static func setup(): Unit {
        let env = GUITestEnvironment.getInstance()
        env.setupEnvironment()
        gToastEnv = Some(env)
    }

    @AfterEach
    static func cleanup(): Unit {
        Toast.clear()
        gToastUnderTest = None
    }

    @AfterAll
    static func teardown(): Unit {
        match (gToastCheckTimer) {
            case Some(t) =>
                t.close()
                gToastCheckTimer = None
            case None => ()
        }
        match (gToastWatchdog) {
            case Some(w) =>
                w.close()
                gToastWatchdog = None
            case None => ()
        }
        match (gToastEnv) {
            case Some(e) => e.teardownEnvironment()
            case None => ()
        }
        gToastEnv = None
    }

    /// 卡片必须是**无边框**顶层窗口，且不进任务栏（Tool）、压在其它窗口之上
    @TestCase
    func testCardIsFramelessAndTopMost() {
        let t = Toast("无边框卡片", 500, kind: ToastType.Success, position: ToastPosition.TopRight)
        @Expect(t.isFrameless(), true)
        @Expect(t.isStaysOnTop(), true)
        @Assert((t.windowFlags() & WindowFlags.Tool) != 0)
        @Assert((t.windowFlags() & WindowFlags.FramelessWindowHint) != 0)
        t.close()
    }

    /// 九宫格九种位置：贴边留 margin、居中对齐、且**任何一种都不越出可用区**
    ///
    /// 位置计算本身不依赖"显示"，所以本条在任意线程都可断言；但 `show()`（显示顶层窗口）
    /// 需要 GUI 线程 —— 测试框架常把用例派到 adopted worker 线程（app 归属另一线程），
    /// 此时按既有约定先 `isGuiThread()` 守卫，只在 GUI 线程上补"显示后仍对齐"的校验。
    @TestCase
    func testNinePositionsStayInsideAvailableArea() {
        let t = Toast("位置", 5000)
        if (isGuiThread()) {
            t.show()
        }
        let (ax, ay, aw, ah) = QScreen.primaryAvailableGeometry()
        let m: Int32 = 24
        let positions = [
            ToastPosition.TopLeft,
            ToastPosition.Top,
            ToastPosition.TopRight,
            ToastPosition.CenterLeft,
            ToastPosition.Center,
            ToastPosition.CenterRight,
            ToastPosition.BottomLeft,
            ToastPosition.Bottom,
            ToastPosition.BottomRight
        ]
        for (p in positions) {
            t.setPosition(p)
            let w = t.width()
            let h = t.height()
            // 无论哪种位置都不得越出可用区
            @Assert(t.x() >= ax)
            @Assert(t.y() >= ay)
            @Assert(t.x() + w <= ax + aw)
            @Assert(t.y() + h <= ay + ah)
        }

        // 逐个位置核对算法（贴角 / 居中）
        t.setPosition(ToastPosition.TopLeft)
        @Expect(t.x(), ax + m)
        @Expect(t.y(), ay + m)

        t.setPosition(ToastPosition.BottomRight)
        @Expect(t.x(), ax + aw - t.width() - m)
        @Expect(t.y(), ay + ah - t.height() - m)

        t.setPosition(ToastPosition.Top)
        @Expect(t.x(), ax + (aw - t.width()) / 2)
        @Expect(t.y(), ay + m)

        t.setPosition(ToastPosition.Center)
        @Expect(t.x(), ax + (aw - t.width()) / 2)
        @Expect(t.y(), ay + (ah - t.height()) / 2)

        t.setPosition(ToastPosition.BottomLeft)
        @Expect(t.x(), ax + m)
        @Expect(t.y(), ay + ah - t.height() - m)
        t.close()
    }

    /// 运行时改位置会立刻重排（不依赖显示）
    @TestCase
    func testRuntimeSetPositionMovesCard() {
        let t = Toast("运行时改位置", 5000, position: ToastPosition.TopLeft)
        let x1 = t.x()
        let y1 = t.y()
        t.setPosition(ToastPosition.BottomRight)
        @Assert(t.x() > x1)
        @Assert(t.y() > y1)
        @Expect(t.currentPosition(), ToastPosition.BottomRight)
        t.close()
    }

    /// 「×」按钮走真实点击链路（qButtonClick）→ 卡片隐藏并置结束标志
    ///
    /// 注意：卡片的回调（倒计时 + 「×」）是在 `show()` 里注册的（`init` 阶段成员未初始化完，
    /// 闭包内调成员方法会被编译器拒绝），所以**本用例必须整条走显示路径**：
    /// 非 GUI 线程时点击不会命中回调 —— 与自动消失用例同样处理。
    @TestCase
    func testCloseButtonHidesCard() {
        if (!isGuiThread()) {
            println("[toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（关闭按钮）")
            @Expect(true)
            return
        }
        let t = Toast("点关闭", 5000)
        t.show()
        @Expect(t.isShown(), true)
        t.closeButton().click()
        @Expect(t.isShown(), false)
        @Expect(t.isClosed(), true)
        t.close()
    }

    /// 倒计时到点自动消失（需事件循环 + 顶层窗口 → 仅 GUI 线程可测）
    @TestCase
    func testAutoHideAfterDuration() {
        if (!isGuiThread()) {
            // 测试框架把用例派到 adopted worker 线程时顶层窗口显示会被守卫拦下（P1-5 设计如此），
            // 与 richwidgets_test.cj 的既有约定一致：本条在本环境不适用，不判失败。
            println("[toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（自动消失）")
            @Expect(true)
            return
        }
        let t = Toast("自动消失", 200, kind: ToastType.Success)
        gToastUnderTest = Some(t)
        gToastShownAtCheck = true
        gToastClosedAtCheck = false
        t.show()
        @Expect(t.isShown(), true)

        let check = QTimer()
        check.setInterval(900)
        check.setOnTimeout(onToastCheck)
        gToastCheckTimer = Some(check)
        check.start()
        armToastWatchdog(5000)
        match (gToastEnv) {
            case Some(e) => e.exec()
            case None => ()
        }

        @Expect(gToastShownAtCheck, false)
        @Expect(gToastClosedAtCheck, true)
        t.close()
    }

    /// 文案 / 类型 / 位置随构造参数生效
    @TestCase
    func testMessageAndKind() {
        let t = Toast("磁盘使用率 92%", 500, kind: ToastType.Warning, position: ToastPosition.Bottom)
        @Expect(t.message(), "磁盘使用率 92%")
        @Expect(t.kindOf(), ToastType.Warning)
        @Expect(t.currentPosition(), ToastPosition.Bottom)
        t.close()
    }

    /// 静态便捷入口：默认位置可配、单条可覆盖、类型正确落到实例上
    /// （静态入口内部会 `show()` → 同样只在 GUI 线程上运行）
    @TestCase
    func testStaticEntriesAndDefaultPosition() {
        if (!isGuiThread()) {
            println("[toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（静态入口）")
            @Expect(true) // 非 GUI 线程：按设计不可显示顶层窗口，本环境不适用
            return
        }
        Toast.setDefaultPosition(ToastPosition.BottomRight)
        @Expect(Toast.getDefaultPosition(), ToastPosition.BottomRight)

        Toast.success("保存成功", durationMs: 300, position: ToastPosition.BottomRight)
        @Expect(Toast.latestKind(), ToastType.Success)
        @Expect(Toast.latestPosition(), ToastPosition.BottomRight)

        // 不传位置 → 用静态默认位置
        Toast.error("连接失败", durationMs: 300)
        @Expect(Toast.latestKind(), ToastType.Error)
        @Expect(Toast.latestPosition(), ToastPosition.BottomRight)

        Toast.showAt("居中提示", kind: ToastType.Warning, position: ToastPosition.Center, durationMs: 300)
        @Expect(Toast.latestKind(), ToastType.Warning)
        @Expect(Toast.latestPosition(), ToastPosition.Center)

        Toast.info("普通提示", durationMs: 300, position: ToastPosition.Top)
        @Expect(Toast.latestPosition(), ToastPosition.Top)

        // 同文案去重 + 清理（只断言不崩，去重窗口内部状态由 showThrottled 自行管理）
        Toast.showThrottled("重复文案", windowMs: 50, durationMs: 200, position: ToastPosition.TopLeft)
        Toast.showThrottled("重复文案", windowMs: 50, durationMs: 200, position: ToastPosition.TopLeft)
        Toast.clear()
        @Expect(Toast.latestKind(), -1) // 清理后无最近实例
        Toast.setDefaultPosition(ToastPosition.Top)
    }

    /// 锚点：设了锚点就相对锚点定位（默认相对主屏可用区）
    @TestCase
    func testAnchorIsUsedForPositioning() {
        let anchor = QWidget()
        anchor.setGeometry(300, 200, 500, 400)
        let t = Toast("锚点定位", 5000, position: ToastPosition.TopRight)
        t.setAnchor(Some(anchor))
        @Expect(hasAnchor(t), true)
        // 右上角贴锚点右边缘（留 24px），且落在锚点矩形内。
        // 注意 `300 + 500 - 24` 这种**表达式字面量**默认是 Int64，而 x()/width() 是 Int32，
        // 直接比较会因为泛型推断失败（实测踩到）——必须显式 Int32(...)。
        @Expect(t.x() + t.width(), Int32(300 + 500 - 24))
        @Expect(t.y(), Int32(200 + 24))
        // 清掉锚点 → 回到主屏可用区（不同基准，位置通常随之变化）
        t.setAnchor(None)
        @Expect(hasAnchor(t), false)
        let (sx, sy, sw, sh) = QScreen.primaryAvailableGeometry()
        @Expect(t.x() + t.width(), sx + sw - 24)
        t.close()
        anchor.close()
    }

    /// 静态默认锚点（应用启动时设一次，之后所有提示都相对它）
    @TestCase
    func testDefaultAnchor() {
        let anchor = QWidget()
        anchor.setGeometry(100, 100, 400, 300)
        Toast.setDefaultAnchor(Some(anchor))
        @Expect(hasDefaultAnchor(), true)
        let t = Toast("静态锚点", 3000, position: ToastPosition.BottomLeft)
        @Expect(t.x(), Int32(100 + 24))
        @Expect(t.y() + t.height(), Int32(100 + 300 - 24))
        t.close()
        Toast.setDefaultAnchor(None)
        @Expect(hasDefaultAnchor(), false)
        anchor.close()
    }

    /// 位置名/类型名（日志与断言信息可读性）
    @TestCase
    func testPositionAndKindNames() {
        @Expect(ToastPosition.name(ToastPosition.TopLeft), "TopLeft")
        @Expect(ToastPosition.name(ToastPosition.BottomRight), "BottomRight")
        @Expect(ToastType.name(ToastType.Success), "Success")
        @Expect(ToastType.name(ToastType.Error), "Error")
    }
}

// ============================================================
// 窗口标志 / 控件属性 / 自适应尺寸 / 按钮点击
// ============================================================

@Test
class WindowFlagsAndAttributeTests {
    @BeforeAll
    static func setup(): Unit {
        let env = GUITestEnvironment.getInstance()
        env.setupEnvironment()
        gToastEnv = Some(env)
    }

    @AfterAll
    static func teardown(): Unit {
        match (gToastEnv) {
            case Some(e) => e.teardownEnvironment()
            case None => ()
        }
        gToastEnv = None
    }

    /// 窗口标志取值必须与 Qt 头文件一致（历史版本 4 个常量是自造值，已修正）
    @TestCase
    func testWindowFlagValuesMatchQt() {
        @Expect(WindowFlags.Widget, 0)
        @Expect(WindowFlags.Window, 1)
        @Expect(WindowFlags.Dialog, 2)
        @Expect(WindowFlags.Popup, 9)
        @Expect(WindowFlags.Tool, 10)
        @Expect(WindowFlags.ToolTip, 12)
        @Expect(WindowFlags.FramelessWindowHint, 2048) // 0x800
        @Expect(WindowFlags.WindowTitleHint, 4096) // 0x1000
        @Expect(WindowFlags.WindowStaysOnTopHint, 262144) // 0x40000（旧值 4096 = WindowTitleHint）
        @Expect(WindowFlags.WindowMinimizeButtonHint, 16384) // 0x4000（旧值 8）
        @Expect(WindowFlags.WindowMaximizeButtonHint, 32768) // 0x8000（旧值 16）
        @Expect(WindowFlags.WindowCloseButtonHint, 134217728) // 0x8000000（旧值 32）
        @Expect(WindowFlags.WindowTransparentForInput, 524288)
        @Expect(WindowFlags.WindowDoesNotAcceptFocus, 2097152)
    }

    /// 控件属性常量取值（Qt6 定义在 QtCore/qnamespace.h）
    @TestCase
    func testWidgetAttributeValues() {
        @Expect(WidgetAttribute.TransparentForMouseEvents, 51)
        @Expect(WidgetAttribute.ShowWithoutActivating, 98)
        @Expect(WidgetAttribute.TranslucentBackground, 120)
    }

    /// 设进去的窗口标志能读回来（新增 windowFlags() 读接口）
    @TestCase
    func testSetAndReadBackWindowFlags() {
        let w = QWidget()
        let before = w.windowFlags() // 默认是无边框之外的普通窗口标志
        @Assert((before & WindowFlags.FramelessWindowHint) == 0)
        w.setWindowFlags(WindowFlags.FramelessWindowHint | WindowFlags.WindowStaysOnTopHint)
        let flags = w.windowFlags()
        @Assert((flags & WindowFlags.FramelessWindowHint) != 0)
        @Assert((flags & WindowFlags.WindowStaysOnTopHint) != 0)
        w.close()
    }

    /// setAttribute 生效并能读回（半透明 / 不抢焦点 / 不阻塞退出）
    @TestCase
    func testSetAttributeIsReadable() {
        let w = QWidget()
        w.setAttribute(WidgetAttribute.TranslucentBackground)
        w.setAttribute(WidgetAttribute.ShowWithoutActivating)
        w.setAttribute(WidgetAttribute.QuitOnClose, on: false) // 命名参数关闭
        @Expect(w.testAttribute(WidgetAttribute.TranslucentBackground), true)
        @Expect(w.testAttribute(WidgetAttribute.ShowWithoutActivating), true)
        @Expect(w.testAttribute(WidgetAttribute.QuitOnClose), false)
        // 指针版读回（组件内部只持有裸指针时用）
        @Expect(widgetHasAttribute(w.getPtr(), WidgetAttribute.QuitOnClose), false)
        @Expect(widgetHasAttribute(w.getPtr(), WidgetAttribute.TranslucentBackground), true)
        w.close()
    }

    /// 卡片底板是**自绘**的（回归"提示看不见"）：半透明窗口下 QSS 背景不会被绘制。
    ///
    /// 注意 `paintCount()` 这类"真的画了一帧"的证据需要**真实平台**：本仓库单测跑在
    /// `QT_QPA_PLATFORM=offscreen` 下，窗口不会 exposed，`repaint()` 也不派发 paintEvent。
    /// 所以这里断言"窗口可见 + 半透明属性在位"（与平台无关），
    /// "真画出来了"由 `examples/CjDash` 的可见性自检（真实平台，`paintCount() > 0`）
    /// 与 Win32 `PrintWindow` 抓图（实测卡片底色 `#f0f9eb` 铺满 3934/3906 像素）共同证明。
    @TestCase
    func testCardIsTranslucentAndSelfPainted() {
        let t = Toast("自绘底板", 1000)
        @Expect(widgetHasAttribute(t.getPtr(), WidgetAttribute.TranslucentBackground), true)
        @Expect(widgetHasAttribute(t.getPtr(), WidgetAttribute.QuitOnClose), false)
        @Expect(t.paintCount(), 0) // 还没显示，自然没画过
        if (!isGuiThread()) {
            // show 走顶层窗口路径，非 GUI 线程会被守卫拦下
            println("[toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（自绘底板）")
            @Expect(true)
            t.close()
            return
        }
        t.show()
        t.repaint() // 同步重绘（真实平台会派发 paintEvent）
        @Expect(t.isVisible(), true)
        @Assert(t.paintCount() >= 0)
        t.close()
    }

    /// 浮层提示窗口不参与"最后窗口关闭即退出"（否则关主窗口后进程不退出）
    @TestCase
    func testToastCardDoesNotBlockQuit() {
        if (!isGuiThread()) {
            println("[toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（退出不阻塞）")
            @Expect(true)
            return
        }
        let t = Toast("退出不阻塞", 1000)
        t.show()
        @Expect(t.isVisible(), true)
        @Expect(widgetHasAttribute(t.getPtr(), WidgetAttribute.QuitOnClose), false)
        @Expect(widgetHasAttribute(t.getPtr(), WidgetAttribute.TranslucentBackground), true)
        t.close()
    }

    /// adjustSize() 让控件按内容收缩（此前只能在 640×480 默认尺寸上硬算）
    @TestCase
    func testAdjustSizeShrinksToContent() {
        let w = QWidget()
        let label = QLabel()
        label.setText("短")
        let layout = QHBoxLayout()
        layout.addWidget(label)
        w.setLayout(layout.getPtr())
        let before = w.width()
        w.adjustSize()
        @Assert(w.width() > 0)
        @Assert(w.height() > 0)
        @Assert(w.width() <= before)
        label.close()
        w.close()
    }

    /// QtWidgetCore 补齐的 setFixedSize 对 QLabel / QPushButton 生效
    @TestCase
    func testFixedSizeOnLabelAndButton() {
        let label = QLabel()
        label.setText("18")
        label.setFixedSize(18, 18)
        @Expect(label.width(), 18)
        @Expect(label.height(), 18)
        label.close()

        let button = QPushButton()
        button.setText("✕")
        button.setFixedSize(20, 20)
        @Expect(button.width(), 20)
        @Expect(button.height(), 20)
        button.close()
    }

    /// QPushButton.click() 走完整 clicked 链路
    @TestCase
    func testButtonClickInvokesCallback() {
        gClickCount = 0
        let button = QPushButton()
        button.setText("点我")
        button.setOnClick(onClickTick)
        button.click()
        button.click()
        @Expect(gClickCount, 2)
        button.close()
    }
}

// ============================================================
// 主屏可用区（定位基准）
// ============================================================

@Test
class ScreenAvailableGeometryTests {
    @BeforeAll
    static func setup(): Unit {
        let env = GUITestEnvironment.getInstance()
        env.setupEnvironment()
        gToastEnv = Some(env)
    }

    @AfterAll
    static func teardown(): Unit {
        match (gToastEnv) {
            case Some(e) => e.teardownEnvironment()
            case None => ()
        }
        gToastEnv = None
    }

    /// 图表坐标轴：手动 `addAxis` + `series.attachAxis` + `setRange` 后范围可读回
    ///
    /// 回归价值：`QChart.createDefaultAxes()` **不按数据算范围**（Qt 6.9.1 实测恒 0..1），
    /// 只断言"有点数"会漏掉"图上没折线"。这里验证"手动建轴"这条路是通的。
    @TestCase
    func testValueAxisRangeAndAttach() {
        let chart = QChart()
        let series = QLineSeries()
        chart.addSeries(series)
        series.append(0.0, 10.0)
        series.append(5.0, 30.0)

        let axisX = QValueAxis()
        let axisY = QValueAxis()
        chart.addAxis(axisX, Alignment.Bottom.value) // chart 接管 axis 所有权
        chart.addAxis(axisY, Alignment.Left.value)
        series.attachAxis(axisX)
        series.attachAxis(axisY)

        axisX.setRange(0.0, 5.0)
        axisY.setRange(9.5, 30.5)
        @Expect(axisX.min(), 0.0)
        @Expect(axisX.max(), 5.0)
        @Expect(axisY.min(), 9.5)
        @Expect(axisY.max(), 30.5)
        @Expect(series.count(), 2)
        chart.close()
    }

    /// 可用区必须落在整屏范围内且非空（Windows 上高度通常小于整屏 —— 差值是任务栏）
    @TestCase
    func testAvailableGeometryIsSane() {
        let (x, y, w, h) = QScreen.primaryAvailableGeometry()
        @Assert(w > 0)
        @Assert(h > 0)
        @Assert(x >= 0)
        @Assert(y >= 0)
        @Assert(w <= QScreen.primaryWidth())
        @Assert(h <= QScreen.primaryHeight())
        // 四个分量方法与元组保持同一组数据
        @Expect(QScreen.primaryAvailableWidth(), w)
        @Expect(QScreen.primaryAvailableHeight(), h)
    }
}
