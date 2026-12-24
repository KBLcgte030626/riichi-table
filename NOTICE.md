# 素材、字体与第三方声明 / NOTICE

## 1. 代码
- `RiichiTable/` 下的所有 Lua 代码以及 `tools/`、`tests/` 中的脚本为本项目原创，采用 MIT 许可证，见 `LICENSE`。
- 未使用任何第三方游戏 UI 库、框架或运行时外部依赖；通信只使用 WoW 自带的插件消息 API。

## 2. 用户提供的牌面 / 牌桌 / 立直棒素材
- 来源：用户提供的桌面目录 `麻将插件`，完整副本保存在 `art-source/user/`（`mahjong_manifest.json`、`tiles/`、`table/`、`mahjong_spritesheet.png`）。这些美术由用户提供，不是本项目从网络下载的免费素材。
- 导入结果（由 `tools/import_user_assets.py` 生成）：
  - `RiichiTable/Media/tiles.tga`：8×5 图集、1024×1024、每格 120×160。格 0–33 为 34 张普通牌面，格 34 为牌背，格 35–37 为 `5m/5p/5s` 赤宝牌（由用户 5 万/5 筒/5 条重新上色并加「赤」印得到，源图保存在 `art-source/derived/`）。
  - `riichi_100.tga` / `riichi_1000.tga`：用户提供的 212×54 立直棒缩放到 160×41。
  - `table_preview.tga`：用户 1600×1600 牌桌缩放到 380×380，用于大厅里的牌桌预览。
- 用户提供的素材未附带独立的许可证文件；如再分发本插件，请确认你拥有这些素材的使用与分发权。

## 3. 本项目自绘的界面美术
- 由 `tools/generate_assets.py` 程序化绘制（Pillow / numpy），没有复制任何第三方游戏素材：
  - `table_bg.tga`（1024×704 绿色牌桌与金色边框）、`result_bg.tga`（760×560 结算面板）、`lobby_bg.tga`（840×590 大厅面板）、`btn_{gold,green,red,dark}[_hover].tga` 按钮、`logo.tga/.png`「雀友日麻」字标、`icon.tga/.png` 应用图标。
- 绘制这些文件时使用系统安装的开源字体 Noto Sans SC / Noto Serif SC（OFL 1.1）与 Lato Bold（OFL 1.1）作为字形来源；字体字形本身不因此受本项目版权限制，但字体仍受各自 OFL 许可约束。

## 4. 随插件分发的字体
- `RiichiTable/Media/fonts/RiichiSans-Regular.ttf`（wght 500）与 `RiichiSans-Bold.ttf`（wght 700）是 **Noto Sans SC** 的修改版本：用 fontTools 从可变字体实例化为静态字重，并子集化为文本所需字符 + 完整 GB2312 字符集，改名为 RiichiSans。
- Noto Sans SC 版权归 Google LLC / Adobe 所有，按 **SIL Open Font License 1.1** 发布；许可全文随附于 `RiichiTable/Media/fonts/OFL-NotoSansSC.txt`。OFL 允许修改与再分发（修改版不应使用保留字体名；本项目已改名为 RiichiSans）。
- 构建工具只从系统字体目录读取 Noto Sans SC VF（`C:/Windows/Fonts/NotoSansSC-VF.ttf`）；Noto Serif SC 只用于素材生成阶段（赤印、字标），未作为字体文件随插件分发。
- Noto 字体项目主页：https://github.com/notofonts/noto-cjk

## 5. 界面预览图
- `docs/preview-*.png` 由 `tests/ui_mock.lua` 在模拟 WoW UI 环境中运行真实插件界面代码、导出绘制指令，再由 `tools/render_preview.py`（Pillow + 随附的 OFL 字体）离线渲染而成；**不是游戏内截图**，用于在没有 WoW 客户端的环境中展示界面设计。
- 预览里的牌面、牌桌与立直棒是上述用户素材和派生素材。

## 6. 音效素材（CC BY 4.0，不在 MIT 范围内）
- `RiichiTable/Media/Sounds/tile_click.mp3`：打牌（弃牌）木击音效，原作品 **“UI Click Soft Wood V04”**，作者 **zenosounds**。
  - 来源：https://freesound.org/people/zenosounds/sounds/885316/
  - 作者主页：https://freesound.org/people/zenosounds/
  - 许可证：**Creative Commons Attribution 4.0 International（CC BY 4.0）** — https://creativecommons.org/licenses/by/4.0/
  - 修改说明：仅改名为 `tile_click.mp3` 以便打包，音频内容未修改；使用的是 Freesound 高质量预览转档（MP3 128 kbps）：https://cdn.freesound.org/previews/885/885316_19476164-hq.mp3
  - 随插件附带完整署名与许可证链接：`RiichiTable/Media/Sounds/CREDITS.txt`。
- CC BY 4.0 允许复制、再分发、修改及商业使用，但必须保留署名、许可证链接并说明是否修改；不得暗示作者或 Freesound 为本插件背书。
- 当前版本**没有**使用任何 WoW 游戏原声、角色语音、音乐或第三方演员/AI 克隆声音；音效只包含上述木击声。
