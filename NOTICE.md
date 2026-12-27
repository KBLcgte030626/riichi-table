# 素材、字体与第三方声明 / NOTICE

## 1. 代码
- `RiichiTable/` 下的所有 Lua 代码以及 `tools/`、`tests/` 中的脚本为本项目原创，采用 MIT 许可证，见 `LICENSE`。
- 未使用任何第三方游戏 UI 库、框架或运行时外部依赖；通信只使用 WoW 自带的插件消息 API。

## 2. 用户提供的牌面 / 牌桌 / 立直棒素材
- 来源：用户提供的桌面目录 `麻将插件`，完整副本保存在 `art-source/user/`（`mahjong_manifest.json`、`tiles/`、`table/`、`mahjong_spritesheet.png`）。这些美术由用户提供，不是本项目从网络下载的免费素材。
- 导入结果（由 `tools/import_user_assets.py` 生成）：
  - `RiichiTable/Media/tiles.tga`：8×5 图集、1024×1024、每格 120×160。格 0–33 为 34 张普通牌面，格 34 为牌背，格 35–37 为 `5m/5p/5s` 赤宝牌（由用户 5 万/5 筒/5 条重新上色并加「赤」印得到，源图保存在 `art-source/derived/`）。
  - `RiichiTable/Media/tiles_river.tga`：由上述 `tiles.tga` 的牌面旋转 90° 并缩小得到的 1024×512 派生图集（顺时针与逆时针两区，每格 80×60），由 `tools/build_river_atlas.py` 生成，供上家 / 下家的横放侧向牌河使用；素材来源与许可同 `tiles.tga`（不在 MIT 内）。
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

## 6. 音效素材（不在 MIT 范围内）

### 6.1 倒计时提示音（用户提供）
- `RiichiTable/Media/Sounds/countdown_tick.mp3`：由项目所有者提供的 `countdown_tick_1s.wav`（48 kHz、16-bit、单声道 PCM，1.000 秒）转码为 MP3（44.1 kHz 立体声、1.000 秒）。1.1.9 按要求把 1.1.8 的提示音提高 **+6 dB**（2.0 倍线性增益），并以 0.95（−0.45 dBFS）为采样峰值上限做峰值限幅防止削波（88,200 个立体声采样中仅 6 个触及上限）；重新编码为 192 kbps 名义码率 MP3。解码实测 RMS 约从 −37.1 升至 −31.4 dBFS（约 +5.7 dB），峰值约 −5.1 → −0.1 dBFS；保留原 1 秒片长（后段静音与原文件一致）。
- 用途：只在本地玩家自己的出牌 / 鸣牌决策截止前最后 3 秒，每秒播放一次（共 3 声）。
- 来源与权利：该音频由项目所有者直接提供并指定用于本插件；源文件未附第三方来源或许可信息，本插件不声称为第三方公开素材。若后续确认其来自第三方素材库，请在 `CREDITS.txt` 与本文件补充署名 / 许可后再公开再分发。

### 6.2 木击声（CC BY 4.0）
- `RiichiTable/Media/Sounds/tile_click.mp3`：打牌（弃牌）木击音效，原作品 **“UI Click Soft Wood V04”**，作者 **zenosounds**。
  - 来源：https://freesound.org/people/zenosounds/sounds/885316/
  - 作者主页：https://freesound.org/people/zenosounds/
  - 许可证：**Creative Commons Attribution 4.0 International（CC BY 4.0）** — https://creativecommons.org/licenses/by/4.0/
  - 修改说明：改名为 `tile_click.mp3` 以便打包，并将基础响度提高：1.1.4 全部音效 **+3 dB**，1.1.5 又仅对出牌木击声再加 **+3 dB**（相对源预览共 **+6 dB**，均值约 −28.3 → −22.3 dB、峰值约 −7.1 → −1.1 dB；ffmpeg 音量增益后重新编码为 MP3 44.1kHz 立体声）；除响度外源录音未改。使用的是 Freesound 高质量预览转档（MP3 128 kbps）：https://cdn.freesound.org/previews/885/885316_19476164-hq.mp3
  - 随插件附带完整署名与许可证链接：`RiichiTable/Media/Sounds/CREDITS.txt`。
- CC BY 4.0 允许复制、再分发、修改及商业使用，但必须保留署名、许可证链接并说明是否修改；不得暗示作者或 Freesound 为本插件背书。
- 正常弃牌时播放木击声；立直宣言时由立直语音取代木击声，避免同一 SFX 通道同时起两个声音。

### 6.3 VOICEVOX 日语鸣牌语音
- `RiichiTable/Media/Sounds/Voices/<voice>_<call>.ogg`（8 种声线 × 6 句 = 48 个 OGG）由 `tools/generate_voice_calls.py` 于 2026-12-25 使用 **VOICEVOX CORE 0.17.1** 与官方语音模型（VVM 0.17.1）合成；生成脚本对所有录音统一施加 **+3 dB** 基础增益与软限幅，让基础音量稍大。
- **仅随包分发合成后的录音**；不分发 VOICEVOX 软件、运行时、ONNX Runtime 或 `.vvm` 模型文件。模型与软件需从官方获取，并另行遵守其条款。
- 声线与必须保留的署名：

  | 代号 | 角色声线 | 原创定位 | 署名 |
  | --- | --- | --- | --- |
  | `kurono` | 玄野武宏（CV: ガロ） | 爽朗青年 | `VOICEVOX:玄野武宏` |
  | `akashi` | 雀松朱司 | 沉稳青年 | `VOICEVOX:雀松朱司` |
  | `kotarou` | 白上虎太郎 | 少年声 | `VOICEVOX:白上虎太郎` |
  | `metan` | 四国めたん | 凛然女声 | `VOICEVOX:四国めたん` |
  | `sora` | 九州そら | 优雅女声 | `VOICEVOX:九州そら` |
  | `usagi` | 中国うさぎ | 幽玄少女 | `VOICEVOX:中国うさぎ` |
  | `zunko` | 東北ずん子 | 温柔女声 | `VOICEVOX:東北ずん子` |
  | `zundamon` | ずんだもん | 元气童声 | `VOICEVOX:ずんだもん` |

- 许可与条件（使用前请阅读原文）：
  - **VOICEVOX 软件/语音模型条款**：https://voicevox.hiroshiba.jp/term/ 、https://github.com/VOICEVOX/voicevox_vvm 。允许商用与非商用、嵌入应用并再分发；必须标注使用了 VOICEVOX；禁止逆向工程、未经许可再分发软件/模型本身、损害第三方或违反公序良俗等。官方模型条款全文随包：`RiichiTable/Media/Sounds/VOICEVOX_MODEL_TERMS.txt`。
  - **玄野武宏、雀松朱司、白上虎太郎（VirVox Project）**：https://www.virvoxproject.com/voicevoxの利用規約 。允许商用/非商用，必须署名（如 `VOICEVOX:玄野武宏`）；禁止犯罪助长、损害声音提供者/角色名誉、侵权、严重违反公序良俗、伪称权利、政治宣传或攻击等。`青山龍星` 因商业或个体经营者/企业合作方需事前申请的条件，**未**纳入本版本。
  - **四国めたん、九州そら、中国うさぎ、東北ずん子、ずんだもん（ずん子・ずんだもんプロジェクト）**：https://zunko.jp/con_ongen_kiyaku.html 。允许商用/非商用，必须署名（如 `VOICEVOX:四国めたん`、`VOICEVOX:ずんだもん`）；禁止违反公序良俗、政治/宗教活动、信息商材、故意虚假信息、风俗营业、反社会势力等用途。
  - 未署名商用在上述部分条款中需要另行付费/申请；**本插件通过保留上述署名来满足免费使用条件**。
  - 各角色、语音库与声优的权利归各自项目/权利人；使用不表示 VOICEVOX 或任何角色方对本插件背书。
  - 若再分发这些录音或衍生音频，请同时保留 `VOICE_CREDITS.txt`、`VOICEVOX_MODEL_TERMS.txt` 与相应链接，并要求接收方遵守同样的许可条件。
- 语音内容是原创合成的日语游戏喊声（チー / ポン / カン / リーチ / ロン / ツモ），不是从任何既有游戏、动画、演员或声优表演中截取或克隆的；**不包含任何 WoW 原版语音、音乐、游戏音频或演员/角色声线克隆**。它们是 VOICEVOX 的日语动漫风格角色声线，**不是暴雪官方种族配音**；表中的“爽朗青年”等定位是本插件为方便选择写的原创分类，不表示官方种族、角色或配音演员。
- **1.0.9 自动匹配**：默认 `/mj voice auto` 会读取队伍 / 团队成员的公开游戏内种族与性别（`UnitRace` / `UnitSex`）从上述 8 条原创声线中风格匹配，映射表见 `docs/VOICES.md`；这只是原创风格分类，不是官方种族声线。读不到（电脑牌友、观察者不在队伍、离线 / 掉线、未来未知种族或 12.x 受限秘密值）会自动回退到按座位轮换；可随时 `/mj voice ensemble`、`1`～`8`、`off` 覆盖。该功能不改变上述署名和条款要求。
