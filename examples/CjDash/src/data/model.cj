package CjDash.data

import std.collection.*
import cjqt6.core.*

// ============================================================
// 领域模型与 JSON 解析（M2）
// ============================================================

/// 一条指标采样（窄表设计：一行一个指标，新增数据源不必改表结构）
public struct Metric {
    public let srcId: Int64
    public let ts: Int64
    public let name: String
    public let value: Float64
    public let unit: String

    public init(srcId!: Int64, ts!: Int64, name!: String, value!: Float64, unit!: String) {
        this.srcId = srcId
        this.ts = ts
        this.name = name
        this.value = value
        this.unit = unit
    }
}

/// 数据源
public struct DataSource {
    public let id: Int64
    public let name: String
    public let kind: String // http | sample
    public let url: String

    public init(id!: Int64, name!: String, kind!: String, url!: String) {
        this.id = id
        this.name = name
        this.kind = kind
        this.url = url
    }
}

/// 内置数据源清单（M2：写死在码里；后续可改为从 `sources` 表读取）
public let DATA_SOURCES: Array<DataSource> = [
    DataSource(id: 1, name: "芜湖 · 环境（内置样例）", kind: "sample", url: ""),
    DataSource(id: 2, name: "本地 HTTP 服务（M2 演示）", kind: "http", url: "http://127.0.0.1:8080/metrics")
]

/// 解析服务端响应（形如）：
/// `{"metrics":[{"name":"temperature","value":23.5,"unit":"℃"}, ...]}`
///
/// **G8 纪律**：`object()/value()/at()/toObject()/toArray()` 每个都是一次堆分配，
/// 统一交给 `JsonScope` 释放；单层字段用**扁平 getter**，不产生额外堆对象。
/// 非法 JSON / 结构不符一律返回空列表（不抛异常），调用方按"零条采样"处理。
public func parseMetrics(body: String, srcId: Int64, ts: Int64): ArrayList<Metric> {
    let result = ArrayList<Metric>()
    let scope = JsonScope()
    let doc = scope.own(QJsonDocument(body))
    // 解析失败时 native 返回 0 指针，此时 isValid() 为 false（先判 isValid 再判结构，避免抛异常）
    if (!doc.isValid() || !doc.isObject()) {
        scope.close()
        return result
    }
    let root = scope.own(doc.object())
    if (!root.contains("metrics")) {
        scope.close()
        return result
    }
    let arrVal = scope.own(root.value("metrics"))
    let arrPtr = arrVal.toArray()
    if (arrPtr == 0) {
        scope.close()
        return result
    }
    let arr = scope.own(QJsonArray(arrPtr))
    var i: Int32 = 0
    while (i < arr.size()) {
        let itemVal = scope.own(arr.at(i))
        let item = scope.own(QJsonObject(itemVal.toObject()))
        if (item.isValid()) {
            let name = item.getString("name")
            if (name.size > 0) {
                result.add(
                    Metric(srcId: srcId, ts: ts, name: name, value: item.getDouble("value", defaultVal: 0.0),
                        unit: item.getString("unit")))
            }
        }
        i = i + 1
    }
    scope.close()
    return result
}

/// 离线兜底：本地合成一组样例指标（无需网络即可让仪表盘/图表有数据）
///
/// 数值由 `seed` 决定（同一 seed 结果稳定，便于测试断言），三个指标的取值区间：
/// temperature 20.0~29.9 ℃ / humidity 40~89 % / pressure 1000~1029 hPa
public func sampleMetrics(srcId: Int64, ts: Int64, seed: Int64): ArrayList<Metric> {
    let result = ArrayList<Metric>()
    let s = seed % 1000
    let temp = 20.0 + Float64(s % 100) / 10.0
    let humi = 40.0 + Float64((s * 7) % 50)
    let pres = 1000.0 + Float64((s * 3) % 30)
    result.add(Metric(srcId: srcId, ts: ts, name: "temperature", value: temp, unit: "℃"))
    result.add(Metric(srcId: srcId, ts: ts, name: "humidity", value: humi, unit: "%"))
    result.add(Metric(srcId: srcId, ts: ts, name: "pressure", value: pres, unit: "hPa"))
    return result
}
