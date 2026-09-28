package cjqt6.core

import std.collection.{ArrayList}

// ============================================================
// JsonScope - JSON 派生对象的批量释放作用域（G8）
// ------------------------------------------------------------
// 背景：native 侧 `QJsonDocument.object()/array()`、`QJsonValue.toObject()/toArray()`、
// `QJsonObject.value()`、`QJsonArray.at()` **每一层都 `new` 一个堆对象**
// （native/src/core/bridge_json.cpp），而仓颉侧这些类型的公开 `init(p: Int64)` 不区分
// 借用/拥有、`close()` 一律 `delete`。于是"读一个三层嵌套字段"通常要手动 close
// 三到五个中间对象，漏一个就泄漏 —— M5 是每 60 秒轮询一次，2 小时 = 120 轮，指标必挂。
//
// 本类型把"登记 + 批量逆序释放"收进一个作用域：
// ```cangjie
// try (scope = JsonScope()) {
//     let doc = scope.own(QJsonDocument(body))
//     let root = scope.own(doc.object())
//     let arr = scope.own(root.value("data").toArray())
//     // ... 继续遍历 ...
// }   // 出作用域一次性逆序 close，无泄漏
// ```
//
// ★ 纪律：`QJsonValue` 本身也是 `value()` / `at()` 产生的中间堆对象，**同样要 `own()`**，
//   否则仍会漏。凡是从其它 JSON 对象派生的对象，一律 own。
// ============================================================

/// JSON 派生对象的批量释放作用域（实现 QtResource，可配合 try-with-resources 使用）
///
/// 注意：本类型**不是** Qt 对象（`getPtr()` 恒为 0），不参与对象存活表；
/// 它只负责在自己 `close()` 时把登记过的派生对象全部释放。
public class JsonScope <: QtResource {
    private let owned: ArrayList<QtResource> = ArrayList<QtResource>()
    private var closed: Bool = false
    private var failures: Int32 = 0

    public init() {}

    /// 登记一个派生对象并原样返回，便于链式书写
    ///
    /// 已关闭的对象不会被重复登记；若作用域本身已关闭，则**立即释放**该对象
    /// （避免"登记进已死作用域"式的静默泄漏）。
    public func own<T>(v: T): T where T <: QtResource {
        if (closed) {
            v.close()
            return v
        }
        if (!v.isClosed()) {
            owned.add(v)
        }
        return v
    }

    /// 已登记且尚未释放的对象个数（诊断/测试用）
    public func size(): Int32 {
        Int32(owned.size)
    }

    /// 释放过程中抛过异常的对象个数（诊断用；正常解析流程恒为 0）
    public func failureCount(): Int32 {
        failures
    }

    /// 作用域是否已关闭
    public func isClosed(): Bool {
        closed
    }

    /// 本类型不持有原生对象，恒返回 0
    public func getPtr(): Int64 {
        0
    }

    /// 作用域是否仍可用
    public func isValid(): Bool {
        !closed
    }

    /// throws: ResourceDisposedException 作用域已关闭时抛出
    public func checkValid(): Unit {
        if (closed) {
            throw ResourceDisposedException("JsonScope already closed")
        }
    }

    /// 逆序释放全部登记对象（后创建的先释放），幂等
    ///
    /// 单个对象释放失败不会中断循环 —— 否则它后面的对象会连带泄漏。
    public func close(): Unit {
        if (closed) {
            return
        }
        var i = owned.size - 1
        while (i >= 0) {
            try {
                if (!owned[i].isClosed()) {
                    owned[i].close()
                }
            } catch (e: Exception) {
                // 容错：单个对象释放失败不能中断循环，否则它后面的对象会连带泄漏。
                // 只计数留痕、不打印（库内避免静默噪音），可用 failureCount() 查询。
                failures += 1
            }
            i -= 1
        }
        owned.clear()
        closed = true
    }
}
