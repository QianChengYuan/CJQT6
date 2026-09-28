package CjDash.app

import std.collection.*
import std.fs.*
import std.math.*
import cjqt6.multimedia.*
import cjqt6.richwidgets.*
import CjDash.data.*

// ============================================================
// 告警（M5）：阈值跃迁判定 + 提示音 + Toast
// ------------------------------------------------------------
// 三条设计约束：
//   1) **去抖**：只在"未越阈 → 越阈"的**跃迁**上报一次。轮询每秒都在跑，若"越阈即报"
//      会变成刷屏；连续越阈必须保持沉默（`overState` 记住上一次的判定）。
//   2) **去重**：同一指标的两次跃迁若落在冷却窗口内（`ALERT_COOLDOWN_MS`），只算一次；
//      Toast 侧再用库自带的 `Toast.showThrottled`（同文案窗口内不重复）兜第二道。
//   3) **降级**：提示音资源本示例**不随仓库分发**（`.wav` 在 .gitignore 里），首次告警时
//      现场生成一个 150ms/880Hz 的 WAV；生成失败（目录只读等）或音频设备不可用（CI/无声音卡）
//      时**静默降级**为"只有 Toast"，绝不让告警路径把主流程带崩。
//
// 调用点：`refreshSource` 写完库后调 `alerts().observe(metrics)`（sample 与 http 两条路径都过）。
// ============================================================

/// 提示音文件（相对工作目录；`.gitignore` 已排除 `*.wav`）
public let ALERT_WAV: String = "sounds/alert.wav"
private let ALERT_WAV_DIR: String = "sounds"

/// 同一指标的去重窗口（毫秒）
public let ALERT_COOLDOWN_MS: Int64 = 5000
var gAlerts: ?AlertMonitor = None

/// 全局告警监视器（惰性单例；Qt 对象必须长期持有，不能指望 GC）
public func alerts(): AlertMonitor {
    match (gAlerts) {
        case Some(a) => a
        case None =>
            let a = AlertMonitor()
            gAlerts = Some(a)
            a
    }
}

public class AlertMonitor {
    /// 每个指标上一次是否越阈 —— 跃迁判定的依据
    private let overState: HashMap<String, Bool> = HashMap<String, Bool>()
    /// 每个指标上次触发时刻（毫秒）
    private let lastFireMs: HashMap<String, Int64> = HashMap<String, Int64>()
    private var sound: ?QSoundEffect = None
    private var soundChecked: Bool = false
    private var toneOk: Bool = false
    private var fired: Int64 = 0
    private var suppressed: Int64 = 0
    private var lastMsg: String = ""
    private var enabled: Bool = true

    public init() {}

    /// 临时开关（自测用）
    ///
    /// M2 的"50 轮全链路零增长"要量的是**数据链路本身**，而告警会惰性创建 Toast 与提示音
    /// 这类一次性对象；且静态 Toast 在没有事件循环的自测环境里不会自行关闭，
    /// 会污染"零增长"判定。量完即恢复。
    public func setEnabled(value: Bool): Unit {
        enabled = value
    }

    public func isEnabled(): Bool {
        enabled
    }

    /// 观察一批刚写入的采样；返回本次新触发的告警条数
    public func observe(metrics: ArrayList<Metric>): Int64 {
        if (!enabled) {
            return 0
        }
        var firedNow: Int64 = 0
        for (spec in METRIC_SPECS) {
            match (latestOf(metrics, spec.name)) {
                case Some(v) =>
                    let over = v > spec.threshold
                    let was = overState.get(spec.name) ?? false
                    overState[spec.name] = over
                    if (over && !was) {
                        if (inCooldown(spec.name)) {
                            suppressed = suppressed + 1
                        } else {
                            fire(spec, v)
                            firedNow = firedNow + 1
                        }
                    }
                case None => ()
            }
        }
        firedNow
    }

    /// 触发次数（自测用）
    public func firedCount(): Int64 {
        fired
    }

    /// 被冷却窗口压掉的次数（自测用）
    public func suppressedCount(): Int64 {
        suppressed
    }

    /// 最近一条告警文案（自测用）
    public func lastMessage(): String {
        lastMsg
    }

    /// 提示音资源是否可用（生成成功）
    public func toneAvailable(): Bool {
        toneOk
    }

    /// QSoundEffect 状态（`SoundEffectStatus`；未创建时返回 Null）
    public func soundStatus(): Int32 {
        match (sound) {
            case Some(se) => se.status()
            case None => SoundEffectStatus.Null()
        }
    }

    /// 提示音是否已就绪（异步加载完成；CI/无声卡环境可能一直是 Loading/Error，属正常）
    public func soundReady(): Bool {
        soundStatus() == SoundEffectStatus.Ready()
    }

    /// 复位全部状态（自测用）
    public func reset(): Unit {
        overState.clear()
        lastFireMs.clear()
        fired = 0
        suppressed = 0
        lastMsg = ""
    }

    /// 只清冷却记录（自测用：验证"冷却过后可再次报"）
    public func resetCooldown(): Unit {
        lastFireMs.clear()
    }

    /// 释放提示音对象并摘掉单例
    public func dispose(): Unit {
        match (sound) {
            case Some(se) => se.close()
            case None => ()
        }
        sound = None
        gAlerts = None
    }

    // ========== 内部 ==========

    private func latestOf(metrics: ArrayList<Metric>, name: String): ?Float64 {
        var i = metrics.size - 1
        while (i >= 0) {
            if (metrics[i].name == name) {
                return Some(metrics[i].value)
            }
            i = i - 1
        }
        None
    }

    private func inCooldown(name: String): Bool {
        match (lastFireMs.get(name)) {
            case Some(t) => nowSecs() * 1000 - t < ALERT_COOLDOWN_MS
            case None => false
        }
    }

    private func fire(spec: MetricSpec, value: Float64): Unit {
        lastFireMs[spec.name] = nowSecs() * 1000
        fired = fired + 1
        let msg = "告警：${spec.title} ${fmt1(value)}${spec.unit} 越过阈值 ${fmt1(spec.threshold)}${spec.unit}"
        lastMsg = msg

        ensureSound()
        match (sound) {
            case Some(se) =>
                if (se.isValid() && !se.isMuted()) {
                    se.play()
                }
            case None => ()
        }

        if (toneOk) {
            appendLog(msg + "（提示音已响）")
        } else {
            appendLog(msg + "（提示音不可用，已静默降级为 Toast）")
        }
        // 第二道去重网：库自带"同文案窗口内只显示一次"。
        // 位置固定右上（仪表盘右上角不挡数值卡片），类型 Warning —— 与卡片变红同色系
        Toast.showThrottled(msg, windowMs: 5000, position: ToastPosition.TopRight, kind: ToastType.Warning)
    }

    /// 惰性准备提示音：缺失就现场生成；生成不了就永久降级（不反复重试）
    private func ensureSound(): Unit {
        if (soundChecked) {
            return
        }
        soundChecked = true
        toneOk = ensureAlertTone()
        if (!toneOk) {
            return
        }
        let se = QSoundEffect()
        se.setSourceFile(ALERT_WAV) // 本地文件用 setSourceFile（setSource 走 URL，不套 fromLocalFile）
        se.setVolume(0.6)
        sound = Some(se)
    }
}

/// 生成提示音（已存在则直接成功）：16-bit 单声道 44.1kHz / 150ms / 880Hz，线性衰减防爆音
public func ensureAlertTone(): Bool {
    try {
        if (exists(Path(ALERT_WAV))) {
            return true
        }
        let dir = Path(ALERT_WAV_DIR)
        if (!exists(dir)) {
            Directory.create(dir, recursive: true)
        }
        let data = buildAlertTone()
        let file = File(ALERT_WAV, OpenMode.Write)
        file.write(data)
        file.close()
        appendLog("提示音已生成：${ALERT_WAV}（${data.size} 字节）")
        true
    } catch (e: Exception) {
        appendLog("提示音不可用（已降级为纯 Toast）：${e}")
        false
    }
}

private let ALERT_TONE_RATE: Int64 = 44100
private let ALERT_TONE_MS: Int64 = 150
private let ALERT_TONE_SAMPLES: Int64 = 44100 * 150 / 1000

/// 提示音字节数（自测用：44 字节头 + 采样数据）
public func alertToneSize(): Int64 {
    44 + ALERT_TONE_SAMPLES * 2
}

private func buildAlertTone(): Array<Byte> {
    let rate = ALERT_TONE_RATE
    let samples = ALERT_TONE_SAMPLES
    let freq: Float64 = 880.0
    let dataSize: Int64 = samples * 2 // 16-bit 单声道
    let out = ArrayList<Byte>()
    appendAscii(out, "RIFF")
    appendInt32(out, Int32(36 + dataSize))
    appendAscii(out, "WAVE")
    appendAscii(out, "fmt ")
    appendInt32(out, 16) // fmt 块长度
    appendInt16(out, 1) // PCM
    appendInt16(out, 1) // 单声道
    appendInt32(out, Int32(rate))
    appendInt32(out, Int32(rate * 2)) // 字节率 = 采样率 × 声道数 × 2
    appendInt16(out, 2) // 块对齐
    appendInt16(out, 16) // 位深
    appendAscii(out, "data")
    appendInt32(out, Int32(dataSize))

    var i: Int64 = 0
    while (i < samples) {
        let t = Float64(i) / Float64(rate)
        let fade = 1.0 - Float64(i) / Float64(samples) // 线性衰减，避免收尾爆音
        let amp = 20000.0 * fade * sin(2.0 * 3.141592653589793 * freq * t)
        appendInt16(out, Int16(Int64(amp)))
        i = i + 1
    }

    let buf = Array<Byte>(out.size, repeat: 0)
    var k: Int64 = 0
    while (k < out.size) {
        buf[k] = out[k]
        k = k + 1
    }
    buf
}

private func appendAscii(buf: ArrayList<Byte>, text: String): Unit {
    for (b in text.toArray()) {
        buf.add(b)
    }
}

private func appendInt32(buf: ArrayList<Byte>, v: Int32): Unit {
    let n = Int64(v)
    buf.add(UInt8(n & 0xFF))
    buf.add(UInt8((n >> 8) & 0xFF))
    buf.add(UInt8((n >> 16) & 0xFF))
    buf.add(UInt8((n >> 24) & 0xFF))
}

private func appendInt16(buf: ArrayList<Byte>, v: Int16): Unit {
    let n = Int64(v)
    buf.add(UInt8(n & 0xFF))
    buf.add(UInt8((n >> 8) & 0xFF))
}
