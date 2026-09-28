package cjqt6.test

import cjqt6.core.*
import std.unittest.*

// =====================================================================
// JsonScope 测试（G8）
//
// 背景：native 侧 JSON 的 `object()/array()/value()/at()/toObject()/toArray()`
// **每一层都 new 一个堆对象**，仓颉侧 `close()` 一律 delete，漏关就泄漏。
// JsonScope 把"登记 + 批量逆序释放"收进一个作用域。
//
// ★ 量化说明：JSON 类型是**值类型**，按 G14 铁律不进对象存活表（对非 QObject 做
//   trackObject 是 UB），所以本文件断言的是"**登记过的对象一个不剩**"这条纪律；
//   若要证明 native 堆对象零残留，需要专门的 native 计数器（规划中）。
// =====================================================================

/// 一份两层嵌套 JSON（data 是对象、tags 是数组）
private let JSON_BODY: String = "{\"code\":0,\"data\":{\"name\":\"芜湖\",\"temperature\":23.5},\"tags\":[\"a\",\"b\",\"c\"]}"

@Test
class JsonScopeTests {
    /// 作用域关闭后，所有登记对象必须都已关闭，且再被使用会抛
    @TestCase
    func testScopeClosesAllChildren() {
        let doc = QJsonDocument(JSON_BODY)
        let root = doc.object()
        let tags = root.value("tags")
        @Expect(doc.isValid(), true)
        @Expect(root.isValid(), true)
        @Expect(tags.isValid(), true)

        let scope = JsonScope()
        scope.own(doc)
        scope.own(root)
        scope.own(tags)
        @Expect(scope.size(), 3)
        @Expect(scope.isValid(), true)
        @Expect(scope.isClosed(), false)
        @Expect(scope.getPtr(), 0) // 纯仓颉作用域，不持有 native 对象

        scope.close()
        @Expect(scope.isClosed(), true)
        @Expect(scope.isValid(), false)
        @Expect(scope.size(), 0)
        @Expect(scope.failureCount(), 0) // 正常路径不应有释放失败
        @Expect(doc.isClosed(), true)
        @Expect(root.isClosed(), true)
        @Expect(tags.isClosed(), true)

        // 关闭后使用会抛 —— 证明确实释放了（而不是标记了个假状态）
        var thrown = false
        try {
            root.size()
        } catch (e: ResourceDisposedException) {
            thrown = true
        }
        @Expect(thrown, true)

        // 幂等
        scope.close()
        @ExpectThrows[ResourceDisposedException](scope.checkValid())
    }

    /// try-with-resources 写法（RAII）：作用域即代码块，出块自动释放
    ///
    /// 依赖本轮修复：`QtResource <: Resource`（`try` 只认 std.core.Resource）
    @TestCase
    func testScopeWithTryWithResources() {
        var registered: Int32 = 0
        try (scope = JsonScope()) {
            let doc = scope.own(QJsonDocument(JSON_BODY))
            let root = scope.own(doc.object())
            registered = scope.size()
            @Expect(root.isValid(), true)
        }
        @Expect(registered, 2)
    }

    /// 已关闭的对象不会被重复登记；作用域已关闭时 own() 立即释放（防"登记进死作用域"泄漏）
    @TestCase
    func testOwnSkipsClosedAndReleasesAfterScopeClosed() {
        let scope = JsonScope()
        let doc = QJsonDocument(JSON_BODY)
        doc.close() // 先关掉
        scope.own(doc)
        @Expect(scope.size(), 0) // 已关闭的对象不入册

        let doc2 = QJsonDocument(JSON_BODY)
        scope.close()
        scope.own(doc2) // 作用域已关闭 → 立即释放
        @Expect(doc2.isClosed(), true)
    }

    /// 典型遍历写法：链式 own，中间对象一个不漏
    @TestCase
    func testNestedTraversalPattern() {
        let scope = JsonScope()
        let doc = scope.own(QJsonDocument(JSON_BODY))
        let root = scope.own(doc.object())
        let tagsVal = scope.own(root.value("tags"))
        let tags = scope.own(QJsonArray(tagsVal.toArray()))
        let first = scope.own(tags.at(0))

        @Expect(scope.size(), 5)
        @Expect(tags.size(), 3)
        @Expect(first.toString(), "a")

        scope.close()
        @Expect(doc.isClosed(), true)
        @Expect(root.isClosed(), true)
        @Expect(tagsVal.isClosed(), true)
        @Expect(tags.isClosed(), true)
        @Expect(first.isClosed(), true)
    }

    /// 10000 轮"解析 + 派生"循环：每轮登记项全部释放，登记表不累积
    ///
    /// 这条用例是 M5"连续运行 2 小时内存平稳"在库侧的代理指标：
    /// 只要每轮都走作用域，派生对象就不会跨轮次滞留。
    @TestCase
    func testTenThousandRoundsLeaveNoResidue() {
        var rounds: Int32 = 0
        while (rounds < 10000) {
            let scope = JsonScope()
            let doc = scope.own(QJsonDocument(JSON_BODY))
            let root = scope.own(doc.object())
            let tagsVal = scope.own(root.value("tags"))
            let tags = scope.own(QJsonArray(tagsVal.toArray()))
            let first = scope.own(tags.at(0))

            @Expect(scope.size(), 5)
            @Expect(tags.size(), 3)
            @Expect(first.toString(), "a")

            scope.close()
            @Expect(scope.size(), 0)
            @Expect(tags.isClosed(), true)
            rounds++
        }
        @Expect(rounds, 10000)
    }
}
