package cjqt6.test

import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.richwidgets.*
import cjqt6.widgets.*
import std.unittest.*

// ============================================================
// InlineToast - 窗口内轻提示（锚点窗口的**子控件**卡片）
// ------------------------------------------------------------
// 这类提示存在的理由：`Toast`（独立无边框半透明顶层窗口）在部分环境会被窗口管理器
// "创建了但不合成上屏"，表现为"点了按钮没有任何提示"。子控件卡片走普通控件绘制路径，
// 只要锚点窗口能显示就一定看得见 —— 因此本测试重点守两件事：
//   1. 卡片确实是**锚点窗口的子控件**（`findChild` 按 objectName 找得到）；
//   2. 卡片**永远不越出锚点窗口**（九宫格任一位置 + 长文案被夹宽的情形都算）。
// CFunc 回调不能捕获局部变量 → 状态一律放模块级变量。
// ============================================================

var gInlineEnv: ?GUITestEnvironment = None
var gInlineAnchor: ?QWidget = None
var gInlineCheck: ?QTimer = None
var gInlineWatchdog: ?QTimer = None
/// "停留时长"用例的被测实例（回调不能捕获局部变量，走全局）
var gInlineUnderTest: ?InlineToast = None
/// "停留时长"用例在事件循环中途读到的状态
var gInlineStillShown: Bool = false

/// 卡片根控件的 objectName（与 InlineToast 内部保持一致）
let INLINE_CARD_NAME: String = "cjqt6InlineToastCard"

/// 计时到点退出事件循环
let onInlineCheck: VoidCallback = {
    => QApp.quit()
}

/// 中途采样"是否仍在显示"后退出事件循环
let onInlineStillShownCheck: VoidCallback = {
    =>
        // 注意：必须读 `gInlineUnderTest`（本用例直接构造的实例），
        // 不能读 `latestInstance()` —— 那是**静态入口**创建的实例，本用例没走静态入口
        match (gInlineUnderTest) {
            case Some(t) => gInlineStillShown = t.isShown()
            case None => ()
        }
        QApp.quit()
}

/// 看门狗：只保证"绝不挂死"
func armInlineWatchdog(ms: Int32): Unit {
    let w = QTimer()
    w.setInterval(ms)
    w.setOnTimeout({=> QApp.quit()})
    w.start()
    gInlineWatchdog = Some(w)
}

@Test
class InlineToastTests {
    @BeforeAll
    static func setup(): Unit {
        let env = GUITestEnvironment.getInstance()
        env.setupEnvironment()
        gInlineEnv = Some(env)
    }

    @AfterEach
    static func cleanup(): Unit {
        InlineToast.clear()
        InlineToast.setDefaultAnchor(None)
        gInlineUnderTest = None
        match (gInlineAnchor) {
            case Some(w) =>
                w.close()
                gInlineAnchor = None
            case None => ()
        }
        match (gInlineCheck) {
            case Some(t) =>
                t.close()
                gInlineCheck = None
            case None => ()
        }
        match (gInlineWatchdog) {
            case Some(w) =>
                w.close()
                gInlineWatchdog = None
            case None => ()
        }
    }

    @AfterAll
    static func teardown(): Unit {
        match (gInlineEnv) {
            case Some(e) => e.teardownEnvironment()
            case None => ()
        }
        gInlineEnv = None
    }

    /// 造一个 600x400 的锚点窗口。不 show 也能定位：子控件坐标只依赖父窗口尺寸
    func makeAnchor(): QWidget {
        let w = QWidget()
        w.resize(600, 400)
        gInlineAnchor = Some(w)
        w
    }

    /// 卡片是锚点窗口的**子控件**（findChild 按 objectName 找得到），文案含图标字形
    @TestCase
    func testCardIsChildOfAnchor() {
        let anchor = makeAnchor()
        let t = InlineToast(anchor, "窗口内提示", 5000)
        let found = anchor.findChild(INLINE_CARD_NAME)
        @Assert(found.getPtr() != 0)
        @Assert(t.message().contains("窗口内提示"))
        t.close()
    }

    /// 九宫格九种位置：贴边留 margin、居中对齐、任何一种都不越出锚点窗口
    @TestCase
    func testNinePositionsStayInsideAnchor() {
        let anchor = makeAnchor()
        let t = InlineToast(anchor, "位置", 5000)
        let m: Int32 = 16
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
            @Assert(t.x() >= 0)
            @Assert(t.y() >= 0)
            @Assert(t.x() + t.width() <= anchor.width())
            @Assert(t.y() + t.height() <= anchor.height())
        }

        // 逐个位置核对算法（贴角 / 居中）
        t.setPosition(ToastPosition.TopLeft)
        @Expect(t.x(), m)
        @Expect(t.y(), m)

        t.setPosition(ToastPosition.TopRight)
        @Expect(t.x(), anchor.width() - t.width() - m)

        t.setPosition(ToastPosition.BottomRight)
        @Expect(t.x(), anchor.width() - t.width() - m)
        @Expect(t.y(), anchor.height() - t.height() - m)

        t.setPosition(ToastPosition.Center)
        @Expect(t.x(), (anchor.width() - t.width()) / 2)
        @Expect(t.y(), (anchor.height() - t.height()) / 2)
        t.close()
    }

    /// 回归守卫：长文案把卡片宽度夹到上限后，**右边界仍然落回窗口内**
    ///
    /// 这正是"卡片被窗口右侧裁掉"那个坑：若用 `adjustSize()` 当场算尺寸（QSS 的 padding
    /// 还没生效），算出的宽度偏小 → 按右边界定位后卡片又被撑大 → 右侧溢出窗口。
    @TestCase
    func testLongMessageStaysInsideAnchor() {
        let anchor = makeAnchor()
        let long = "这是一条很长的轻提示文案，用来验证卡片宽度被夹住之后仍然完整落在窗口内，不会溢出右边界被裁掉"
        let t = InlineToast(anchor, long, 5000, position: ToastPosition.TopRight)
        let m: Int32 = 16
        @Assert(t.width() <= anchor.width() - m * 2)
        @Expect(t.x() + t.width(), anchor.width() - m)
        @Assert(t.x() >= 0)
        t.close()
    }

    /// 窄窗口：卡片宽度跟着收窄，仍然不越界
    @TestCase
    func testNarrowAnchorShrinksCard() {
        let anchor = QWidget()
        anchor.resize(200, 300)
        gInlineAnchor = Some(anchor)
        let t = InlineToast(anchor, "窄窗口提示", 5000)
        @Assert(t.width() <= 200)
        @Assert(t.x() >= 0)
        @Assert(t.x() + t.width() <= 200)
        @Assert(t.y() + t.height() <= 300)
        t.close()
    }

    /// 运行时改位置会立刻重排（不依赖显示）
    @TestCase
    func testRuntimeSetPositionMovesCard() {
        let anchor = makeAnchor()
        let t = InlineToast(anchor, "运行时改位置", 5000, position: ToastPosition.TopLeft)
        let x1 = t.x()
        let y1 = t.y()
        t.setPosition(ToastPosition.BottomRight)
        @Assert(t.x() > x1)
        @Assert(t.y() > y1)
        @Expect(t.currentPosition(), ToastPosition.BottomRight)
        t.close()
    }

    /// 锚点窗口缩放后 `reposition()` 会把卡片重新贴到窗口内角
    @TestCase
    func testRepositionAfterAnchorResize() {
        let anchor = makeAnchor()
        let t = InlineToast(anchor, "窗口缩放后", 5000, position: ToastPosition.TopRight)
        let m: Int32 = 16
        @Expect(t.x(), anchor.width() - t.width() - m)
        anchor.resize(800, 300)
        t.reposition()
        @Expect(t.x(), 800 - t.width() - m)
        t.close()
    }

    /// 静态入口：设了默认锚点 → `success()` 直接可用，`latestInstance()` 能拿到；`clear()` 清空
    @TestCase
    func testStaticEntryWithDefaultAnchor() {
        let anchor = makeAnchor()
        InlineToast.setDefaultAnchor(Some(anchor))
        if (!isGuiThread()) {
            // 非 GUI 线程：`show()` 按约定抛 GuiThreadViolationException（与 Toast 一致）
            @ExpectThrows[GuiThreadViolationException](InlineToast.success("静态入口", durationMs: 5000))
            return
        }
        InlineToast.success("静态入口", durationMs: 5000)
        @Expect(InlineToast.latestInstance().isSome(), true)
        match (InlineToast.latestInstance()) {
            case Some(t) =>
                @Expect(t.kindOf(), ToastType.Success)
                @Expect(t.currentPosition(), ToastPosition.TopRight)
            case None => ()
        }
        InlineToast.clear()
        @Expect(InlineToast.latestInstance().isNone(), true)
    }

    /// 没设锚点时静态入口**不静默创建**（只打一行提示），实例表保持为空
    @TestCase
    func testStaticEntryWithoutAnchorCreatesNothing() {
        InlineToast.setDefaultAnchor(None)
        InlineToast.clear()
        InlineToast.info("无锚点")
        @Expect(InlineToast.latestInstance().isNone(), true)
    }

    /// 显式锚点入口 `showOn(anchor, ...)` 无需设置默认锚点
    @TestCase
    func testShowOnWithExplicitAnchor() {
        let anchor = makeAnchor()
        InlineToast.setDefaultAnchor(None)
        if (!isGuiThread()) {
            @ExpectThrows[GuiThreadViolationException](
                InlineToast.showOn(anchor, "显式锚点", durationMs: 5000, kind: ToastType.Warning))
            return
        }
        InlineToast.showOn(anchor, "显式锚点", durationMs: 5000, kind: ToastType.Warning)
        match (InlineToast.latestInstance()) {
            case Some(t) =>
                @Expect(t.kindOf(), ToastType.Warning)
                @Assert(t.getAnchor().getPtr() == anchor.getPtr())
            case None => ()
        }
        InlineToast.clear()
    }

    /// 停留时长必须**真的生效**：显示 400ms 后仍应处于显示中
    ///
    /// 回归守卫：`QTimer` 默认间隔是 0，`start()` 后立刻超时 —— 漏了 `setInterval(durationMs)`
    /// 会表现为"卡片创建了、坐标尺寸都对，但瞬间被隐藏"（demo 的 `TOASTDEMO_AUTO` 实测踩到）。
    @TestCase
    func testDurationKeepsCardVisible() {
        let anchor = makeAnchor()
        if (!isGuiThread()) {
            println("[inline_toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（停留时长）")
            return
        }
        let t = InlineToast(anchor, "停留时长", 3000, position: ToastPosition.TopRight)
        gInlineUnderTest = Some(t)
        t.show()
        @Assert(t.isShown())
        gInlineStillShown = false
        let check = QTimer()
        check.setInterval(400)
        check.setOnTimeout(onInlineStillShownCheck)
        check.start()
        gInlineCheck = Some(check)
        armInlineWatchdog(3000)
        match (gInlineEnv) {
            case Some(e) => e.exec()
            case None => ()
        }
        @Expect(gInlineStillShown, true)
        @Assert(!t.isClosed())
        t.close()
    }

    /// 倒计时到点自动隐藏（整条走显示路径；非 GUI 线程时按既有约定跳过显示部分）
    @TestCase
    func testTimeoutHidesCard() {
        let anchor = makeAnchor()
        let t = InlineToast(anchor, "自动消失", 120, position: ToastPosition.TopRight)
        if (!isGuiThread()) {
            println("[inline_toast测试] 本用例线程非 QApplication 所属线程，跳过显示路径（自动消失）")
            t.close()
            return
        }
        t.show()
        @Assert(t.isShown())
        // 等到点：计时器 + 看门狗控循环
        let check = QTimer()
        check.setInterval(500)
        check.setOnTimeout(onInlineCheck)
        check.start()
        gInlineCheck = Some(check)
        armInlineWatchdog(3000)
        match (gInlineEnv) {
            case Some(e) => e.exec()
            case None => ()
        }
        @Assert(!t.isShown())
        @Assert(t.isClosed())
        t.close()
    }
}
