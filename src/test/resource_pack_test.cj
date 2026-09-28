package cjqt6.test

import cjqt6.resource.*
import std.unittest.*
import std.fs.*

// =====================================================================
// ResourcePack - 运行时 .rcc 资源包注册（缺口 G12）
// ---------------------------------------------------------------------
// 背景：仓库此前没有任何 .qrc / .rcc 链路，`qrc:/...` 在运行时无处可寻，
// QML / 图标 / 样式表只能靠文件系统绝对路径加载。本用例验证"注册 → 资源可见
// → 注销 → 资源不可见"这条闭环。
//
// ★ 已实测的事实（决定了本用例的形态）：QResource 在运行时**只认二进制 .rcc**，
//   把 XML `.qrc` 直接喂给 registerResource 会返回 0 且资源不可见（Qt 6.9.1 实测），
//   因此测试内嵌一枚 162 字节 .rcc 的十六进制，运行时落到工作目录再注册。
//   生成方式（仓库里不留二进制，仅在此记录）：
//     probe.txt  内容 = "cjqt6-g12-probe-ok"（无换行）
//     probe.qrc  = <RCC><qresource prefix="/cjqt6probe"><file>probe.txt</file></qresource></RCC>
//     rcc --binary -o probe.rcc probe.qrc
//
// 说明：Qt 资源系统是进程级全局状态，本文件各用例均在单用例内完成
// 「注册 → 断言 → 注销」，不依赖执行顺序。
// =====================================================================

private let RCC_PATH: String = "./cjqt6_g12_probe.rcc"
private let PROBE_RES: String = ":/cjqt6probe/probe.txt"
private let MISSING_RES: String = ":/cjqt6probe/not_exist.txt"

// 上面 rcc 命令产物（162 字节）的十六进制
private let RCC_HEX: String = "717265730000000300000060000000180000002e0000000000000012636a7174362d6731322d7072" +
    "6f62652d6f6b000a07dad6850063006a00710074003600700072006f0062006500090588b4d40070" +
    "0072006f00620065002e007400780074000000000002000000010000000100000000000000000000" +
    "00000002000000010000000200000000000000000000001a00000000000100000000000001a0de5d" + "c7d7"

private func nibbleOf(b: Byte): Int64 {
    if (b >= b'0' && b <= b'9') {
        return Int64(b - b'0')
    }
    if (b >= b'a' && b <= b'f') {
        return Int64(b - b'a') + 10
    }
    if (b >= b'A' && b <= b'F') {
        return Int64(b - b'A') + 10
    }
    return 0
}

private func hexToBytes(hex: String): Array<Byte> {
    let src = hex.toArray()
    let out = Array<Byte>(src.size / 2, repeat: 0)
    var i = 0
    while (i < out.size) {
        out[i] = UInt8((nibbleOf(src[i * 2]) << 4) | nibbleOf(src[i * 2 + 1]))
        i = i + 1
    }
    return out
}

/// 把内嵌的 .rcc 写到工作目录，供 register 使用
private func writeProbeRcc(): Unit {
    removeIfExists(Path(RCC_PATH), recursive: true)
    let file = File(RCC_PATH, OpenMode.Write)
    file.write(hexToBytes(RCC_HEX))
    file.close()
}

@Test
class ResourcePackTests {
    @BeforeAll
    static func setup(): Unit {
        writeProbeRcc()
    }

    @AfterAll
    static func teardown(): Unit {
        removeIfExists(Path(RCC_PATH), recursive: true)
    }

    /// 注册后资源可见、注销后不可见（G12 主链路）
    @TestCase
    func testRegisterThenUnregister() {
        @Expect(resourceExists(PROBE_RES), false) // 未注册时不存在
        @Expect(resourceExists(MISSING_RES), false)

        let pack = ResourcePack(RCC_PATH)
        @Expect(pack.register(), true)
        @Expect(pack.isRegistered(), true)
        @Expect(resourceExists(PROBE_RES), true) // 资源包生效
        @Expect(resourceExists(MISSING_RES), false) // 包里没有的条目仍为 false

        @Expect(pack.unregister(), true)
        @Expect(pack.isRegistered(), false)
        @Expect(resourceExists(PROBE_RES), false) // 注销后不可见
    }

    /// register 幂等：重复注册不会造成 Qt 侧引用计数漂移
    @TestCase
    func testRegisterIsIdempotent() {
        let pack = ResourcePack(RCC_PATH)
        @Expect(pack.register(), true)
        @Expect(pack.register(), true) // 第二次直接返回 true，不重复注册
        @Expect(resourceExists(PROBE_RES), true)
        @Expect(pack.unregister(), true) // 一次注销即应完全卸载
        @Expect(resourceExists(PROBE_RES), false)
        @Expect(pack.unregister(), false) // 已注销，再注销是空操作
    }

    /// 未注册就注销：返回 false，不产生副作用
    @TestCase
    func testUnregisterWithoutRegister() {
        let pack = ResourcePack(RCC_PATH)
        @Expect(pack.isRegistered(), false)
        @Expect(pack.unregister(), false)
        @Expect(resourceExists(PROBE_RES), false)
    }

    /// 资源包文件不存在：注册失败而非崩溃（供上层降级为文件系统加载）
    @TestCase
    func testRegisterMissingFileFails() {
        let pack = ResourcePack("./cjqt6_g12_not_exist.rcc")
        @Expect(pack.register(), false)
        @Expect(pack.isRegistered(), false)
        @Expect(resourceExists(PROBE_RES), false)
        @Expect(pack.unregister(), false)
    }

    /// resourceExists 与真实文件路径一致（薄封装 QFile::exists）
    @TestCase
    func testResourceExistsOnDiskFile() {
        @Expect(resourceExists(RCC_PATH), true)
        @Expect(resourceExists("./cjqt6_g12_not_exist.rcc"), false)
    }

    /// 反复注册/注销 50 轮：每轮都必须"注册后可见、注销后不可见"
    /// （若出现漏注销导致 Qt 引用计数累积，第一轮之后的断言即失败）
    @TestCase
    func testRepeatedRegisterUnregisterCycles() {
        let pack = ResourcePack(RCC_PATH)
        var round = 0
        while (round < 50) {
            @Expect(pack.register(), true)
            @Expect(resourceExists(PROBE_RES), true)
            @Expect(pack.unregister(), true)
            @Expect(resourceExists(PROBE_RES), false)
            round = round + 1
        }
        @Expect(pack.getPath(), RCC_PATH)
    }
}
