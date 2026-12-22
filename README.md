# sky五笔 1.2.6

离线 **86 五笔／拼音输入法**，提供 Mac 和 Windows 可直接安装的版本，基础词库、公共新词和引擎均在安装包内。

## 下载与安装

| 系统 | 直接安装 | 使用说明 |
| --- | --- | --- |
| macOS 13+，Apple Silicon / Intel | [Mac PKG](https://github.com/skyXiaLin/sky-wubi/releases/download/v1.2.6/sky-wubi-1.2.6-macos-universal.pkg) | [Mac 说明](macos/README.md) |
| Windows 8.1/10/11，Intel/AMD x86/x64 | [Windows EXE](https://github.com/skyXiaLin/sky-wubi/releases/download/v1.2.6/sky-wubi-1.2.6-windows-setup.exe) | [Windows 说明](windows/README.txt) |

[完整发布页、校验值及源码](https://github.com/skyXiaLin/sky-wubi/releases/tag/v1.2.6)。安装后保存工作，手动退出登录并重新登录。Windows 系统输入源名称为“小狼毫 / Weasel”，方案名称为 sky五笔。包未做商业签名／公证，请核对来源和 SHA-256。

## 本次更新

- 三种可选模式：**纯五笔、纯拼音、混合输入**。Mac 从输入法菜单选择；Windows 在中文状态按 **Ctrl+` 或 F4** 打开方案菜单，选择会记住。
- 补充 289 个公共现代词组和 67 组口语搭配，覆盖人工智能、短视频、办公营销、社会生活及连接短语。
- 拼音连续输入整句，按空格一次上屏；歧义时最多提供 3 个整句备选，也可先分段选词。例如 `woxiangshiyixiapinyinlianda` → 我想试一下拼音连打。
- 没有正常五笔／拼音候选时，先提供真实三键前缀补全，再尝试一次编辑距离的五笔建议，最多 7 项；纯拼音不启用五笔猜测。`tht` 补全“怎么”（`thtc`）。
- 默认不学习；自愿开启后支持本机词频学习及最长 10 字的五笔组词。开关不改变所选输入模式，不删除个人词库。
- Windows 底座升级到官方 Weasel 0.18.0（内含 librime 1.18.0 与 Lua）；Mac 使用原生 InputMethodKit + librime 1.17.0。

两平台保留各自原生候选窗口。Mac 编码在字词下方，Windows 编码在字词旁；复杂同音句仍可能需要人工选词，不含云端纠错或自动热词下载。Windows 7/8、Windows ARM64 不在套件范围内，兼容目标不等于所有系统和应用均已实机验证。

## 验证与源码

[1.2.6 发布与验证记录](RELEASE-1.2.6.md)。历史 Mac 变更见 [1.2.3](macos/UPDATE-1.2.3.md)、[1.2.4](macos/UPDATE-1.2.4.md)、[1.2.5](macos/UPDATE-1.2.5.md)。

```text
macos/              原生前端、固定引擎归档、构建与回归
windows/            Weasel 方案、离线 EXE 安装器、原生 DLL 测试
shared/dictionaries 同源基础词库、公共词组、构建生成器
shared/licenses     第三方许可
```

Mac 构建：`cd macos && bash scripts/build.sh`。Windows 构建：在仓库根目录 `bash windows/scripts/build.sh`，需要 Python 3、Bash、curl 和 NSIS 3.12。Windows 自动测试见 [.github/workflows/windows.yml](.github/workflows/windows.yml)。普通用户安装不需要这些开发工具。

默认不学习；启用前会提示，敏感词也可能被记录。Windows 数据在 `%APPDATA%\SkyWubi`，Mac 数据在 `~/Library/Application Support/QingWubi`。仓库和安装包不含个人学习数据，请勿公开这些用户目录或输入日志。

原创前端、配置和补充词为 [MIT](LICENSE)；Rime、Weasel、基础词典及依赖保留各自许可。Windows 发布附对应 Weasel 上游源码归档。离线设计不等于独立安全审计。
