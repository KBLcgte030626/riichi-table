# 发布到 GitHub 与 CurseForge（含 1.0.6；当前版本 1.1.16）

本指南针对当前项目结构编写。仓库里已准备好：

- `.gitignore`：忽略本地依赖 `tools/_pydeps/`、`dist/`、`.release/`、生成的 `preview/out/`、日志与环境文件。
- `.pkgmeta`：[BigWigsMods/packager](https://github.com/BigWigsMods/packager) 配置，把 `RiichiTable/` 正确打成顶层为 `RiichiTable/` 的发布包（包含 LICENSE、NOTICE 和自动生成的 CHANGELOG）。
- `.github/workflows/ci.yml`：push / PR 时在 Ubuntu 装 Lua 5.4，跑完整测试并生成安装包 artifact。
- `.github/workflows/release.yml`：推送 `v*` 标签时跑测试、检查标签与版本一致，再用 packager 创建 GitHub Release；配置好 CurseForge 后**同一个 zip** 也会自动上传。
- `docs/README.public.md`：公开仓库用的 README 草稿（替换当前个人开发记录）。
- `docs/CURSEFORGE.md`：CurseForge 英文名称 / 简介 / 详细说明 / 更新日志模板。
- `docs/curseforge-logo.png`：512×512 项目头像（由本项目原创图标样式重新绘制）。

> 我没有你的 GitHub / CurseForge 账号，不能替你点击公开发布或上传。确认下面第 0 节后，其余基本是复制命令和网页点击。

---

## 0. 发布前必须确认

### 0.1 素材再分发权利（最重要）

`RiichiTable/Media/tiles.tga`、`table_preview.tga`、`riichi_*.tga` 来自你提供的「麻将插件」目录，另有派生的赤五素材；`NOTICE.md` 已说明它们**不在 MIT 许可内**，原素材也没有附带许可证。

在把仓库设为 Public 或上传 CurseForge 前，请确认：

- 这些牌面 / 牌桌 / 立直棒是你自己拥有版权，或原作者明确允许再分发和修改（最好保留书面许可）。
- 如果来自别的插件 / 商业游戏且无授权：先换成原创或可商用素材，再公开发布；否则可能被下架或收到 DMCA 投诉。替换方法：替换 `art-source/user/` 后重新跑素材脚本。
- 若暂时不能公开素材，也可先只公开代码（仓库不含 `art-source/` 和含用户图的 `RiichiTable/Media/`），确认权利后再发可安装包。

### 0.2 公开 README 与个人信息

当前根目录 `README.md` 是本地开发 / 调试记录，含 `<本地游戏目录>\...` 个人路径、部署历程和测试流水账。公开前建议：

```bash
cp docs/README.public.md README.md
```

然后替换里面的 `<你的GitHub用户名>`、`<CurseForge项目链接>` 等占位符；详细开发记录可另存到 `docs/DEVELOPMENT.md`（不必须）。

### 0.3 如实描述状态

1.0.6 已通过离线规则 / 模拟网络 / 模拟 WoW 界面测试，但**尚未在运行中的无限服客户端内实测**；预览图也是模拟界面离线渲染图，**不是游戏截图**。`docs/CURSEFORGE.md` 和 `docs/README.public.md` 已按真实状态撰写，请不要改成「已线上实测」。

CurseForge 要求**项目名称和介绍使用英文**；中文可出现在截图或附加说明里。`docs/CURSEFORGE.md` 已准备英文版。

---

## 1. 发布到 GitHub

### 1.1 创建远程仓库

1. 登录 <https://github.com>，注册 / 登录账号。
2. 右上角 **+ → New repository**。
3. 填写：
   - **Repository name**：例如 `riichi-table`（或 `riichi-table-wow`）。
   - **Description**：`A full four-player Japanese riichi mahjong addon for World of Warcraft (WoW Forever 1.60.1).`
   - 选择 **Public**。
   - 不要勾选 Add README / .gitignore / license（本地已经准备好）。
4. 点 **Create repository**，复制仓库地址，例如 `https://github.com/<你的GitHub用户名>/riichi-table.git`。

### 1.2 初始化本地 Git 并首次推送

在 WSL 里进入你的项目目录：

```bash
cd /path/to/riichi-table

# 1) 换成公开版 README（先改好占位链接，或 push 后再改）
cp docs/README.public.md README.md

# 2) 初始化仓库（只需一次）
git init -b main
git config user.name "你的名字或GitHub用户名"
git config user.email "你的邮箱（可用GitHub noreply地址）"

# 3) 检查将提交的文件：不要包含 token、.env、tools/_pydeps、dist
git add .
git status --short
# 确认没有敏感文件；art-source/ 是否公开按 0.1 已确认权利

git commit -m "Release Riichi Table 1.0.6"
git remote add origin 'https://github.com/<你的GitHub用户名>/riichi-table.git'
git push -u origin main
```

- GitHub 不接受账号密码推送：若认证失败，用 **Personal Access Token**（GitHub → Settings → Developer settings → Personal access tokens，带 repo 权限）、SSH key、GitHub CLI 或 GitHub Desktop；也可在网页用 **upload files** 拖拽上传，但命令行更完整。
- 首次 push 后打开仓库 **Actions**，应看到 `CI` 工作流自动运行（Ubuntu 上跑全部测试并打包）。失败就点进日志看原因，把日志发来可继续修。
- 若 Actions 提示 `Resource not accessible by integration`：去 **Settings → Actions → General → Workflow permissions** 选 **Read and write permissions**。`release.yml` 已声明 `contents: write`。

### 1.3 打标签自动发布第一版

发布由 **Git 标签**触发，不要在网页上手动建 Release：

```bash
# 标签版本必须同时等于：
#   RiichiTable/Core/Constants.lua 的 NS.VERSION
#   RiichiTable/RiichiTable.toc 的 ## Version:
git tag -a v1.0.6 -m "Riichi Table 1.0.6"
git push origin v1.0.6
```

推送后 `.github/workflows/release.yml` 会：

1. 再跑一遍完整 CI（`test` job）。
2. 检查标签 `v1.0.6` 与源码 / TOC 的 `1.0.6` 一致。
3. 调用 `BigWigsMods/packager@v2.7.0`（已锁定到提交 SHA）：
   - 按 `.pkgmeta` 构建 `RiichiTable-v1.0.6.zip`（顶层文件夹 `RiichiTable/`，内含 `RiichiTable.toc`、Lua、Media、`LICENSE`、`NOTICE.md`、`CHANGELOG.md`（现由仓库根目录的英文更新日志提供））；
   - 用内置 `GITHUB_TOKEN` 创建 GitHub **Release**（标签 v1.0.6）并附带 zip；
   - 若 TOC 中有 `## X-Curse-Project-ID` **且** GitHub 配了 `CURSEFORGE_API_TOKEN`，还会把同一个 zip 上传到 CurseForge。

未配 CurseForge 也可以先做这一步：packager 检测不到 CurseForge 配置时只发布 GitHub Release。

完成后在仓库 **Releases** 页面可看到 `v1.0.6` 和 zip；下载地址形如 `https://github.com/<你的GitHub用户名>/riichi-table/releases/latest`。把它填进 README。

> 以后更新版本：改代码 / README，**同时**把 `Constants.lua` 的 `VERSION` 与 `RiichiTable.toc` 的 `## Version:` 改成新版本号（如 `1.0.7`），提交并 push 到 main；再 `git tag -a v1.0.7 -m "Riichi Table 1.0.7"`、`git push origin v1.0.7`。标签与版本不一致时 workflow 会失败，这是故意防错版。

### 1.4 仓库页面设置（推荐）

- 右侧 **About** 齿轮：填英文简介、网址（CurseForge 链接）、Topics：`world-of-warcraft`、`wow-addon`、`riichi-mahjong`、`japanese-mahjong`、`lua`、`wow-forever`。
- **Settings → Code security**：可开启 secret scanning / Dependabot（对纯 Lua 作用有限）。
- Release 说明由 packager 按提交记录自动生成；第一版可在发布后手动 **Edit release** 补充中文更新说明。
- 首次 push 后建议在 GitHub 网页确认没有 `dist/`、`.release/`、`tools/_pydeps/`、token 等文件。

---

## 2. 发布到 CurseForge

流程：**创建项目 → 首次上传文件并等待审核 → 后续通过 API 自动上传**。可以先做 GitHub Release，再直接把同一个 zip 上传到 CurseForge。

### 2.1 创建 CurseForge 项目

1. 打开 <https://authors.curseforge.com>，用 CurseForge / Overwolf 账号登录（没有就注册）。
2. 进入 **Projects → Create Project**（或直接打开 <https://authors.curseforge.com/#/projects/create/choose-game>）。
3. 游戏选 **World of Warcraft**，项目类型选 **Addons**。
4. 按页面填写（**全部用英文**，完整文案见 `docs/CURSEFORGE.md`）：
   - **Name**：`Riichi Table`（被占用可加后缀，如 `Riichi Table: Forever Mahjong`；不要改 TOC 标题和文件夹名）。
   - **Summary**：英文一句话简介。
   - **Description**：把 `docs/CURSEFORGE.md` 的 “Project Description” 整段复制过去。
   - **Project License**：可选 MIT（但代码 MIT、素材 / 字体非 MIT），或选 **Custom License** 写明 `LICENSE` 与 `NOTICE.md`；务必保留素材 / 字体说明，不要声称素材是 MIT。
   - **Main category / Additional categories**：选 `Addons` 下最贴近的（如 Mini-Games / Miscellaneous，以页面实际选项为准）。
   - **Logo**：上传 `docs/curseforge-logo.png`（512×512）。
   - **Screenshots / Additional Images**：建议依次上传 `docs/preview-table.png`、`preview-action-dock.png`、`preview-claim-compact.png`、`preview-privacy-claim.png`、`preview-help.png`，图片说明注明 “Simulated UI render (not an in-game screenshot)”。
5. 提交项目（随后状态为待审核 / 需要至少一个文件）。

**记下项目的数字 Project ID**（项目设置或页面 URL 里的数字，例如 `1234567`），自动上传要用。

### 2.2 首次上传文件（手动，必需）

1. 从 GitHub Releases 下载 `RiichiTable-v1.0.6.zip`。
2. 在 CurseForge 作者控制台进入项目 **Files** → **Upload File**，选择该 zip（必须是真正 .zip，小于 2GB）。
3. 填写：
   - **Display Name**：`1.0.6` 或 `v1.0.6`。
   - **Release Type**：Release。
   - **Game Version**：至少勾选 **WoW Forever 1.60.1**（如果列表是 “WoW Forever” 分组，选里面的 `1.60.1`）；如需同时支持正式服，可勾选 TOC 里列出的 12.x 对应版本。**不要**勾选无关的 Classic / Wrath / Titan 版本。只在 Forever 验证过的话，只选 `1.60.1` 也可以。
   - **Changelog**：从 `docs/CURSEFORGE.md` 的 Changelog 复制英文版。
4. 提交文件，等待人工审核（可能数小时到数天；留意邮件 / 项目状态）。通过后项目公开，用户可下载。
5. 审核通过后确认：项目 Files 有 1.0.6、Game Version 含 `1.60.1 / WoW Forever`；CurseForge app 可搜索安装，或网页 Download 可用。

### 2.3 配置自动上传（以后每个版本同步）

1. 生成 API token：<https://authors.curseforge.com/#/settings/api-tokens>（作者后台 **API Tokens** → 新建，如命名 `GitHub Actions`）。token 只显示一次。
2. 在 GitHub 仓库 **Settings → Secrets and variables → Actions → New repository secret**：
   - Name：`CURSEFORGE_API_TOKEN`
   - Secret：粘贴刚生成的 token。**不要写进任何仓库文件 / 聊天 / 截图。**
3. 在 `RiichiTable/RiichiTable.toc` 的 `## Version: 1.0.6` 附近加一行（数字换成你的 Project ID）：
   ```toc
   ## X-Curse-Project-ID: 1234567
   ```
   提交并 push 到 main（不影响游戏内功能）。
4. 以后发布：改版本号与更新日志 → 提交 push → 打新的带注释标签并 push。workflow 会自动跑测试、生成同一个 zip、发布 GitHub Release，并用 `CURSEFORGE_API_TOKEN` 上传 CurseForge；日志里的 “Build and publish with BigWigsMods/packager” 步骤会显示 `Uploading ...` / `Success!`。
5. 想立刻验证自动上传，可删掉远程 / 本地 v1.0.6 标签并重推，或直接发下一个补丁版本（更推荐）。

> 常见失败：`CURSEFORGE_API_TOKEN` 无效或没配、Project ID 写错、TOC 缺少 `X-Curse-Project-ID`、CurseForge 拒收某游戏版本。packager v2.7.0 已会自动把 `16001` 识别成 `1.60.1 / WoW Forever`。

### 2.4 CurseForge app / 手动下载

- 网页项目 **Files** 页可直接下载 zip；解压到 `World of Warcraft/_forever_/Interface/AddOns/`，使路径为 `.../AddOns/RiichiTable/RiichiTable.toc`。
- CurseForge app 在项目审核通过且文件支持 **WoW Forever 1.60.1** 后可搜索 `Riichi Table` 安装；若 app 不识别你的自定义客户端目录，仍可用网页或 GitHub Release 下载后手动解压。
- README 和项目描述里同时放 GitHub Releases 与 CurseForge 两个入口，互为备用。

---

## 3. 每次发新版本检查清单

```text
[ ] 改功能 / 修 bug；跑完全部测试
[ ] 更新 Constants.lua 的 NS.VERSION 与 RiichiTable.toc 的 ## Version（两处一致）
[ ] 更新 README / docs/CURSEFORGE.md 的更新日志（至少写本版英文 changelog）
[ ] python3 tools/package_addon.py 本地验证 zip（可选）
[ ] git add . && git commit -m "Release Riichi Table x.y.z" && git push
[ ] git tag -a vx.y.z -m "Riichi Table x.y.z" && git push origin vx.y.z
[ ] GitHub Actions：CI + Release 全绿；GitHub Releases 有 zip
[ ] 配好 CurseForge 后看日志 Success + Files 出现新版本
[ ] 下载 Release zip 解压到干净 AddOns 目录，确认路径 RiichiTable/RiichiTable.toc
```

本地测试命令：

```bash
lua tests/core_tests.lua && lua tests/game_tests.lua && lua tests/network_tests.lua && \
lua tests/sound_tests.lua && lua tests/boot_mock.lua && lua tests/botfill_tests.lua && lua tests/ui_exit_test.lua && \
lua tests/ui_botfill_test.lua && lua tests/ui_claim_clock_test.lua && lua tests/ui_flow.lua
```

---

## 4. 常见问题

- **git push 要密码**：GitHub 不用账号密码；用 PAT（勾 `repo`）、SSH key、GitHub Desktop 或网页上传。
- **Actions 权限错误 `Resource not accessible by integration`**：Settings → Actions → General → Workflow permissions 改为 Read and write。
- **Release workflow 在 “Verify tag matches addon version” 失败**：标签版本和 `Constants.lua` / `RiichiTable.toc` 不一致。
- **packager 没上传 CurseForge**：检查 TOC 是否有纯数字 `X-Curse-Project-ID`、GitHub secret 名是否恰为 `CURSEFORGE_API_TOKEN`、token 是否有效、Actions 日志中 CurseForge 返回信息。
- **CurseForge 审核被拒**：通常是英文描述不完整、名称 / 素材侵权嫌疑或描述与内容不符。按邮件修改后重新提交；保留 `NOTICE.md` 的素材 / 字体说明。
- **安装后不显示**：确认 `.../AddOns/RiichiTable/RiichiTable.toc`（不要多套一层文件夹）；`/reload` 或重启；在角色选择界面插件列表启用 **雀友日麻 | Riichi Table**；Forever 的 TOC 需要 `16001`（1.0.6 已第一项）。
- **只想先发 GitHub**：可以。跳过 2.2 之后，推标签只会生成 GitHub Release，packager 自动跳过未配置的 CurseForge。

---

## 5. 当前版本 1.0.6 直接可用的内容

- 版本：`1.0.6`；TOC 标题：`雀友日麻 | Riichi Table`；zip 顶层目录：`RiichiTable/`。
- CurseForge 建议名称：`Riichi Table`；头像：`docs/curseforge-logo.png`。
- 英文 Summary / Description / Changelog：`docs/CURSEFORGE.md`。
- 公开 README 草稿：`docs/README.public.md`。
- 项目定位：面向 WoW Forever 1.60.1（Interface 16001）的四人对局日本立直麻将插件；支持小队 / 团队联机、观战、机器人补位与单机练习；TOC 另带正式服 12.x 的 Interface 声明。
