package CjDash.data

import cjqt6.core.*
import cjqt6.network.*

// ============================================================
// 极简异步 HTTP 客户端（M2）
// ------------------------------------------------------------
// 用法：`fetcher.get(url) { ok, body, err => ... }`
//   - 回调在 **Qt 事件循环线程**执行（与 UI 同线程，无需 UiPoster）；
//   - 走 G7 的 `setOnFinishedCapture`：闭包直接捕获 `reply` 与 `onDone`，
//     不必自建"指针 → 上下文"全局表；闭包按 reply 指针登记，`reply.close()` 时自动注销；
//   - 网络失败（断网/连接被拒/超时）走 `ok == false`，**不抛异常**，调用方可重试。
// ============================================================

/// 一次 GET 的结果：(是否成功, 响应体, 错误描述)
public type FetchCallback = (Bool, String, String) -> Unit

public class HttpFetcher {
    private var nam: ?QNetworkAccessManager = None

    public init() {}

    /// 异步 GET
    public func get(url: String, onDone: FetchCallback): Unit {
        let manager = ensureManager()
        let reply = manager.get(QNetworkRequest(url))
        reply.setOnFinishedCapture(
            {
                =>
                    let ok = reply.error() == 0
                    if (ok) {
                        onDone(true, reply.readAll(), "")
                    } else {
                        onDone(false, "", "${reply.error()} ${reply.errorString()}")
                    }
                    reply.close() // 用完显式释放，不依赖 GC（G6：借用语义不影响拥有者）
            }
        )
    }

    /// 释放网络管理器（退出时调用；正在进行的请求由 Qt 侧收尾）
    public func close(): Unit {
        match (nam) {
            case Some(m) => m.close()
            case None => ()
        }
        nam = None
    }

    /// 惰性创建并长期持有 QNetworkAccessManager（终结器已禁用，不能指望 GC）
    private func ensureManager(): QNetworkAccessManager {
        match (nam) {
            case Some(m) => m
            case None =>
                let m = QNetworkAccessManager()
                nam = Some(m)
                m
        }
    }
}
