package cjqt6.test

import cjqt6.core.*
import cjqt6.gui.*
import cjqt6.widgets.*
import std.unittest.*

// ============================================================
// 反向失效通知专项测试
// 验证：父 Qt 对象被销毁时，被级联销毁的子对象指针能被 isValid()/checkValid() 识别为失效
// ============================================================

@Test
class ReverseInvalidationTests {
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

    @TestCase
    func testChildWidgetInvalidAfterParentClose() {
        let parent = QWidget()
        let child = QWidget()
        unsafe {
            setWidgetParent(child.getPtr(), parent.getPtr())
        }
        @Assert(parent.isValid())
        @Assert(child.isValid())

        parent.close()
        // 父对象销毁时 Qt 会级联销毁子对象
        @Expect(child.isValid(), false)
        // 子对象指针未置零，但底层对象已失效
        @Assert(child.getPtr() != 0)
    }

    @TestCase
    func testChildWidgetCheckValidThrowsAfterParentClose() {
        let parent = QWidget()
        let child = QPushButton()
        unsafe {
            setWidgetParent(child.getPtr(), parent.getPtr())
        }
        parent.close()

        var thrown = false
        try {
            child.setText("hello")
        } catch (e: ResourceDisposedException) {
            thrown = true
        }
        @Expect(thrown, true)
    }

    @TestCase
    func testChildWidgetCheckValidThrowsAliveMessage() {
        let parent = QWidget()
        let child = QWidget()
        unsafe {
            setWidgetParent(child.getPtr(), parent.getPtr())
        }
        parent.close()

        var message = ""
        try {
            child.checkValid()
        } catch (e: ResourceDisposedException) {
            message = e.message
        }
        @Expect(message.contains("底层 Qt 对象已失效"), true)
    }

    @TestCase
    func testChildAfterParentCloseThenChildCloseSafe() {
        let parent = QWidget()
        let child = QPushButton()
        unsafe {
            setWidgetParent(child.getPtr(), parent.getPtr())
        }
        parent.close()
        // 底层对象已被级联销毁，再次 close 不应崩溃
        child.close()
        @Expect(child.isClosed(), true)
    }

    @TestCase
    func testUntrackedWidgetStillValid() {
        let w = QWidget()
        @Assert(w.isValid())
        w.close()
        @Expect(w.isValid(), false)
    }

    /// 地址复用不得导致"新对象被判死"（存活表 ABA）
    ///
    /// 场景：注册过的对象被级联销毁 —— `destroyed` 回调只把条目标记为"死"、并不删除条目；
    /// 若其包装此后从未 `close()`（正常：级联销毁时没人再碰这个句柄），该死条目会长期保留。
    /// 一旦原地址被新对象复用，而新对象的包装走的是"不注册"的构造路径
    /// （静态工厂 `QSplitter.createHorizontal` / 借用构造 `fromPtr` 等），
    /// 它就会继承该地址上的"死"判定，被 `isValid()`/`checkValid()` 误判为已失效。
    ///
    /// **修复前实测**（本用例首发即命中）：`地址复用观察=1 次，误判=1 次` ——
    /// `createHorizontal` 的包装在拿到复用地址后 `isValid()` 立刻返回 false。
    /// 修复后同一断言必须恒成立；若哪天在别的平台上地址恰好不复用，本用例仍是无害的不变量守卫
    /// （诊断计数会打印在失败输出里）。
    @TestCase
    func testAddressReuseMustNotMisjudgeFreshWrapper() {
        let host = QWidget()
        let victim = QSplitter(0) // 走会注册存活表的构造函数
        let deadAddr = victim.getPtr()
        unsafe {
            setWidgetParent(deadAddr, host.getPtr())
        }
        host.close() // 级联销毁 victim；该包装不再 close → 存活表里的"死条目"被保留
        @Expect(isObjectAlive(deadAddr), false)

        var reused = 0
        var misjudged = 0
        var i = 0
        while (i < 200) {
            let s = QSplitter.createHorizontal(0) // 静态工厂路径
            if (s.getPtr() == deadAddr) {
                reused++
                if (!s.isValid()) {
                    misjudged++
                }
            }
            s.close()
            i++
        }
        println("[G14] 地址复用观察=${reused} 次，误判=${misjudged} 次")
        @Expect(misjudged, 0)
    }
}
