package cjqt6.network

import cjqt6.core.*
import std.collection.{HashMap}
import std.sync.{Mutex}

// ============================================================
// QNetworkReply finished 的「可捕获闭包」注册表（P1c 捕获路径）
// ------------------------------------------------------------
// 背景：CFunc 不能捕获局部变量，`setOnFinished(Int64Callback)` 只能接顶层函数 /
// 全局状态，于是调用方为了拿到 srcId 之类的上下文，往往不得不自建"指针 → 上下文"全局表。
//
// 做法：闭包按 **reply 指针** 登记在本注册表，native 侧只连一个顶层调度器：
//   信号触发 -> gFinishedDispatcher(replyPtr) -> 查表调用闭包
// 之所以能用 reply 指针当键（而不是像其它模块那样走 native 的 id 派发），
// 是因为 `QNetworkReply::finished` 的桥接回调本来就会把 reply 指针传回来。
// 闭包在 `QNetworkReply.close()` 时统一注销，句柄被丢弃也不会滞留注册表。
// ============================================================

private var gFinishedHandlers: HashMap<Int64, () -> Unit> = HashMap<Int64, () -> Unit>()
private let gFinishedLock = Mutex()

// 顶层调度器（CFunc，仅引用全局注册表、不捕获局部变量）
private let gFinishedDispatcher: Int64Callback = {
    replyPtr: Int64 =>
        var cb: ?(() -> Unit) = None
        synchronized(gFinishedLock) {
            cb = gFinishedHandlers.get(replyPtr)
        }
        // 锁内只取闭包、锁外调用：回调体内再注册/注销时不重入死锁
        match (cb) {
            case Some(f) => f()
            case None => ()
        }
}

/// 注销某 reply 的捕获闭包（`close()` 调用，幂等）
private func unregisterFinishedHandler(replyPtr: Int64): Unit {
    synchronized(gFinishedLock) {
        gFinishedHandlers.remove(replyPtr)
    }
}

// ============================================================
// QNetworkRequest / QNetworkReply / QNetworkAccessManager FFI
// ============================================================

foreign func qNetworkRequestCreate(url: CString): Int64

foreign func qNetworkRequestDelete(ptr: Int64): Unit

foreign func qNetworkRequestSetUrl(ptr: Int64, url: CString): Unit

foreign func qNetworkRequestUrl(ptr: Int64): CString

foreign func qNetworkRequestSetHeader(ptr: Int64, header: Int32, value: CString): Unit

foreign func qNetworkRequestHeader(ptr: Int64, header: Int32): CString

foreign func qNetworkRequestSetRawHeader(ptr: Int64, name: CString, value: CString): Unit

foreign func qNetworkRequestSetTransferTimeout(ptr: Int64, timeoutMs: Int32): Unit

foreign func qNetworkAccessManagerCreate(): Int64

foreign func qNetworkAccessManagerDelete(ptr: Int64): Unit

foreign func qNetworkAccessManagerGet(ptr: Int64, requestPtr: Int64): Int64

foreign func qNetworkAccessManagerPost(ptr: Int64, requestPtr: Int64, data: CString): Int64

foreign func qNetworkAccessManagerPut(ptr: Int64, requestPtr: Int64, data: CString): Int64

foreign func qNetworkAccessManagerDeleteResource(ptr: Int64, requestPtr: Int64): Int64

foreign func qNetworkAccessManagerSetTransferTimeout(ptr: Int64, timeoutMs: Int32): Unit

foreign func qNetworkReplyReadAll(ptr: Int64): CString

foreign func qNetworkReplyBytesAvailable(ptr: Int64): Int64

foreign func qNetworkReplyError(ptr: Int64): Int32

foreign func qNetworkReplyErrorString(ptr: Int64): CString

foreign func qNetworkReplyStatusCode(ptr: Int64): Int32

foreign func qNetworkReplyHeader(ptr: Int64, header: Int32): CString

foreign func qNetworkReplyIsFinished(ptr: Int64): Bool

foreign func qNetworkReplyIsRunning(ptr: Int64): Bool

foreign func qNetworkReplyAbort(ptr: Int64): Unit

foreign func qNetworkReplyClose(ptr: Int64): Unit

foreign func qNetworkReplyDelete(ptr: Int64): Unit

foreign func qNetworkReplyUrl(ptr: Int64): CString

foreign func qNetworkReplyConnectFinished(ptr: Int64, callback: Int64Callback): Unit

foreign func qNetworkReplyDisconnectCallbacks(ptr: Int64): Unit

// ============================================================
// 已知HTTP头常量
// ============================================================
public class KnownHeaders {
    public static func contentType(): Int32 {
        0
    }
    public static func contentLength(): Int32 {
        1
    }
    public static func location(): Int32 {
        2
    }
    public static func lastModified(): Int32 {
        3
    }
    public static func cookie(): Int32 {
        4
    }
    public static func setCookie(): Int32 {
        5
    }
    public static func userAgent(): Int32 {
        6
    }
    public static func referer(): Int32 {
        7
    }
    public static func server(): Int32 {
        8
    }
}

// ============================================================
// QNetworkRequest - 网络请求
// ============================================================
public class QNetworkRequest <: QtResource {
    private var ptr: Int64 = 0
    private var closed: Bool = false

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (ptr == 0 || closed) {
            throw ResourceDisposedException("QNetworkRequest already deleted")
        }
    }

    /// 从URL创建网络请求
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init(url: String) {
        unsafe {
            withCString(url) {c => ptr = qNetworkRequestCreate(c)}
            if (ptr == 0) {
                throw CreateFailedException("QNetworkRequest create failed")
            }
        }
    }

    /// 设置URL
    public func setUrl(url: String): Unit {
        checkValid()
        unsafe {
            withCString(url) {c => qNetworkRequestSetUrl(ptr, c)}
        }
    }

    /// 获取URL
    public func url(): String {
        checkValid()
        unsafe {
            let cstr = qNetworkRequestUrl(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 设置HTTP头
    public func setHeader(header: Int32, value: String): Unit {
        checkValid()
        unsafe {
            withCString(value) {c => qNetworkRequestSetHeader(ptr, header, c)}
        }
    }

    /// 获取HTTP头
    public func header(header: Int32): String {
        checkValid()
        unsafe {
            let cstr = qNetworkRequestHeader(ptr, header)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 设置原始HTTP头
    public func setRawHeader(name: String, value: String): Unit {
        checkValid()
        unsafe {
            let nstr = LibC.mallocCString(name)
            let vstr = LibC.mallocCString(value)
            qNetworkRequestSetRawHeader(ptr, nstr, vstr)
            LibC.free(nstr)
            LibC.free(vstr)
        }
    }

    /// 设置传输超时（毫秒）
    public func setTransferTimeout(timeoutMs: Int32): Unit {
        checkValid()
        unsafe { qNetworkRequestSetTransferTimeout(ptr, timeoutMs) }
    }

    public func getPtr(): Int64 {
        ptr
    }

    /// 是否已关闭（资源已释放）
    public func isClosed(): Bool {
        closed
    }

    /// 检查对象有效性（QNetworkRequest 非 QObject 值对象）
    public func isValid(): Bool {
        return !closed && ptr != 0
    }

    public func close(): Unit {
        if (!closed && ptr != 0) {
            unsafe { qNetworkRequestDelete(ptr) }
            ptr = 0
            closed = true
        }
    }
}

// ============================================================
// QNetworkReply - 网络响应
// ============================================================
public class QNetworkReply <: QtResource {
    private var ptr: Int64 = 0
    private var closed: Bool = false
    /// 是否拥有原生对象所有权（`fromPtr` 包装的指针为 false，close() 只标记关闭不删除）
    private var owned: Bool = true

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (ptr == 0 || closed) {
            throw ResourceDisposedException("QNetworkReply already deleted")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QNetworkReply 底层 Qt 对象已失效")
        }
    }

    internal init(p: Int64) {
        ptr = p
        trackObject(ptr)
    }

    /// 私有构造函数：owned 决定是否接管原生对象所有权
    private init(p: Int64, owned: Bool) {
        this.ptr = p
        this.owned = owned
        if (owned) {
            trackObject(p)
        }
    }

    /// 从原生指针包装（**借用**：不接管所有权，`close()` 只标记关闭、不删除底层对象）
    ///
    /// 用途：`setOnFinished` 之类的回调只会把 reply 指针传进来，借它把指针还原成可调用对象。
    /// 该包装与创建该 reply 的对象**共用同一个底层 QNetworkReply**，因此
    /// **只能由拥有者负责释放**；借用包装 `close()` 既不会 `delete`，也不会从对象存活表注销
    /// （否则拥有者随后调用 `isValid()` 会误判为失效）。
    ///
    /// 借用包装同样要**注册**存活表：reply 的创建/销毁非常频繁，地址极易被复用，
    /// 不注册的话会撞上陈旧死条目被误判失效（见 reverse_invalidation_test.cj）。
    public static func fromPtr(p: Int64): QNetworkReply {
        let r = QNetworkReply(p, false)
        trackObject(p)
        r
    }

    /// 读取所有响应数据
    public func readAll(): String {
        checkValid()
        unsafe {
            let cstr = qNetworkReplyReadAll(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 获取可用字节数
    public func bytesAvailable(): Int64 {
        checkValid()
        unsafe { qNetworkReplyBytesAvailable(ptr) }
    }

    /// 获取错误码
    public func error(): Int32 {
        checkValid()
        unsafe { qNetworkReplyError(ptr) }
    }

    /// 获取错误描述
    public func errorString(): String {
        checkValid()
        unsafe {
            let cstr = qNetworkReplyErrorString(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 获取HTTP状态码
    public func statusCode(): Int32 {
        checkValid()
        unsafe { qNetworkReplyStatusCode(ptr) }
    }

    /// 获取响应头
    public func header(header: Int32): String {
        checkValid()
        unsafe {
            let cstr = qNetworkReplyHeader(ptr, header)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    /// 请求是否完成
    public func isFinished(): Bool {
        checkValid()
        unsafe { qNetworkReplyIsFinished(ptr) }
    }

    /// 请求是否进行中
    public func isRunning(): Bool {
        checkValid()
        unsafe { qNetworkReplyIsRunning(ptr) }
    }

    /// 中止请求
    public func abort(): Unit {
        checkValid()
        unsafe { qNetworkReplyAbort(ptr) }
    }

    /// 获取请求URL
    public func url(): String {
        checkValid()
        unsafe {
            let cstr = qNetworkReplyUrl(ptr)
            let result = cstr.toString()
            freeBridgeString(cstr)
            return result
        }
    }

    // ---- 信号连接 ----

    /// 请求完成时回调（参数为reply指针）
    public func setOnFinished(callback: Int64Callback): Unit {
        checkValid()
        unsafe { qNetworkReplyConnectFinished(ptr, callback) }
    }

    /// 请求完成回调（**可捕获局部变量**，P1c 捕获路径）
    ///
    /// 与 `setOnFinished(Int64Callback)` 的区别：本方法接受普通闭包，**可以直接捕获局部变量**
    /// （例如当前请求对应的数据源 id），不必再自建"指针 → 上下文"全局表。
    /// 闭包**不带参数**：需要 reply 指针时用 `setOnFinished`，或在闭包内用捕获到的
    /// `QNetworkReply` 对象（`QNetworkReply.fromPtr(replyPtr)` 也能把回调参数还原成对象）。
    /// 闭包按 reply 指针登记，`close()` 时自动注销。
    public func setOnFinishedCapture(callback: () -> Unit): Unit {
        checkValid()
        synchronized(gFinishedLock) {
            gFinishedHandlers[ptr] = callback
        }
        unsafe { qNetworkReplyConnectFinished(ptr, gFinishedDispatcher) }
    }

    public func getPtr(): Int64 {
        ptr
    }

    /// 是否已关闭（资源已释放）
    public func isClosed(): Bool {
        closed
    }

    /// 检查对象有效性（未关闭且指针有效）
    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    /// 释放资源（使用deleteLater确保线程安全）
    ///
    /// 借用包装（`fromPtr` 创建）只标记自身关闭，不删除底层对象、也不注销对象存活表。
    public func close(): Unit {
        if (!closed && ptr != 0) {
            if (!owned) {
                ptr = 0
                closed = true
                return
            }
            // 拥有者真正释放前，先摘掉本模块登记的捕获闭包，避免注册表滞留
            unregisterFinishedHandler(ptr)
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe {
                qNetworkReplyDisconnectCallbacks(ptr)
                qNetworkReplyDelete(ptr)
            }
            ptr = 0
            closed = true
        }
    }
}

// ============================================================
// QNetworkAccessManager - 网络访问管理器
// ============================================================
public class QNetworkAccessManager <: QtResource {
    private var ptr: Int64 = 0
    private var closed: Bool = false

    /// throws: ResourceDisposedException 对象已释放或底层 Qt 对象失效时抛出
    public func checkValid(): Unit {
        if (ptr == 0 || closed) {
            throw ResourceDisposedException("QNetworkAccessManager already deleted")
        }
        if (!isObjectAlive(ptr)) {
            throw ResourceDisposedException("QNetworkAccessManager 底层 Qt 对象已失效")
        }
    }

    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public init() {
        unsafe {
            ptr = qNetworkAccessManagerCreate()
            if (ptr == 0) {
                throw CreateFailedException("QNetworkAccessManager create failed")
            }
        }
        trackObject(ptr)
    }

    /// 发送GET请求
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public func get(request: QNetworkRequest): QNetworkReply {
        checkValid()
        unsafe {
            let replyPtr = qNetworkAccessManagerGet(ptr, request.getPtr())
            if (replyPtr == 0) {
                throw CreateFailedException("QNetworkReply create failed")
            }
            return QNetworkReply(replyPtr)
        }
    }

    /// 发送POST请求
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public func post(request: QNetworkRequest, data: String): QNetworkReply {
        checkValid()
        unsafe {
            let cstr = LibC.mallocCString(data)
            let replyPtr = qNetworkAccessManagerPost(ptr, request.getPtr(), cstr)
            LibC.free(cstr)
            if (replyPtr == 0) {
                throw CreateFailedException("QNetworkReply create failed")
            }
            return QNetworkReply(replyPtr)
        }
    }

    /// 发送PUT请求
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public func put(request: QNetworkRequest, data: String): QNetworkReply {
        checkValid()
        unsafe {
            let cstr = LibC.mallocCString(data)
            let replyPtr = qNetworkAccessManagerPut(ptr, request.getPtr(), cstr)
            LibC.free(cstr)
            if (replyPtr == 0) {
                throw CreateFailedException("QNetworkReply create failed")
            }
            return QNetworkReply(replyPtr)
        }
    }

    /// 发送DELETE请求
    /// throws: CreateFailedException 底层 Qt 对象创建失败时抛出
    public func deleteResource(request: QNetworkRequest): QNetworkReply {
        checkValid()
        unsafe {
            let replyPtr = qNetworkAccessManagerDeleteResource(ptr, request.getPtr())
            if (replyPtr == 0) {
                throw CreateFailedException("QNetworkReply create failed")
            }
            return QNetworkReply(replyPtr)
        }
    }

    /// 设置传输超时（毫秒）
    public func setTransferTimeout(timeoutMs: Int32): Unit {
        checkValid()
        unsafe { qNetworkAccessManagerSetTransferTimeout(ptr, timeoutMs) }
    }

    public func getPtr(): Int64 {
        ptr
    }

    /// 是否已关闭（资源已释放）
    public func isClosed(): Bool {
        closed
    }

    /// 检查对象有效性（未关闭且指针有效）
    public func isValid(): Bool {
        return !closed && ptr != 0 && isObjectAlive(ptr)
    }

    public func close(): Unit {
        if (!closed && ptr != 0) {
            if (!isObjectAlive(ptr)) {
                untrackObject(ptr)
                ptr = 0
                closed = true
                return
            }
            untrackObject(ptr)
            unsafe { qNetworkAccessManagerDelete(ptr) }
            ptr = 0
            closed = true
        }
    }
}
