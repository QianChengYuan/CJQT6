package CjDash.app

import std.collection.*
import cjqt6.core.*
import cjqt6.widgets.*
import CjDash.data.*

// ============================================================
// 运行期全局状态（M2）
// ------------------------------------------------------------
// 两个仓颉约束决定了这里集中放状态：
//   1) Qt 对象必须被长期持有（终结器已禁用，不能指望 GC）；
//   2) 回调是 CFunc / 顶层闭包，**不能捕获局部变量**，只能经模块级变量访问。
// 分层：本包只依赖 `CjDash.data`（不依赖 ui），UI 反过来依赖本包 —— 避免包循环。
// ============================================================

/// 主数据库文件（相对工作目录；`cjpm run` 的工作目录即工程根）
public let DB_FILE: String = "cjdash.db"

/// 主连接名（存储与 QSqlTableModel 必须用同一个连接名）
public let DB_CONN: String = "cjdash_main"

/// 运行日志上限（长跑时避免无界增长）
private let LOG_LIMIT: Int64 = 200
var gStore: ?MetricStore = None
var gFetcher: ?HttpFetcher = None
let gLog: ArrayList<String> = ArrayList<String>()
var gSampleSeed: Int64 = 0

/// 惰性打开并返回存储；失败返回 None（原因见 appendLog 的日志行）
public func store(): ?MetricStore {
    match (gStore) {
        case Some(s) => Some(s)
        case None =>
            let s = MetricStore(DB_CONN, DB_FILE)
            if (s.open()) {
                gStore = Some(s)
                appendLog("数据库已打开：${DB_FILE}")
                Some(s)
            } else {
                appendLog("数据库打开失败：${s.lastError()}")
                None
            }
    }
}

/// 惰性创建并长期持有 HTTP 客户端
public func fetcher(): HttpFetcher {
    match (gFetcher) {
        case Some(f) => f
        case None =>
            let f = HttpFetcher()
            gFetcher = Some(f)
            f
    }
}

/// 写入采样（无存储时返回 -1）
public func persistMetrics(metrics: ArrayList<Metric>): Int64 {
    match (store()) {
        case Some(s) => s.insertAll(metrics)
        case None => -1
    }
}

/// 退出时释放（顺序：网络 → 数据库；UI 侧由调用方先释放 view/proxy/model）
public func disposeAppState(): Unit {
    match (gFetcher) {
        case Some(f) => f.close()
        case None => ()
    }
    gFetcher = None
    match (gStore) {
        case Some(s) => s.close()
        case None => ()
    }
    gStore = None
}

/// 追加一行运行日志（带时间戳，超限丢最旧）
public func appendLog(line: String): Unit {
    if (gLog.size >= LOG_LIMIT) {
        gLog.remove(at: 0)
    }
    gLog.add("${nowStamp()}  ${line}")
}

/// 日志快照（副本，避免调用方持有内部列表）
public func logSnapshot(): ArrayList<String> {
    let copy = ArrayList<String>()
    for (l in gLog) {
        copy.add(l)
    }
    copy
}

/// 离线样例的下一个种子（每次刷新取不同值，便于看出数据在变）
public func nextSampleSeed(): Int64 {
    gSampleSeed = gSampleSeed + 7
    gSampleSeed
}

/// 当前 Unix 秒
public func nowSecs(): Int64 {
    let dt = QDateTime.currentDateTime()
    let secs = Int64(dt.toSecsSinceEpoch())
    dt.delete()
    secs
}

/// 便于阅读的时间戳
public func nowStamp(): String {
    let dt = QDateTime.currentDateTime()
    let stamp = dt.toString("yyyy-MM-dd HH:mm:ss")
    dt.delete()
    stamp
}
