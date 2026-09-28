package cjqt6.test

import cjqt6.core.*
import std.unittest.*

// =====================================================================
// JSON 扁平取值 + 堆对象定量探针（缺口 G8）
// ---------------------------------------------------------------------
// 背景：`QJsonDocument.object()/array()`、`QJsonValue.toObject()/toArray()`、
// `QJsonObject.value()`、`QJsonArray.at()` **每一层都 new 一个堆对象**返回，
// 仓颉侧必须逐个 close()，漏一个就泄漏（每秒轮询、连续运行数小时的应用必挂）。
//
// 本轮补两件事：
//   ① 扁平 getter（`getString/getInt/getDouble/getBool`、`getStringAt/...`）：
//      直接在 C++ 侧取值、**不产生 QJson 堆对象**，读一层字段不必再 close；
//   ② `jsonHeapLiveCount()` / `aliveObjectCount()` 两个探针，把"close 纪律"
//      从人工检查变成可断言的数字（本文件用它做零泄漏断言）。
// =====================================================================

private let FLAT_BODY: String = "{\"code\":0,\"data\":{\"name\":\"芜湖\",\"temperature\":23.5," +
    "\"online\":true},\"tags\":[\"a\",\"b\",\"c\"],\"nums\":[1,2,3]}"

// 供循环读取累加，避免"结果未使用"（同时保证读取真的被执行）
private var gFlatAcc: Int64 = 0

@Test
class JsonFlatGetterTests {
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

    /// ① 对象扁平取值：命中 / 类型不符 / 键不存在三种情况
    @TestCase
    func testObjectFlatGetters() {
        let scope = JsonScope()
        let doc = scope.own(QJsonDocument(FLAT_BODY))
        let root = scope.own(doc.object())
        @Expect(root.size(), 4)
        @Expect(root.contains("code"), true)

        // 命中（省略命名参数 → 用默认值）
        @Expect(root.getInt("code"), 0)
        @Expect(root.getDouble("code"), 0.0)
        // 命名参数可覆盖默认值
        @Expect(root.getInt("code", defaultVal: -99), 0)
        @Expect(root.getDouble("code", defaultVal: -99.0), 0.0)
        // 类型不符 → 默认值（code 是数字，不是字符串/布尔）
        @Expect(root.getString("code"), "")
        @Expect(root.getBool("code"), false)
        @Expect(root.getBool("code", defaultVal: true), true)
        @Expect(root.getInt("tags", defaultVal: -7), -7)
        // 键不存在 → 默认值
        @Expect(root.getString("nope"), "")
        @Expect(root.getInt("nope", defaultVal: -1), -1)
        @Expect(root.getDouble("nope", defaultVal: -2.5), -2.5)
        @Expect(root.getBool("nope", defaultVal: true), true)

        scope.close()
    }

    /// ② 数组扁平取值：命中 / 类型不符 / 越界
    @TestCase
    func testArrayFlatGetters() {
        let arr = QJsonArray()
        let s = QJsonValue.createString("x")
        arr.append(s)
        s.close()
        let i = QJsonValue.createInt(42)
        arr.append(i)
        i.close()
        let d = QJsonValue.createDouble(1.5)
        arr.append(d)
        d.close()

        @Expect(arr.getStringAt(0), "x")
        @Expect(arr.getStringAt(1), "") // 数字不是字符串
        @Expect(arr.getIntAt(1), 42)
        @Expect(arr.getIntAt(0, defaultVal: -1), -1) // 字符串 → 默认值
        @Expect(arr.getDoubleAt(2), 1.5)
        @Expect(arr.getDoubleAt(99, defaultVal: -3.5), -3.5) // 越界 → 默认值
        @Expect(arr.getStringAt(99), "") // 越界 → 空串
        arr.close()
    }

    /// ③ 扁平取值与 value()+toX() 路径语义一致（可放心替换），并覆盖 UTF-8 中文
    @TestCase
    func testFlatGettersAgreeWithValuePath() {
        let scope = JsonScope()
        let doc = scope.own(QJsonDocument(FLAT_BODY))
        let root = scope.own(doc.object())
        let dataVal = scope.own(root.value("data"))
        let data = scope.own(QJsonObject(dataVal.toObject()))

        @Expect(data.getString("name"), "芜湖")
        @Expect(data.getDouble("temperature"), 23.5)
        @Expect(data.getBool("online"), true)

        let nameVal = scope.own(data.value("name"))
        @Expect(data.getString("name"), nameVal.toString()) // 两条路径结果一致

        scope.close()
    }

    /// ④ 一万轮扁平读取：**堆对象计数纹丝不动**（G8 的定量证明）
    @TestCase
    func testTenThousandFlatReadsCreateNoHeapObjects() {
        let before = jsonHeapLiveCount()
        let scope = JsonScope()
        let doc = scope.own(QJsonDocument(FLAT_BODY))
        let root = scope.own(doc.object())
        let baseline = jsonHeapLiveCount() // = before + 2（doc 与 root）

        var round = 0
        while (round < 10000) {
            gFlatAcc += root.getInt("code")
            gFlatAcc += root.getInt("tags", defaultVal: -1)
            gFlatAcc += root.getString("nope").size
            round = round + 1
        }
        @Expect(jsonHeapLiveCount(), baseline) // 一万轮读取零新增堆对象

        scope.close()
        @Expect(jsonHeapLiveCount(), before) // 关掉 doc + root 后回到最初基线
    }

    /// ⑤ JsonScope 包裹的完整遍历：2000 轮后堆对象零残留
    /// （对照：若漏 close 任意一层，计数会随轮次线性增长，本断言立刻失败）
    @TestCase
    func testJsonScopeKeepsHeapFlatOverManyRounds() {
        let baseline = jsonHeapLiveCount()

        var round = 0
        while (round < 2000) {
            let scope = JsonScope()
            let doc = scope.own(QJsonDocument(FLAT_BODY))
            let root = scope.own(doc.object())
            let tagsVal = scope.own(root.value("tags"))
            let tags = scope.own(QJsonArray(tagsVal.toArray()))
            gFlatAcc += Int64(tags.size()) + root.getInt("code")
            scope.close()
            round = round + 1
        }
        @Expect(jsonHeapLiveCount(), baseline) // 2000 轮 × 4 个堆对象，全部释放
    }

    /// ⑥ 对象存活表探针：150 轮 create/delete 后条目数回到原值（G14 常驻哨兵）
    @TestCase
    func testAliveRegistryDoesNotGrow() {
        let before = aliveObjectCount()
        var round = 0
        while (round < 150) {
            let w = QEventWidget()
            @Expect(w.isValid(), true)
            w.delete()
            round = round + 1
        }
        @Expect(aliveObjectCount(), before) // 存活表未增长
    }
}
