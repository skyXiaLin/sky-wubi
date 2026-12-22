# sky五笔 1.2.6 双平台发布

本版汇总现代词库、拼音整句连打和纯五笔／纯拼音／混合输入三种模式，同时提供 Mac PKG 和 Windows EXE 完整离线安装器。

- 289 个公共现代词组、67 组拼音口语搭配；保留已有条目和词频。
- 拼音整句连打、最多 3 个完整句子备选、分段选词和一次提交。
- 三种输入模式：Mac 输入法菜单选择，Windows 中文状态 Ctrl+反引号／F4 选择；自动记住选择。
- 五笔无正常候选时，真实三键前缀优先，再尝试一次编辑距离建议；纯拼音关闭五笔猜测。
- 默认不学习，自愿开启后可学习词频、整句排序和最长 10 字五笔组词；学习开关独立，不删除既有词库。
- Windows 升级官方 Weasel 0.18.0（librime 1.18.0 + Lua），修复原生 Windows 下 NSIS 路径问题；增加原生 DLL 回归与完整安装验证流程。

## 安装文件

- `sky-wubi-1.2.6-macos-universal.pkg`：macOS 13+，Apple Silicon / Intel。
- `sky-wubi-1.2.6-macos-manual-install.zip`：Mac 免管理员手动安装。
- `sky-wubi-1.2.6-windows-setup.exe`：Windows 8.1/10/11，Intel/AMD x86/x64；内含官方底座和词库，安装无需联网。
- `sky-wubi-1.2.6-source.zip`、`sky-wubi-1.2.6-dictionaries.zip`、`weasel-0.18.0-source.tar.gz`：项目源码、公开词库及对应上游源码。
- `SHA256SUMS.txt`：发布附件校验值。

Mac 安装前切换到 ABC，覆盖安装后退出登录并重新登录。Windows 双击 EXE，按向导安装／升级底座及部署；完成后手动注销重登，再选择“小狼毫 / Weasel”。两平台保留各自原生界面，Windows 编码位于字词旁。

## 验证记录

- Mac：最终 1.2.6 安装包共 206 项通过（引擎 68、整句 28、模式 24、模拟客户端 60、面板 26），另含 578 次公共现代词和 67 次拼音搭配检查。Universal 编译、图标检查和 codesign 深度严格验证通过。
- Windows 方案：macOS librime + Lua 的 54 项跨平台引擎测试通过，含 578 次现代词候选检查；本地 NSIS EXE 构建成功。
- Windows 原生验证：[GitHub Actions 运行 50964166485](https://github.com/skyXiaLin/sky-wubi/actions/runs/50964166485) 全部通过。在 Windows Server 2022 x64 上构建并安装完整离线 EXE，检查注册表、三个方案和编译词库，再使用已安装的 librime 1.18.0 DLL 执行 54 项原生测试，含 578 次公共词组候选检查。
- 原生测试修复了 NSIS 文件路径、底座安装返回值误判、静默错误提示框和快速切换学习配置的缓存失效问题。只重建本应用的编译方案配置，保留词典二进制和个人学习库。
- Python 词库生成器 3 项测试、脚本语法、`git diff --check` 检查通过。

## 范围与许可

尚未完成所有 Windows 客户端系统、x86、DPI、应用以及升级场景的实机验收；复杂同音句仍可能需手动选词。包未做商业签名／Apple 公证，请核对来源和校验值。保留系统输入法备用。

仓库和安装附件仅含公共词组与源码，不含个人词库、输入记录或偏好。Mac 安装标识、Windows 独立数据目录及原有学习库名称保持兼容。原创代码和补充词为 MIT；基础词库、Rime、Lua、Weasel 等保留各自许可。Windows 上游安装器保持原样，对应 Weasel 源码归档随本次发布提供。
