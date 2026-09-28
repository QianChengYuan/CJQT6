package CjDash.data

import std.collection.*
import cjqt6.sql.*

// ============================================================
// SQLite 存储（M2）：建表 / 事务批量写入 / 查询
// ------------------------------------------------------------
// 设计取舍（方案第三节）：
//   - 指标用**窄表**（一行一个指标），新增数据源不改表结构；
//   - 建表逐条 `exec("CREATE TABLE ...")`（无批量 DDL 专用 API）；
//   - 展示用**视图** `metric_view` 只投影四列并起中文列名 —— `QTableView` 未封装
//     `setColumnHidden`，用视图做投影就不必为"隐藏 id/src_id"改库（见方案 0.3 P2）。
// 释放顺序规矩（G13）：view → proxy → source model → db，本类只管 db；
// 关闭时 `removeDatabase`，保证连接最后释放。
// ============================================================

/// 建表 / 视图 DDL（幂等）
private let SCHEMA_DDL: Array<String> = [
    "CREATE TABLE IF NOT EXISTS sources (" + "id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL, " +
        "kind TEXT NOT NULL, url TEXT, interval_sec INTEGER DEFAULT 60, enabled INTEGER DEFAULT 1)",
    "CREATE TABLE IF NOT EXISTS metrics (" + "id INTEGER PRIMARY KEY AUTOINCREMENT, src_id INTEGER NOT NULL, " +
        "ts INTEGER NOT NULL, name TEXT NOT NULL, value REAL NOT NULL, unit TEXT)",
    "CREATE INDEX IF NOT EXISTS idx_metrics_src_ts ON metrics(src_id, ts DESC)",
    "CREATE VIEW IF NOT EXISTS metric_view AS " +
        "SELECT ts AS 时间, name AS 指标, value AS 数值, unit AS 单位 FROM metrics"
]

/// 展示视图名（只含 时间/指标/数值/单位 四列）
public let METRIC_VIEW: String = "metric_view"

public class MetricStore {
    private let connName: String
    private let dbFile: String
    private var db: ?QSqlDatabase = None
    private var opened: Bool = false
    private var err: String = ""

    /// connName: 连接名（同一进程内唯一即可）；dbFile: SQLite 文件路径（":memory:" 为内存库）
    public init(connName: String, dbFile: String) {
        this.connName = connName
        this.dbFile = dbFile
    }

    public func isOpen(): Bool {
        opened
    }

    /// 最近一次失败原因
    public func lastError(): String {
        err
    }

    public func getDbFile(): String {
        dbFile
    }

    /// 打开数据库并建表（幂等）
    public func open(): Bool {
        if (opened) {
            return true
        }
        let d = QSqlDatabase.addDatabase(SqlDriver.sqlite(), connName)
        d.setDatabaseName(dbFile)
        if (!d.open()) {
            err = d.lastError()
            d.close()
            return false
        }
        if (!createSchema(d)) {
            d.closeDatabase()
            d.close()
            QSqlDatabase.removeDatabase(connName)
            return false
        }
        db = Some(d)
        opened = true
        return true
    }

    /// 关闭连接（幂等；须在 view/proxy/model 都释放之后调用）
    public func close(): Unit {
        if (!opened) {
            return
        }
        match (db) {
            case Some(d) =>
                d.closeDatabase()
                d.close()
            case None => ()
        }
        db = None
        QSqlDatabase.removeDatabase(connName)
        opened = false
    }

    /// 事务批量写入；返回写入行数，失败返回 -1（原因见 lastError()）
    public func insertAll(metrics: ArrayList<Metric>): Int64 {
        if (metrics.size == 0) {
            return 0
        }
        match (db) {
            case Some(d) => doInsertAll(d, metrics)
            case None =>
                err = "数据库未打开"
                -1
        }
    }

    /// 全部采样条数
    public func count(): Int64 {
        scalar("SELECT COUNT(*) FROM metrics", "", 0)
    }

    /// 指定数据源的采样条数
    public func countBySource(srcId: Int64): Int64 {
        scalar("SELECT COUNT(*) FROM metrics WHERE src_id = :src", ":src", Int32(srcId))
    }

    /// 清空全部采样（保留表结构与视图；"清空历史"功能与自测用）
    public func deleteAll(): Bool {
        match (db) {
            case Some(d) =>
                let q = QSqlQuery(d)
                var ok = false
                if (q.exec("DELETE FROM metrics")) {
                    ok = true
                } else {
                    err = q.lastError()
                }
                q.finish()
                q.close()
                ok
            case None =>
                err = "数据库未打开"
                false
        }
    }

    /// 最近 `limit` 条（按时间倒序）——供后续 M3 图表/报告取数
    public func latest(limit: Int32): ArrayList<Metric> {
        let result = ArrayList<Metric>()
        match (db) {
            case Some(d) =>
                let q = QSqlQuery(d)
                if (q.prepare("SELECT src_id, ts, name, value, unit FROM metrics ORDER BY ts DESC, id DESC LIMIT :lim")) {
                    q.bindValueInt(":lim", limit)
                    if (q.exec()) {
                        while (q.next()) {
                            result.add(
                                Metric(srcId: Int64(q.valueInt(0)), ts: Int64(q.valueInt(1)), name: q.valueString(2),
                                    value: q.valueDouble(3), unit: q.valueString(4)))
                        }
                    } else {
                        err = q.lastError()
                    }
                } else {
                    err = q.lastError()
                }
                q.finish()
                q.close()
            case None => err = "数据库未打开"
        }
        return result
    }

    // ============================================================
    // 内部实现
    // ============================================================

    /// 逐条执行 DDL（无批量 DDL 专用 API）
    private func createSchema(d: QSqlDatabase): Bool {
        let q = QSqlQuery(d)
        for (ddl in SCHEMA_DDL) {
            if (!q.exec(ddl)) {
                err = q.lastError()
                q.close()
                return false
            }
        }
        q.close()
        return true
    }

    /// 事务 + 预编译批量插入（命名占位符，逐行覆盖绑定，避免 addBindValue 累积）
    private func doInsertAll(d: QSqlDatabase, metrics: ArrayList<Metric>): Int64 {
        let q = QSqlQuery(d)
        if (!d.transaction()) {
            err = d.lastError()
            q.close()
            return -1
        }
        if (!q.prepare("INSERT INTO metrics(src_id, ts, name, value, unit) " + "VALUES(:src, :ts, :name, :val, :unit)")) {
            err = q.lastError()
            d.rollback()
            q.close()
            return -1
        }
        var written: Int64 = 0
        for (m in metrics) {
            q.bindValueInt(":src", Int32(m.srcId))
            q.bindValueInt(":ts", Int32(m.ts))
            q.bindValue(":name", m.name)
            q.bindValueDouble(":val", m.value)
            q.bindValue(":unit", m.unit)
            if (!q.exec()) {
                err = q.lastError()
                d.rollback()
                q.finish()
                q.close()
                return -1
            }
            written = written + 1
        }
        if (!d.commit()) {
            err = d.lastError()
            d.rollback()
            q.finish()
            q.close()
            return -1
        }
        q.finish()
        q.close()
        return written
    }

    /// 取单个标量（COUNT 等）
    private func scalar(sql: String, bindName: String, bindValue: Int32): Int64 {
        match (db) {
            case Some(d) =>
                let q = QSqlQuery(d)
                var v: Int64 = -1
                if (q.prepare(sql)) {
                    if (bindName.size > 0) {
                        q.bindValueInt(bindName, bindValue)
                    }
                    if (q.exec() && q.next()) {
                        v = Int64(q.valueInt(0))
                    } else {
                        err = q.lastError()
                    }
                } else {
                    err = q.lastError()
                }
                q.finish()
                q.close()
                v
            case None =>
                err = "数据库未打开"
                -1
        }
    }
}
