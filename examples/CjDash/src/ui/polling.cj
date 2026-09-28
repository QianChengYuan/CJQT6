package CjDash.ui

import cjqt6.core.*
import CjDash.app.*
import CjDash.data.*

// ============================================================
// 自动刷新（M5）：QTimer 轮询当前数据源
// ------------------------------------------------------------
// 用 `setOnTimeoutCapture`（闭包可捕获局部变量）而不是 `setOnTimeout`（CFunc 不能捕获局部变量），
// 于是定时器可在闭包内直接访问，停止/释放不必再自建"指针 → 定时器"全局表。
//
// 每 tick 只刷新**当前选中的数据源**：http 源打不通时状态栏会给出可读错误，
// 若同时轮询全部数据源，错误提示会每 tick 刷一次状态栏（噪音）。
// 注意：`QTimer` **没有 `isActive()`**（只有 start/stop），运行状态在本类里自己记。
// ============================================================

var gPolling: ?PollingService = None

/// 全局轮询服务（惰性单例）
public func polling(): PollingService {
    match (gPolling) {
        case Some(p) => p
        case None =>
            let p = PollingService()
            gPolling = Some(p)
            p
    }
}

public class PollingService {
    private var timer: ?QTimer = None
    private var ticks: Int64 = 0
    private var intervalMs: Int32 = 2000
    private var running: Bool = false
    /// 宿主窗口（主窗口）包装；None 表示不做存活校验
    private var host: ?QtWidget = None

    public init() {}

    /// 绑定宿主窗口：宿主失效后 `tick()` 会自动停表
    ///
    /// 必要性（实测）：仓颉侧 `QMainWindow.close()` 是"**直接 delete**"、**不发 Close 事件**，
    /// 主窗口一销毁，轮询定时器却仍会被派发；此时 `refreshSource` 去刷已析构的 QLabel 会抛
    /// 「QLabel 底层 Qt 对象已失效」，异常穿出事件循环直接中断应用。
    ///
    /// 判定用**包装的 `isValid()`**（`!closed && ptr != 0 && isObjectAlive(ptr)`），而不是
    /// 裸指针 + `isObjectAlive`：`close()` 会顺带 `untrackObject`，而存活表对"未 track 的地址"
    /// 视为存活 —— 只用指针判断会得到"窗口还活着"的错误结论（实测踩到）。
    public func attachWindow(target: QtWidget): Unit {
        host = Some(target)
    }

    /// 宿主是否已失效（仓颉侧 `close()` 过 / 被外部销毁）
    private func hostGone(): Bool {
        match (host) {
            case Some(w) => !w.isValid()
            case None => false
        }
    }

    /// 开始轮询；已在运行时按新间隔重启
    public func start(intervalMs!: Int32 = 2000): Unit {
        this.intervalMs = intervalMs
        match (timer) {
            case Some(t) =>
                t.setInterval(intervalMs)
                t.stop()
                t.start()
            case None =>
                let t = QTimer()
                t.setInterval(intervalMs)
                t.setOnTimeoutCapture({=> tick()})
                t.start()
                timer = Some(t)
        }
        running = true
    }

    /// 停止轮询（定时器保留复用；`QTimer` 本身没有 isActive()，运行状态自己记）
    public func stop(): Unit {
        match (timer) {
            case Some(t) => t.stop()
            case None => ()
        }
        running = false
    }

    public func isRunning(): Bool {
        running
    }

    public func interval(): Int32 {
        intervalMs
    }

    public func tickCount(): Int64 {
        ticks
    }

    /// 一次轮询：刷新当前选中的数据源（自测直接调用它，不依赖事件循环）
    ///
    /// 先校验宿主窗口是否还活着：宿主已销毁就**自行停表并返回**，
    /// 绝不在已析构的控件上刷新（见 `attachWindow` 的说明）。
    public func tick(): Unit {
        if (hostGone()) {
            stop() // 保留 host 引用：后续 tick 一律短路，绝不再碰已析构的控件
            return
        }
        ticks = ticks + 1
        refreshSource(findSource(gSelectedSourceId))
    }

    /// 释放定时器
    public func dispose(): Unit {
        stop()
        match (timer) {
            case Some(t) => t.close()
            case None => ()
        }
        timer = None
        host = None
        gPolling = None
    }
}
