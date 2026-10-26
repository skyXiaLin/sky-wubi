# sky五笔

本地离线的 **86 五笔＋拼音混输**。基础词库随安装包提供，不含个人学习数据。

| 平台 | 实现与目标 | 说明 |
| --- | --- | --- |
| macOS 1.2.1 | 原生 InputMethodKit + Rime，Universal（Apple Silicon / Intel） | [Mac 安装说明](macos/README.md) · [Mac 发布](https://github.com/skyXiaLin/sky-wubi/releases/tag/v1.2.1) |
| Windows 0.1.0 | 官方小狼毫 0.17.4 + sky五笔方案；目标 Windows 8.1/10/11，Intel/AMD x86/x64 | [安装说明](windows/README.txt) · [测试与构建](windows/TESTING.md) |

Windows 与 Mac 共享基础词库，但不是完全一致的原生界面：Windows 系统入口保留“小狼毫”，编码显示在字旁，尚无 Mac 的近似错码建议。兼容目标不等于所有系统/应用均已实机验证。Windows 7/8、Windows ARM64 暂不支持。

## 下载

在 [Releases](https://github.com/skyXiaLin/sky-wubi/releases) 按平台选择：Mac 下载 `.pkg`，Windows 下载 `sky-wubi-windows-0.1.0-setup.exe`。安装包内含基础词库，无需单独下载。安装包未做商业代码签名，请核对来源和校验值，不要关闭系统安全保护。Windows 原生安装验收尚未完成，详见测试记录。

## 源码目录

```text
macos/              Mac 原生前端、构建脚本、回归测试
windows/            Windows 方案、主题、离线安装器、测试
shared/dictionaries 同源基础五笔/拼音词典
shared/branding     共用 Logo 与 Windows ICO
shared/licenses     第三方许可
```

Mac 固定词库归档保留在 `macos/Vendor`，Windows 使用同一版本的原始词典。macOS 版本号、安装标识及已有数据路径未改变。

默认不学习；启用需确认，敏感词也可能被记录。Windows 数据在 `%APPDATA%\SkyWubi`，Mac 在 `~/Library/Application Support/QingWubi`。请勿上传个人词库或敏感日志。

原创代码/配置 [MIT](LICENSE)，底座与词库保留各自许可。Windows 含 GPL-3.0 的官方安装器，见 [第三方声明](windows/NOTICE.txt)。离线设计不等于独立安全审计，无法保护已感染的系统。
