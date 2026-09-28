package cjqt6.test

import cjqt6.core.*
import std.unittest.*

// =====================================================================
// QEventWidget 滚轮回调（缺口 G11）
// ---------------------------------------------------------------------
// 背景：QEventWidget 此前只支持 mouse / key / paint 回调，**没有滚轮回调** ——
// 自绘图表的"Ctrl+滚轮缩放"、自定义控件的滚轮步进只能靠父级滚动区代劳，
// 也没法在滚轮到达时阻断向上冒泡。
//
// 本用例用合成滚轮事件（`sendWheel`）验证：
//   ① CFunc 路径真的被调用且参数（delta/x/y）正确；
//   ② 捕获版闭包能看到局部变量（CFunc 无法做到）；
//   ③ clearWheelCallback 之后不再投递；
//   ④ 控件销毁后不会收到回调（native 侧回调表已随对象清理）；
//   ⑤ 未装回调时保持 Qt 默认行为（不崩、无副作用）。
//
// 说明：各用例共用模块级计数器，仓颉单测框架默认串行执行（与 events_test.cj
// 中的 gTwCurrentItem 等共享变量同前提），故在用例内自行清零。
// =====================================================================

private var gWheelCalls: Int32 = 0
private var gWheelDelta: Int32 = 0
private var gWheelX: Int32 = 0
private var gWheelY: Int32 = 0
private var gWheelCaptureSum: Int32 = 0
private var gWheelCaptureCalls: Int32 = 0
private let gWheelCb: CFunc<(Int32, Int32, Int32) -> Unit> = {
    d: Int32, x: Int32, y: Int32 =>
        gWheelDelta = d
        gWheelX = x
        gWheelY = y
        gWheelCalls += 1
}

@Test
class EventWidgetWheelTests {
    private static var guiEnv: ?GUITestEnvironment = None

    @BeforeAll
    static func setupGUI(): Unit {
        let env = GUITestEnvironment.getInstance()
        env.setupEnvironment()
        guiEnv = Some(env)
    }

    @AfterAll
    static func teardownGUI(): Unit {
        if (let Some(env) <- guiEnv) {
            env.teardownEnvironment()
        }
    }

    @BeforeEach
    func resetCounters(): Unit {
        gWheelCalls = 0
        gWheelDelta = 0
        gWheelX = 0
        gWheelY = 0
        gWheelCaptureSum = 0
        gWheelCaptureCalls = 0
    }

    /// ① CFunc 滚轮回调收到 delta 与事件坐标
    @TestCase
    func testWheelCallbackReceivesDeltaAndPosition() {
        let w = QEventWidget()
        w.resize(200, 100)
        w.setOnWheel(gWheelCb)
        w.sendWheel(120, 30, 40)
        @Expect(gWheelCalls, 1)
        @Expect(gWheelDelta, 120)
        @Expect(gWheelX, 30)
        @Expect(gWheelY, 40)
        w.delete()
    }

    /// ② 捕获版闭包可以直接看到局部变量（CFunc 不能捕获，故这条只有 Capture 路径能过）
    @TestCase
    func testWheelCaptureClosureSeesLocals() {
        let w = QEventWidget()
        w.resize(200, 100)
        let zoomStep: Int32 = 5 // ← 局部变量
        w.setOnWheelCapture(
            {
                d: Int32, x: Int32, y: Int32 =>
                    gWheelCaptureSum += zoomStep + d
                    gWheelCaptureCalls += 1
            }
        )
        w.sendWheel(3, 1, 2)
        @Expect(gWheelCaptureCalls, 1)
        @Expect(gWheelCaptureSum, 8) // 5 + 3
        w.delete()
    }

    /// 直连与捕获版可同时设置，两者都会被调用
    @TestCase
    func testBothCallbacksFire() {
        let w = QEventWidget()
        w.resize(200, 100)
        w.setOnWheel(gWheelCb)
        w.setOnWheelCapture({
            d: Int32, x: Int32, y: Int32 => gWheelCaptureCalls += 1
        })
        w.sendWheel(-120, 5, 6)
        @Expect(gWheelCalls, 1)
        @Expect(gWheelCaptureCalls, 1)
        @Expect(gWheelDelta, -120) // 下滚为负
        w.delete()
    }

    /// ③ 清除后不再投递
    @TestCase
    func testClearWheelCallbackStopsDelivery() {
        let w = QEventWidget()
        w.resize(200, 100)
        w.setOnWheel(gWheelCb)
        w.setOnWheelCapture({
            d: Int32, x: Int32, y: Int32 => gWheelCaptureCalls += 1
        })
        w.sendWheel(120, 0, 0)
        @Expect(gWheelCalls, 1)
        @Expect(gWheelCaptureCalls, 1)

        w.clearWheelCallback()
        w.sendWheel(120, 0, 0)
        @Expect(gWheelCalls, 1) // 不再增加
        @Expect(gWheelCaptureCalls, 1)
        w.delete()
    }

    /// ④ 控件销毁后再投递不会触发回调（native 回调表随对象清理）
    @TestCase
    func testNoDeliveryAfterDelete() {
        let w = QEventWidget()
        w.resize(200, 100)
        w.setOnWheel(gWheelCb)
        w.setOnWheelCapture({
            d: Int32, x: Int32, y: Int32 => gWheelCaptureCalls += 1
        })
        w.sendWheel(120, 1, 1)
        let callsBefore = gWheelCalls
        let captureBefore = gWheelCaptureCalls

        w.delete()
        w.sendWheel(120, 1, 1) // 已销毁：应为空操作
        @Expect(gWheelCalls, callsBefore)
        @Expect(gWheelCaptureCalls, captureBefore)
    }

    /// ⑤ 未装回调时投递滚轮：保持 Qt 默认行为，无回调、无副作用
    @TestCase
    func testWheelWithoutCallback() {
        let w = QEventWidget()
        w.resize(200, 100)
        w.sendWheel(120, 10, 10)
        @Expect(gWheelCalls, 0)
        @Expect(gWheelCaptureCalls, 0)
        w.delete()
    }

    /// clearAllCallbacks 也应清掉滚轮捕获闭包（防闭包滞留注册表）
    @TestCase
    func testClearAllCallbacksClearsWheel() {
        let w = QEventWidget()
        w.resize(200, 100)
        w.setOnWheel(gWheelCb)
        w.setOnWheelCapture({
            d: Int32, x: Int32, y: Int32 => gWheelCaptureCalls += 1
        })
        w.clearAllCallbacks()
        w.sendWheel(120, 0, 0)
        @Expect(gWheelCalls, 0)
        @Expect(gWheelCaptureCalls, 0)
        w.delete()
    }
}
