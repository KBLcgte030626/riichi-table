# 角色种族 / 性别自动配音（1.0.9）

1.0.9 起，鸣牌语音默认是 **自动（auto）**：客户端读出每个入座角色在 WoW 队伍 / 团队中的**种族与性别**，再选一个最接近的 VOICEVOX 声线。读不到时自动退回按座位轮换；随时可以手动覆盖。

> 这是**原创风格匹配**，不是暴雪官方种族配音；不含任何 WoW 游戏原声、角色语音或演员克隆。VOICEVOX 及各声线库署名见 [VOICE_CREDITS.txt](../RiichiTable/Media/Sounds/VOICE_CREDITS.txt)；许可条件摘要在 [NOTICE.md](../NOTICE.md) 第 6.2 节。

## 客户端怎么读取

- `UnitRace(unit)` → `localizedRaceName, englishRaceName, raceID`（`englishRaceName` 是本地化无关键；旧 API 只有本地化名时用中/英文别名表兜底）。
- `UnitSex(unit)` → `1=未知 / 2=男 / 3=女`。
- 用 `Game.seats[seat]` / `room.members[seat]` 的规范化角色 ID（`名字` 或 `名字-服务器`）去 `player / party1..N / raid1..N` 里匹配 unit token，再调用这两个 API。
- **不增加任何插件网络消息**：每位客户端都能读自己队伍 / 团队里队友的公开种族与性别；读取失败、观察者不在队伍、电脑牌友、离线/掉线或 12.x 受限场景返回秘密值时，回退到按座位轮换（默认东家玄野 / 南家めたん / 西家朱司 / 北家そら）。
- 未知的未来新种族：只按性别从可选声线里稳定取一个；性别也读不到就退回按座位轮换。

## 默认匹配表（26 个种族）

| 种族（中文 / English） | 男声 | 女声 |
| --- | --- | --- |
| 人类 Human | `kurono` 玄野武宏（爽朗青年） | `metan` 四国めたん（凛然女声） |
| 兽人 Orc | `akashi` 雀松朱司（沉稳青年） | `metan` 四国めたん（凛然女声） |
| 矮人 Dwarf | `kurono` 玄野武宏（爽朗青年） | `zunko` 東北ずん子（温柔女声） |
| 暗夜精灵 Night Elf | `akashi` 雀松朱司（沉稳青年） | `sora` 九州そら（优雅女声） |
| 亡灵/被遗忘者 Undead | `akashi` 雀松朱司（沉稳青年） | `usagi` 中国うさぎ（幽玄少女） |
| 牛头人 Tauren | `akashi` 雀松朱司（沉稳青年） | `zunko` 東北ずん子（温柔女声） |
| 侏儒 Gnome | `kotarou` 白上虎太郎（少年声） | `zundamon` ずんだもん（元气童声） |
| 巨魔 Troll | `kurono` 玄野武宏（爽朗青年） | `metan` 四国めたん（凛然女声） |
| 地精 Goblin | `kotarou` 白上虎太郎（少年声） | `zundamon` ずんだもん（元气童声） |
| 血精灵 Blood Elf | `kurono` 玄野武宏（爽朗青年） | `sora` 九州そら（优雅女声） |
| 德莱尼 Draenei | `akashi` 雀松朱司（沉稳青年） | `zunko` 東北ずん子（温柔女声） |
| 狼人 Worgen | `akashi` 雀松朱司（沉稳青年） | `metan` 四国めたん（凛然女声） |
| 熊猫人 Pandaren | `kurono` 玄野武宏（爽朗青年） | `zunko` 東北ずん子（温柔女声） |
| 夜之子 Nightborne | `akashi` 雀松朱司（沉稳青年） | `sora` 九州そら（优雅女声） |
| 至高岭牛头人 Highmountain Tauren | `akashi` 雀松朱司（沉稳青年） | `zunko` 東北ずん子（温柔女声） |
| 虚空精灵 Void Elf | `akashi` 雀松朱司（沉稳青年） | `usagi` 中国うさぎ（幽玄少女） |
| 光铸德莱尼 Lightforged Draenei | `kurono` 玄野武宏（爽朗青年） | `metan` 四国めたん（凛然女声） |
| 赞达拉巨魔 Zandalari Troll | `akashi` 雀松朱司（沉稳青年） | `sora` 九州そら（优雅女声） |
| 库尔提拉斯人 Kul Tiran | `kurono` 玄野武宏（爽朗青年） | `metan` 四国めたん（凛然女声） |
| 狐人 Vulpera | `kotarou` 白上虎太郎（少年声） | `zundamon` ずんだもん（元气童声） |
| 玛格汉兽人 Mag’har Orc | `akashi` 雀松朱司（沉稳青年） | `metan` 四国めたん（凛然女声） |
| 黑铁矮人 Dark Iron Dwarf | `kurono` 玄野武宏（爽朗青年） | `metan` 四国めたん（凛然女声） |
| 机械侏儒 Mechagnome | `kotarou` 白上虎太郎（少年声） | `zundamon` ずんだもん（元气童声） |
| 龙希尔 Dracthyr | `kurono` 玄野武宏（爽朗青年） | `usagi` 中国うさぎ（幽玄少女） |
| 土灵 Earthen | `akashi` 雀松朱司（沉稳青年） | `zunko` 東北ずん子（温柔女声） |
| 哈籁尼尔 Harronir/Haranir | `akashi` 雀松朱司（沉稳青年） | `usagi` 中国うさぎ（幽玄少女） |

手动覆盖（会保存到 SavedVariables）：

| 设置 | 行为 |
| --- | --- |
| `/mj voice auto`（默认） | 按种族 + 性别自动匹配；不可用时按座位轮换 |
| `/mj voice ensemble` | 不看种族；固定按座位轮换 |
| `/mj voice 1`～`8` | 所有鸣牌统一用某一位的单声线 |
| `/mj voice off` | 关闭鸣牌语音；木击弃牌声仍由 `/mj sound` 控制 |
| `/mj voice test` | 按当前模式和当前座位试听一声「ロン」 |

「玩法」面板底部「语音」按钮循环顺序：**自动 → 轮换 → 玄野 → 朱司 → 虎太郎 → めたん → そら → うさぎ → ずん子 → ずんだもん → 关 → 自动**。

实现位置：`RiichiTable/UI/App.lua` 的 `GetGroupUnitTokens` / `GetSeatProfile` 读取单位；`RiichiTable/Core/Sound.lua` 的 `RACE_VOICES` / `VoiceForProfile` / `VoiceForSeat` 负责映射与回退。
