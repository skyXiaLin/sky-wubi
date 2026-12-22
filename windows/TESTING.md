# Windows 1.2.6 构建与验证

固定底座为官方 Weasel 0.18.0（内含 librime 1.18.0 和 Lua），未经修改的上游安装器 SHA-256：`f2eebdc008df4516a3392fb581885974a1af4a66aef8609bbdc9f7910b9943a8`。对应源码随发布提供，来源见 `vendor/SOURCES.txt`。

## 构建

需要 Python 3、Bash、curl、NSIS 3.12（含 ExecShellWait）。在仓库根目录运行：

```sh
bash windows/scripts/build.sh
```

输出 `windows/dist/sky-wubi-windows-1.2.6-setup.exe`。构建时验证官方安装器校验值，普通用户安装无需联网。Mac 可以交叉生成 Windows EXE；Windows Git Bash 构建时将 NSIS 路径转为原生路径，避免文件路径解析失败。每次清理并重建专用 `windows/stage`，防止旧资源残留。

## 实现

- 公共词组生成器与 Mac 共用，289 个现代词组、67 组拼音搭配及原有补充词随包。
- 三种方案在中文状态按 Ctrl+反引号或 F4 选择。Rime 保存方案选择；学习工具只替换 `sky_learning.yaml`，不改变方案 ID 和列表，保持当前模式。
- Lua 过滤器只在原有翻译结果为空时提供三键真实前缀、其次一次编辑距离建议。纯拼音不装载此过滤器。建议使用非词典候选类型，不按错误编码学习。
- 使用原生小狼毫界面，编码在字词旁，与 Mac 候选组件布局不同。

## 验证

本地 Windows 方案使用 macOS librime 1.17.0 + Lua 实际执行 54 项引擎测试通过，另含 289 个公共词组的 578 次候选检查。覆盖三模式、拼音整句、整句备选、现代词、真实前缀／错码建议、保留有效混输排序、默认不创建学习库、稳定三方案及学习配置开关。

Windows 原生安装、DLL 测试及对应运行链接见仓库根目录 [RELEASE-1.2.6.md](../RELEASE-1.2.6.md)。自动化在一次性 Windows Server 2022 x64 runner 构建、静默安装完整离线套件、检查注册表和部署文件，再运行原生 Rime DLL 测试。不读取真实用户词库。

本机复现（需要 Mac 引擎依赖已准备）：

```sh
clang++ -std=c++17 -O2 windows/tests/engine_smoke.cpp -o windows/dist/engine-smoke-macos
# 参数依次为动态库、公开 stage/data、全新临时用户目录、Mac Lua 插件
windows/dist/engine-smoke-macos macos/Vendor/dist/lib/librime.1.dylib windows/stage/data /tmp/sky-wubi-isolated-test macos/Vendor/dist/lib/rime-plugins/librime-lua.dylib
```

请使用全新临时目录，不要使用个人 Rime 目录。CI 仅允许在没有旧 Weasel 的一次性测试机上静默安装；已有 Weasel 时拒绝静默接管。普通用户通过交互向导安装并明确同意路径变更；较旧底座会提示安装／升级内置官方版。

仍需真实用户环境验收 Windows 8.1/10/11 的 x86/x64、DPI、多屏、记事本／Office／浏览器及跨应用交互。Windows 7/8、ARM64 不在套件范围内，不能将 Server runner 的结果当作全部系统的实机兼容证明。
