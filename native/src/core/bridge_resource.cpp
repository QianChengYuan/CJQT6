/**
 * @file bridge_resource.cpp
 * @brief Qt 资源系统桥接 - 运行时注册/注销 .rcc 资源包（缺口 G12）
 *
 * 背景：仓库此前没有任何 .qrc / .rcc 编入链路，`qrc:/...` 路径在运行时
 * 无处可寻 —— 随程序分发的 QML、图标、样式表、翻译只能以松散文件形式
 * 放在磁盘上，靠"绝对路径 + 工作目录约定"加载（既有示例均如此）。
 *
 * 本文件把 Qt 的 QResource::registerResource / unregisterResource 暴露给
 * 仓颉侧：程序启动时注册随程序分发的 .rcc 包，之后即可用 `:/xxx` 路径
 * 访问包内资源，例如：
 *     engine.loadUrl("qrc:/qml/Settings.qml")
 *     quickWidget.setSourceUrl("qrc:/qml/Settings.qml")
 *
 * 资源包由 Qt 自带的 rcc 工具生成（示例见 src/test/resource_pack_test.cj 注释）：
 *     rcc --binary -o app.rcc app.qrc
 *
 * 说明：Qt 的资源系统是**进程级全局**的，注册/注销成对使用；同一文件重复
 * 注册时 Qt 内部引用计数递增，因此仓颉侧 ResourcePack 只需保证成对调用。
 */

#include <QResource>
#include <QFile>
#include <QString>

extern "C" {

/// 注册资源包；成功返回 true（文件不存在或格式非法返回 false）
bool qResourceRegister(const char* rccPath) {
    if (!rccPath) return false;
    return QResource::registerResource(QString::fromUtf8(rccPath));
}

/// 注销资源包；成功返回 true（未注册过返回 false）
bool qResourceUnregister(const char* rccPath) {
    if (!rccPath) return false;
    return QResource::unregisterResource(QString::fromUtf8(rccPath));
}

/// 资源是否存在；path 形如 ":/qml/Settings.qml"
/// 已注册 .rcc 包内的条目、以及磁盘上的真实路径均为 true
bool qResourceExists(const char* path) {
    if (!path) return false;
    return QFile::exists(QString::fromUtf8(path));
}

} // extern "C"
