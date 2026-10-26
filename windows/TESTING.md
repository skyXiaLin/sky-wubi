# Windows 构建与验证

版本：0.1.0。底座固定为官方 Weasel 0.17.4，构建脚本核对其 SHA-256，安装时不需要网络。安装器包装层为 32 位 Unicode NSIS，可在 x86/x64 Windows 上运行，底座按系统选择架构。

## 构建

需要 Bash、curl、NSIS 3.12（含 ExecShellWait）。Windows 可使用 Git Bash；macOS 可安装 NSIS 交叉生成 EXE。仓库已有 Windows ICO，不需要 Swift；更换 Logo 时可在 Mac 用 `windows/scripts/make_icon.swift` 转换。

从仓库根目录运行：

```sh
bash windows/scripts/build.sh
```

输出 `windows/dist/sky-wubi-windows-0.1.0-setup.exe`。首次构建下载固定版本官方安装器；普通用户安装不会下载组件。`windows/vendor` 的安装器缓存不提交 Git。

## 自动测试边界

`.github/workflows/windows.yml` 在一次性 Windows Server 2022 x64 runner 构建并静默安装，检查部署、独立路径、自动更新关闭，再调用原生 Rime DLL 测试五笔、拼音、词组、翻页、编码提示、Shift、默认不学习。

测试不读取真实用户词库，不代表 Windows 8.1/10/11 实机与每种应用端到端均已通过。`/S` 仅允许没有既有 Weasel 的一次性测试机，已有 Rime 时拒绝静默接管。正常用户应使用交互向导。

## 发布前/试用验收清单

- 在 Windows 8.1 x86、Windows 10 x86/x64、Windows 11 x64 的 Intel/AMD 实机分别安装、注销重登、打字。
- 记事本、浏览器、Office 中检查候选位置、DPI 100/150/200%、多屏、深浅色。
- 轻按左右 Shift 切中英文；Shift+字母/快捷键不误切；输入中按 Shift 提交原编码。
- 开启学习需确认，关闭不删除既有学习数据；重新部署后生效。
- 已有 Rime 的机器保留原目录，恢复操作能找回原方案。
- 卸载套件保留原 Rime、小狼毫底座及所有个人数据。
- 取消底座安装、拒绝 UAC、磁盘不足或部署失败应报错，不能宣告成功。

目前未完成上述全部实机验收，不能宣传为已经兼容所有系统。Windows 7/8、ARM64 未纳入本套件范围。Windows 版没有 Mac 专属候选框和近似错码建议。

2026-10-26 验证记录：本地 NSIS 打包及 EXE 归档完整性检查通过；Windows 配置使用 macOS Rime 1.17.0 引擎运行 21 项自动测试通过。目录整理后 Mac 版重新构建及 53+32+25 项回归通过。Windows 原生安装流程尚未执行：GitHub 在调度阶段返回 HTTP 422，明确表示此用户的 Actions 已被禁用；仓库 Actions 开关与工作流本身均处于启用状态。不能将这些本地测试当作 Windows 安装验证。
