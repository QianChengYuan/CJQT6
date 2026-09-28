#include <QJsonDocument>
#include <QJsonObject>
#include <QJsonArray>
#include <QJsonValue>
#include <QJsonParseError>
#include <QStringList>
#include <atomic>
#include "bridge_string_utils.h"
#include "bridge_delete.h"

static QStringList g_jsonKeyList;

// ============================================================
// JSON 堆对象计数（缺口 G8 的定量探针）
// ------------------------------------------------------------
// 背景：`QJsonDocument.object()/array()`、`QJsonValue.toObject()/toArray()`、
// `QJsonObject.value()`、`QJsonArray.at()` **每一层都 new 一个堆对象**返回，
// 仓颉侧必须逐个 close()，漏一个就是泄漏（每秒轮询的监控类应用必挂）。
// 本计数器统计"已 new 未 delete"的 JSON 堆对象数，供测试在批量遍历前后取差值，
// 把「close 纪律」从人工检查变成可断言的数字。
//
// 约定：所有 JSON 堆对象都必须经 jsonHeapNew 构造、经 qJson*Delete 释放，
// 这样计数才闭合（新增构造点请勿直接 new）。
// ============================================================

static std::atomic<int64_t> g_jsonHeapLive{0};

template <typename T>
static inline int64_t jsonHeapNew(T* p) {
    if (p) {
        g_jsonHeapLive.fetch_add(1, std::memory_order_relaxed);
    }
    return reinterpret_cast<int64_t>(p);
}

extern "C" {

// ============================================================
// QJsonDocument 桥接函数
// ============================================================

int64_t qJsonDocumentFromJson(const char* json) {
    QJsonParseError err;
    QJsonDocument doc = QJsonDocument::fromJson(QByteArray(json), &err);
    if (err.error == QJsonParseError::NoError) {
        return jsonHeapNew(new QJsonDocument(doc));
    }
    return 0;
}

void qJsonDocumentDelete(int64_t ptr) {
    if (ptr) g_jsonHeapLive.fetch_sub(1, std::memory_order_relaxed);
    cjqt6SafeDelete(reinterpret_cast<QJsonDocument*>(ptr));
}

const char* qJsonDocumentToJson(int64_t ptr, int32_t indent) {
    QJsonDocument* doc = reinterpret_cast<QJsonDocument*>(ptr);
    if (doc) {
        QJsonDocument::JsonFormat fmt = (indent > 0) ? QJsonDocument::Indented : QJsonDocument::Compact;
        return cjqt6::dupUtf8(doc->toJson(fmt));
    }
    return cjqt6::emptyString();
}

bool qJsonDocumentIsNull(int64_t ptr) {
    QJsonDocument* doc = reinterpret_cast<QJsonDocument*>(ptr);
    return doc ? doc->isNull() : true;
}

bool qJsonDocumentIsArray(int64_t ptr) {
    QJsonDocument* doc = reinterpret_cast<QJsonDocument*>(ptr);
    return doc ? doc->isArray() : false;
}

bool qJsonDocumentIsObject(int64_t ptr) {
    QJsonDocument* doc = reinterpret_cast<QJsonDocument*>(ptr);
    return doc ? doc->isObject() : false;
}

int64_t qJsonDocumentObject(int64_t ptr) {
    QJsonDocument* doc = reinterpret_cast<QJsonDocument*>(ptr);
    if (doc && doc->isObject()) {
        return jsonHeapNew(new QJsonObject(doc->object()));
    }
    return 0;
}

int64_t qJsonDocumentArray(int64_t ptr) {
    QJsonDocument* doc = reinterpret_cast<QJsonDocument*>(ptr);
    if (doc && doc->isArray()) {
        return jsonHeapNew(new QJsonArray(doc->array()));
    }
    return 0;
}

// ============================================================
// QJsonObject 桥接函数
// ============================================================

int64_t qJsonObjectCreate() {
    return jsonHeapNew(new QJsonObject());
}

void qJsonObjectDelete(int64_t ptr) {
    if (ptr) g_jsonHeapLive.fetch_sub(1, std::memory_order_relaxed);
    cjqt6SafeDelete(reinterpret_cast<QJsonObject*>(ptr));
}

void qJsonObjectInsert(int64_t ptr, const char* key, int64_t valuePtr) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    QJsonValue* val = reinterpret_cast<QJsonValue*>(valuePtr);
    if (obj && val) {
        obj->insert(QString::fromUtf8(key), *val);
    }
}

int64_t qJsonObjectValue(int64_t ptr, const char* key) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    if (obj) {
        return jsonHeapNew(new QJsonValue(obj->value(QString::fromUtf8(key))));
    }
    return 0;
}

// ============================================================
// QJsonObject 扁平取值（缺口 G8）
// ------------------------------------------------------------
// 背景：`value(key)` 会 new 一个 QJsonValue 返回，链式遍历必须逐个 close()，
// 漏一个就泄漏。以下 getter 直接在 C++ 侧取值、**不产生 QJson 堆对象**
// （返回的字符串仍按桥接层约定 malloc，调用方需 freeBridgeString 释放），
// 是"读一层字段"的推荐路径。
//
// 取值失败（键不存在/类型不符）返回默认值；取字符串失败返回空串。
// ============================================================

const char* qJsonObjectGetString(int64_t ptr, const char* key) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    if (obj) {
        QJsonValue v = obj->value(QString::fromUtf8(key));
        if (v.isString()) {
            return cjqt6::dupUtf8(v.toString());
        }
    }
    return cjqt6::emptyString();
}

int64_t qJsonObjectGetInt(int64_t ptr, const char* key, int64_t defaultVal) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    if (!obj) return defaultVal;
    return static_cast<int64_t>(obj->value(QString::fromUtf8(key)).toInt(static_cast<qint64>(defaultVal)));
}

double qJsonObjectGetDouble(int64_t ptr, const char* key, double defaultVal) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    return obj ? obj->value(QString::fromUtf8(key)).toDouble(defaultVal) : defaultVal;
}

bool qJsonObjectGetBool(int64_t ptr, const char* key, bool defaultVal) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    return obj ? obj->value(QString::fromUtf8(key)).toBool(defaultVal) : defaultVal;
}

bool qJsonObjectContains(int64_t ptr, const char* key) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    return obj ? obj->contains(QString::fromUtf8(key)) : false;
}

void qJsonObjectRemove(int64_t ptr, const char* key) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    if (obj) obj->remove(QString::fromUtf8(key));
}

int32_t qJsonObjectSize(int64_t ptr) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    return obj ? obj->size() : 0;
}

bool qJsonObjectIsEmpty(int64_t ptr) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    return obj ? obj->isEmpty() : true;
}

const char* qJsonObjectKeyAt(int64_t ptr, int32_t index) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(ptr);
    if (obj) {
        QStringList keys = obj->keys();
        if (index >= 0 && index < keys.size()) {
            return cjqt6::dupUtf8(keys[index]);
        }
    }
    return cjqt6::emptyString();
}

// ============================================================
// QJsonArray 桥接函数
// ============================================================

int64_t qJsonArrayCreate() {
    return jsonHeapNew(new QJsonArray());
}

void qJsonArrayDelete(int64_t ptr) {
    if (ptr) g_jsonHeapLive.fetch_sub(1, std::memory_order_relaxed);
    cjqt6SafeDelete(reinterpret_cast<QJsonArray*>(ptr));
}

void qJsonArrayAppend(int64_t ptr, int64_t valuePtr) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    QJsonValue* val = reinterpret_cast<QJsonValue*>(valuePtr);
    if (arr && val) {
        arr->append(*val);
    }
}

int64_t qJsonArrayAt(int64_t ptr, int32_t index) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    if (arr && index >= 0 && index < arr->size()) {
        return jsonHeapNew(new QJsonValue(arr->at(index)));
    }
    return 0;
}

// ============================================================
// QJsonArray 扁平取值（缺口 G8）
// ------------------------------------------------------------
// 与 QJsonObject 扁平取值同理：`at(index)` 会 new 一个 QJsonValue，
// 以下 getter 直接在 C++ 侧取值，不产生 QJson 堆对象。
// 越界/类型不符返回默认值；取字符串失败返回空串。
// ============================================================

const char* qJsonArrayGetString(int64_t ptr, int32_t index) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    if (arr && index >= 0 && index < arr->size()) {
        QJsonValue v = arr->at(index);
        if (v.isString()) {
            return cjqt6::dupUtf8(v.toString());
        }
    }
    return cjqt6::emptyString();
}

int64_t qJsonArrayGetInt(int64_t ptr, int32_t index, int64_t defaultVal) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    if (!arr || index < 0 || index >= arr->size()) return defaultVal;
    return static_cast<int64_t>(arr->at(index).toInt(static_cast<qint64>(defaultVal)));
}

double qJsonArrayGetDouble(int64_t ptr, int32_t index, double defaultVal) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    if (!arr || index < 0 || index >= arr->size()) return defaultVal;
    return arr->at(index).toDouble(defaultVal);
}

int32_t qJsonArraySize(int64_t ptr) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    return arr ? arr->size() : 0;
}

bool qJsonArrayIsEmpty(int64_t ptr) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    return arr ? arr->isEmpty() : true;
}

void qJsonArrayRemoveAt(int64_t ptr, int32_t index) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(ptr);
    if (arr) arr->removeAt(index);
}

// ============================================================
// QJsonValue 桥接函数
// ============================================================

int64_t qJsonValueCreateNull() {
    return jsonHeapNew(new QJsonValue(QJsonValue::Null));
}

int64_t qJsonValueCreateString(const char* val) {
    return jsonHeapNew(new QJsonValue(QString::fromUtf8(val)));
}

int64_t qJsonValueCreateInt(int64_t val) {
    return jsonHeapNew(new QJsonValue(static_cast<qint64>(val)));
}

int64_t qJsonValueCreateDouble(double val) {
    return jsonHeapNew(new QJsonValue(val));
}

int64_t qJsonValueCreateBool(bool val) {
    return jsonHeapNew(new QJsonValue(val));
}

int64_t qJsonValueCreateArray(int64_t arrPtr) {
    QJsonArray* arr = reinterpret_cast<QJsonArray*>(arrPtr);
    if (arr) return jsonHeapNew(new QJsonValue(*arr));
    return jsonHeapNew(new QJsonValue(QJsonValue::Null));
}

int64_t qJsonValueCreateObject(int64_t objPtr) {
    QJsonObject* obj = reinterpret_cast<QJsonObject*>(objPtr);
    if (obj) return jsonHeapNew(new QJsonValue(*obj));
    return jsonHeapNew(new QJsonValue(QJsonValue::Null));
}

void qJsonValueDelete(int64_t ptr) {
    if (ptr) g_jsonHeapLive.fetch_sub(1, std::memory_order_relaxed);
    cjqt6SafeDelete(reinterpret_cast<QJsonValue*>(ptr));
}

int32_t qJsonValueType(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? static_cast<int32_t>(val->type()) : 6;
}

const char* qJsonValueToString(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    if (val && val->isString()) {
        return cjqt6::dupUtf8(val->toString());
    }
    return cjqt6::emptyString();
}

int64_t qJsonValueToInt(int64_t ptr, int64_t defaultVal) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? static_cast<int64_t>(val->toInt(static_cast<qint64>(defaultVal))) : defaultVal;
}

double qJsonValueToDouble(int64_t ptr, double defaultVal) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->toDouble(defaultVal) : defaultVal;
}

bool qJsonValueToBool(int64_t ptr, bool defaultVal) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->toBool(defaultVal) : defaultVal;
}

int64_t qJsonValueToObject(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    if (val && val->isObject()) {
        return jsonHeapNew(new QJsonObject(val->toObject()));
    }
    return 0;
}

int64_t qJsonValueToArray(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    if (val && val->isArray()) {
        return jsonHeapNew(new QJsonArray(val->toArray()));
    }
    return 0;
}

bool qJsonValueIsNull(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->isNull() : true;
}

bool qJsonValueIsString(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->isString() : false;
}

bool qJsonValueIsArray(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->isArray() : false;
}

bool qJsonValueIsObject(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->isObject() : false;
}

bool qJsonValueIsBool(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->isBool() : false;
}

bool qJsonValueIsDouble(int64_t ptr) {
    QJsonValue* val = reinterpret_cast<QJsonValue*>(ptr);
    return val ? val->isDouble() : false;
}

// ============================================================
// 测试用定量探针（G8）
// ============================================================

/// 当前存活（已 new 未 delete）的 JSON 堆对象数；正常遍历/release 后应回到基线
int64_t qJsonHeapLiveCount() {
    return g_jsonHeapLive.load(std::memory_order_relaxed);
}

} // extern "C"
