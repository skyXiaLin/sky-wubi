# sky五笔 1.2.6

1.2.6 汇总现代词库、拼音整句连打和纯五笔／纯拼音／混合输入三种模式，并与 Windows 同期发布。[直接下载 Mac PKG](https://github.com/skyXiaLin/sky-wubi/releases/download/v1.2.6/sky-wubi-1.2.6-macos-universal.pkg)，[完整发布和验证记录](../RELEASE-1.2.6.md)。

macOS 原生、离线的 **86 五笔＋拼音混输**输入法，基于 InputMethodKit 和 Rime 引擎。

![sky五笔候选框](Resources/candidate-preview.png)

## 下载和安装

到 [Releases](https://github.com/skyXiaLin/sky-wubi/releases) 下载 **sky-wubi-1.2.6-macos-universal.pkg**。它已经包含五笔、拼音词库及引擎，普通用户不需要下载源码、安装 Rime 或另装词库，也不需要联网部署。

1. 下载 PKG，双击运行安装器，按提示安装。管理员密码只在 macOS 系统对话框中输入。
2. 保存正在编辑的文件，退出登录并重新登录 Mac。
3. 打开「系统设置 → 键盘 → 文本输入 → 编辑 → ＋」，在中文输入法中添加「sky五笔」。具体名称和位置可能因 macOS 版本而异。
4. 在右上角输入法菜单选择「sky五笔」，先在无敏感内容的文本中试用。

安装后的文件名仍为 `/Library/Input Methods/清五笔.app`，这是为兼容旧版本保留的内部名称；界面显示 sky五笔。旧版使用同一安装包覆盖升级，不必先删词库。安装后请重新登录刷新图标和进程。

不具备管理员权限时，可下载 `sky-wubi-1.2.6-macos-manual-install.zip`，解压后将「清五笔.app」放入自己的 `~/Library/Input Methods/`。**系统级和用户级安装二选一**，不要保留两份。随后重新登录并添加输入源。

### 安全提示与测试范围

- 这是个人开源测试项目，不承诺与成熟商业输入法具有同等稳定性。
- 安装包未经 Apple Developer ID 签名或公证，应用仅本地 ad-hoc 签名。macOS 可能阻止运行；请核对发布来源与 SHA-256，仅在理解风险后按系统正常提示确认。不要关闭系统安全保护来安装。
- Universal 二进制含 arm64 和 x86_64，构建最低目标 macOS 13。实际开发测试环境为 Apple Silicon / macOS 26.4.1；未完成 Intel 及所有系统版本、应用的兼容验证。
- 1.2.1 针对菜单 Logo 显示成黑白方块调整了 TIFF 格式与模板配置；离线资源检查通过，重新登录后的实际系统菜单效果尚待确认。
- 当前 1.2.6 自动测试结果见 [验证记录](../RELEASE-1.2.6.md)。模拟测试不等同于跨应用端到端测试，也不是独立安全审计。

## 怎么用

- 右上角输入法菜单可选纯五笔、纯拼音、混合输入。纯五笔仅提供五笔候选；纯拼音支持完整拼音和整句；混合输入同时接受两者，五笔优先。选择会保存在本机。
- 默认的混合模式输入五笔编码或完整拼音；支持词组。例如 `wqiy` → 你，`nihao` → 你好，`lvse` → 绿色。
- 轻按 Shift 切换中英文；Shift 组合快捷键不触发切换。
- 空格选择当前候选，数字 1～7 选词，−／＝ 翻页，Esc 取消，回车保留原始编码。
- 候选横排，编码在对应字词下方；完整提示可悬停查看。
- 完全没有正常候选时，3～5 位错码可提供一次编辑距离的近似五笔建议；明确选词后才上屏，不自动替换。并非所有错码都有建议。
- 不支持把五笔和拼音任意拼进同一个未上屏串；不含云词库、双拼或长句纠错。

## 词库与隐私

**基础词库已内置。** Releases 另外提供 `sky-wubi-1.2.6-dictionaries.zip`，供查看或修改原始码表，不是安装必需品。

- 基础五笔来源：[rime-wubi](https://github.com/rime/rime-wubi/tree/152a0d3f3efe40cae216d1e3b338242446848d07)，LGPL-3.0。
- 基础拼音来源：[rime-pinyin-simp](https://github.com/rime/rime-pinyin-simp/tree/0c6861ef7420ee780270ca6d993d18d4101049d0)，Apache-2.0。
- 默认关闭本地学习；在输入法菜单阅读提示并确认后可启用。学习内容可能包含敏感词，只保存在本机。
- 本仓库、安装包和发布附件均不包含开发者的个人学习词库、用户偏好或输入记录。
- 应用没有云候选、遥测、广告、自动更新、剪贴板读取或全局键盘钩子。离线设计不等于操作系统强制断网，不保证已感染的电脑安全；密码输入请使用系统英文输入法。

本地数据目录为 `~/Library/Application Support/QingWubi`，请勿把它上传到公开仓库。不要在 Issue 中贴敏感词、密码或包含私人内容的日志。

## 源码构建

需要 Python 3、Mac 和 Apple Command Line Tools（clang、Swift、macOS SDK），以及系统自带的 pkgbuild、codesign、iconutil。仓库包含固定版本上游归档，无需 Homebrew 或构建时下载依赖。

```sh
git clone https://github.com/skyXiaLin/sky-wubi.git
cd sky-wubi/macos
bash scripts/build.sh
```

脚本先核对 `Vendor/SHA256SUMS.txt`，再解压引擎及词库到忽略目录，构建通用二进制并生成 `dist/` 安装包。它不会安装、注册或切换系统输入法，也不会读取个人学习库。

目录：`Sources/` 原生前端；`Resources/Rime/` 混输方案；`Resources/Licenses/` 许可证；`Vendor/` 固定版本上游归档；`scripts/` 构建工具；`tests/` 回归测试；`Design/Logo/` AI 辅助生成的 Logo 原稿和提示词。`build/`、`dist/`、个人数据不纳入源码仓库。

修改词典：先运行 `bash scripts/prepare_vendor.sh`，再编辑解压出的 `Vendor/rime-wubi-.../wubi86.dict.yaml` 或 `Vendor/rime-pinyin-simp-.../pinyin_simp.dict.yaml`，保留原署名、许可证及修改说明，然后重新构建。原始词典和编译数据都会打进应用。

修改使用说明后，执行：

```sh
mkdir -p build/swift-cache
swift -module-cache-path build/swift-cache scripts/render_guide.swift "$PWD"
```

测试时使用构建日志 `APP=` 给出的应用路径：

```sh
bash tests/run_tests.sh '/实际构建路径/清五笔.app/Contents/Resources/Rime'
```

测试使用独立临时词库，引擎测试禁止网络。某些上层沙盒不允许嵌套 sandbox-exec，需要在允许运行本地测试的环境执行，不能通过删除离线限制来冒充通过。

## 许可证与反馈

原创前端和配置沿用 [MIT](../LICENSE)；第三方组件和词库保留各自许可。详见 [第三方声明](Resources/Licenses/THIRD-PARTY.txt)。`Vendor/librime-source.tar.gz` 为对应引擎源码归档，重新构建引擎时还需按其上游文档获取相应依赖。

欢迎提交 Issue，说明 macOS 版本、芯片、出问题的应用以及不含敏感信息的复现步骤。安装包按现状提供，请保留系统输入法作为备用。

新增拼音词可编辑 `Resources/Rime/sky_pinyin_extra.dict.yaml`，使用 Tab 分列“词条、空格分音节拼音、词频”，然后重新构建。Vendor 上游词典不变，构建副本导入附表，沿用 `pinyin_simp` 学习库。

公共词组维护在 `../shared/dictionaries/modern_phrases.tsv`，Tab 分列词条和逐字拼音。构建时按原始 86 码表自动生成四码，仅追加缺失条目；五笔权重 3000000、拼音权重 600，不改已有条目的词频。`sky_phrase_codes.tsv` 随应用提供词组编码对照表。修改后运行 `python3 ../shared/dictionaries/test_stage_dictionaries.py`、重新构建并执行引擎回归；整个过程不读取个人学习库。

拼音连打直接输入整句完整拼音，例如 `woxiangshiyixiapinyinlianda` → 我想试一下拼音连打。空格选择当前整句；同音歧义时最多提供 3 个整句备选，数字键选句。也可以先选句首短语，再选后面的词句，不必清空重打。回车输出原始拼音，Esc 取消。标准全拼和单引号分音节均可；不含自动拼写纠错或拼音首字母简拼，复杂同音句仍可能需要人工选词。公共口语搭配维护在 `../shared/dictionaries/pinyin_phrases.tsv`，不会替换个人输入，也不会自动开启学习。

切换模式时会先按旧模式提交正在输入的正常候选；若显示的是五笔“补全／近似”猜测，则保留原始编码。纯拼音关闭五笔补全和错码建议。切换输入模式不会自动启用或关闭本地学习，Shift 仍只切换中英文；回到中文时保持所选模式。模式偏好保存在应用的 `InputMode` 设置中，不包含输入内容。
