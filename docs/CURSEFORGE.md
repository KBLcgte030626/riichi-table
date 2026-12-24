# CurseForge submission sheet — Riichi Table 1.0.7

CurseForge requires **English** for project names and descriptions. Paste the English text below into the project setup form. The Chinese explanations on this page are for you only and are placed after the copy-paste blocks.

---

## 1. Project fields

| Field | Suggested value |
| --- | --- |
| Game | World of Warcraft |
| Project type / class | Addons |
| Name | `Riichi Table` (if taken, `Riichi Table: Forever Mahjong`) |
| Summary | `Play full four-player Japanese riichi mahjong with friends in World of Warcraft: lobby and invites, bots, spectators, a complete rules engine and a large readable action dock.` |
| Main category | `Addons` → whichever is closest on the form (e.g. Mini-Games / Miscellaneous) |
| Additional categories | e.g. Roleplay, PvE / Social (up to 4; choose only relevant ones) |
| Project License | MIT for code, plus separate asset notices from `LICENSE` and `NOTICE.md`; if Custom License is allowed, copy those key points. Do **not** claim the art, fonts or sound is MIT. The discard click is CC BY 4.0 by zenosounds. |
| Logo | `docs/curseforge-logo.png` (512×512) |
| Game versions on first file | **WoW Forever 1.60.1** (required); optionally the Retail 12.x versions listed in the TOC. Do not select Classic / Wrath / Titan versions. |
| Release type | Release |
| File to upload | `RiichiTable-v1.0.7.zip` from the GitHub Release |
| Source / GitHub | `https://github.com/<your-GitHub-username>/riichi-table` |

### Screenshots to upload

All preview PNGs are **simulated UI renders produced offline by the addon's own UI code in a mocked WoW API harness — they are not in-game screenshots.** Add that note in each image description.

1. `docs/preview-table.png` — table overview and action dock placement
2. `docs/preview-action-dock.png` — compact action dock in the blank felt (self-draw / riichi)
3. `docs/preview-claim-compact.png` — compact call-card dock (chi + pass)
4. `docs/preview-claim.png` — wide action dock with all call options
5. `docs/preview-privacy-claim.png` — what non-claimers see (no waiting text, no call clock)
6. `docs/preview-help.png` — in-game rules / help panel

---

## 2. Project Description (copy-paste into the Description editor)

# Riichi Table

**Riichi Table** is a complete four-player Japanese riichi mahjong addon for *World of Warcraft*. Gather friends from the same party or raid around a private table, or practise solo against three computer opponents. Everything runs inside the addon using native WoW addon messages — there is no external server, account or library dependency.

> **Status:** Riichi Table 1.0.7 has been tested extensively offline (rules engine, network simulation, and the real UI code running in a mocked WoW API environment). Live-client verification on WoW Forever 1.60.1 is still pending / ongoing, so please report any issues on GitHub. The screenshots on this page are offline UI renders, not in-game captures.

## Features

- **Complete four-player riichi mahjong rules** — 136 tiles with three red fives, yaku through yakuman, dora / red dora / ura dora / kan dora, riichi declaration, ippatsu, haitei / houtei / rinshan / chankan, furiten (including temporary and riichi furiten), exhaustive draw tenpai payments, honba and riichi sticks, bankruptcy and final ranking. East-only (tonpuusen) and East + South (hanchan) games.
- **Play with friends** — create a room, share it with your party / raid, take seats or spectate. The host is authoritative; host migration, reconnection sync, disconnect auto-play and bot-fill for empty seats are built in. All seated players need the addon; spectators only see public information.
- **Practice and bot fill** — start solo practice instantly against three AI players, or fill empty online seats with bot players at game start.
- **All calls in a large floating action dock** — self-draw, riichi / cancel riichi, closed kan, added kan, ron, pon, open kan, each possible chi sequence and pass are presented as large buttons or real tile-combination cards above your hand. One or two choices sit in a compact panel in the lower-right blank felt without covering the discard river; three or more expand into a wide dock. The five-second short + twenty-second long consideration clocks live inside the dock.
- **Readable tiles and dora markers** — bold, enlarged tile faces on a custom table, with a gold "宝" corner badge on every tile that counts as dora (dora, red fives and ura dora on a riichi win). Red fives also keep their red seal.
- **Private call decisions** — other players' call choices no longer show "waiting for other players", "calling", or a countdown. In online games every discard is followed by a host-timed random 1–3 second pause before the call window or the next draw is revealed, so the pause itself does not tell observers whether anyone could call. The 25-second consideration clock only starts after that reveal and is shown only to the player who actually has a call choice.
- **Random first dealer** — the first dealer of every new game is chosen randomly among the four seats from the game seed instead of always being the host / seat 1. Same seed means all clients see the same dealer and deal. Renchan / rotation rules are unchanged afterwards.
- **Soft wood discard click** — every discard, including computer players' discards, plays a short soft wood click through the SFX channel (respects the game sound-effects volume). Sound is on by default and can be toggled with the 音效 button at the bottom of the help panel or `/mj sound`; `/mj sound test` previews the click.
- **Helpful UI** — draggable, position-remembering window, minimap button, rules/help panel, result screens with full yaku breakdown, and slash commands.

## Installation

1. Download `RiichiTable-v1.0.7.zip` from the **Files** tab.
2. Extract it into your WoW client's `Interface/AddOns/` folder so that the resulting path is:
   `<World of Warcraft>/_forever_/Interface/AddOns/RiichiTable/RiichiTable.toc`
   (For a Retail 12.x client use that client's `Interface/AddOns/` folder.)
3. Restart the client or type `/reload` in game. Make sure **雀友日麻 | Riichi Table** is enabled in the AddOn list on the character-select screen.
4. Type `/mj` or click the minimap button to open the addon.

For **WoW Forever 1.60.1**, choose the **WoW Forever 1.60.1** file / game version. The TOC lists interface `16001` first, along with Retail 12.x interface numbers. The addon is primarily built and tested for the Forever 1.60.1 client.

## Controls and commands

| Action | How |
| --- | --- |
| Open / hide the table | `/mj` or `/riichi` (hiding the window does not pause the game) |
| Rules and help | `/mj help` or the "玩法" button |
| Reset saved window position | `/mj reset` |
| Leave current room | `/mj leave` |
| Play a tile | On your turn, click a tile in your hand. While declaring riichi, click a glowing tile; right-click any hand tile to cancel. |
| Call a tile | When choices are offered, click the large button or the whole tile-combination card in the action dock (ron, pon, kan, chi sequence, pass). |
| Leave a game | Red button in the top-right corner, or "离开牌桌" on result screens; a confirmation dialog protects against accidental exits. |
| Sound on/off | `/mj sound`, `/mj sound on`, `/mj sound off`, or the 音效 button at the bottom of the help panel |
| Preview the sound | `/mj sound test` |

## Slash commands

- `/mj` or `/riichi` — open or hide the table window
- `/mj help` — open the rules help panel
- `/mj reset` — reset the saved window position
- `/mj leave` — leave the current room immediately
- `/mj sound` — toggle the discard wood-click sound
- `/mj sound on` / `/mj sound off` — explicitly enable or disable sound
- `/mj sound test` — play the sound once as a preview

## Good to know

- **Multiplayer requires everyone seated at the table to install and enable Riichi Table.** Addon messages cannot be sent in encounters, dungeons, raids, battlegrounds/arenas or other restricted contexts; play from a safe open-world / city area.
- **Trusted groups only:** the host client is authoritative and there is no central server or anti-cheat. Play with friends you trust. Full game state is synced to seated clients so they can display the table and reconnect.
- **Discussion of private decisions:** the random post-discard delay hides whether a call is available at the moment of discard and non-claimers see no call UI or clock. If a claim window opens and a human player thinks longer than that short window, the table necessarily waits for their decision.
- **Platform:** interfaces 16001 and 12.x as listed in the TOC. This is a fan-made addon and is not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment.

## Credits and license

- **Code:** MIT License (see `LICENSE` / `LICENSE.txt` inside the zip). Original Lua rules engine, network layer, UI and tools by the Riichi Table contributors.
- **Tile, table and riichi-stick art:** provided by the project owner and bundled with permission; these assets are **not** covered by the MIT license (see `NOTICE.md`).
- **Fonts:** RiichiSans is a subset of Noto Sans SC (Google / Adobe), modified and renamed under the SIL Open Font License 1.1; the full license is bundled as `OFL-NotoSansSC.txt`.
- **Sound:** `UI Click Soft Wood V04` by **zenosounds** — https://freesound.org/people/zenosounds/sounds/885316/ — licensed under **Creative Commons Attribution 4.0 International (CC BY 4.0)**, https://creativecommons.org/licenses/by/4.0/. Bundled as `Media/Sounds/tile_click.mp3` (Freesound high-quality preview, renamed only; audio content unmodified). This sound is **not** covered by the MIT license; full attribution is in `Media/Sounds/CREDITS.txt`. No endorsement by zenosounds or Freesound is implied. No World of Warcraft voice lines, music or actor voices are bundled.
- **Other UI art:** original, programmatically drawn by `tools/generate_assets.py`.

---

## 3. Changelog for version 1.0.7

### 1.0.7

- **Soft wood discard sound:** every discard (human and computer players) now plays a short soft wood click; the cue is silently ignored until the discard is actually resolved, so sounds do not leak private call choices. Playback uses the client SFX channel and respects the saved sound on/off setting.
- Toggle the sound with the **音效** button at the bottom of the help panel, or with `/mj sound`; use `/mj sound on`, `/mj sound off` and `/mj sound test` (preview) from chat. Default is on.
- Sound credits: "UI Click Soft Wood V04" by zenosounds, CC BY 4.0; attribution and license link are bundled in `Media/Sounds/CREDITS.txt` and documented in `NOTICE.md`.

### 1.0.6

- **Random first dealer:** the first dealer of every new game is now chosen randomly from the four seats using the game seed instead of always being the host / seat 1. Subsequent hands still follow standard renchan and rotation rules.
- **More private call decisions:** removed "waiting for other players / waiting for bots", the central "calling" label, other seats' "responding" label, and the claim countdown for non-claimers. Online games now wait a random 1–3 seconds after every discard before revealing the call window or drawing the next tile; the 25-second consideration clock starts only after that reveal. Local practice does not add the extra delay.
- **Large floating action dock:** all call and turn actions are now shown in a compact 250×84 panel in the lower-right blank felt (1–2 choices) or a wide 1008×88 dock above the hand (3+ choices), with 56–64px buttons and 24×32 tile faces on call cards.
- Fixed online games with bot-filled seats getting stuck because the host processed echoes of its own addon messages.
- Human turn and call clocks are now 5-second short consideration + 20-second long consideration (25 seconds total), with automatic discard on timeout and automatic pass on call timeout.
- Gold "宝" dora badges, bolder enlarged tile faces, and real-tile call combination cards.

### 1.0.5 and earlier

- 1.0.5: floating large action dock replacing the cramped bottom call strip; compact right-felt and wide layouts.
- 1.0.4: bot-echo freeze fix, 5 + 20 second human clocks, gold dora badges, bolder enlarged tiles, tile-combination call cards.
- 1.0.0: initial complete riichi mahjong addon with online lobby, bots, spectators, full scoring and UI.

---

## 4. 中文备注（只给你看，不要粘贴到 CurseForge）

- CurseForge 的 Name / Summary / Description 必须英文；如果他们的编辑器不支持 Markdown，粘贴后手动把标题加粗、列表保持分行即可。
- License 栏：页面若只允许选一个常见许可证，可以选 MIT，但一定要在 Description 的 Credits 段保留「牌面 / 牌桌素材不在 MIT 内」的说明；如果审核要求更明确，选 Custom 并引用 `LICENSE` + `NOTICE.md`。前提是 0.1 的素材再分发权利已确认。
- 第一次必须手动上传一个 zip，项目才会进入审核；之后在 GitHub 配好 `CURSEFORGE_API_TOKEN` 和 TOC 的 `X-Curse-Project-ID`，推标签即可自动上传同一个 zip。
- 截图用 `docs/preview-*.png`，并在图片说明里写 "Simulated UI render (not an in-game screenshot)"；不要把预览说成游戏内实拍。
- 音效木击声是 **CC BY 4.0**（zenosounds / Freesound 885316），不是公有领域：打包必须保留 `Media/Sounds/CREDITS.txt`，项目说明和 License/Notes 要署名、附许可链接，并说明只改名未改音频；不要写成 MIT。
- 不要直接使用 WoW 客户端原声、角色台词、游戏音乐或模仿特定 WoW 配音演员；本版未包含任何语音。日后做吃 / 碰 / 杠 / 立直 / 胡的语音，优先选择有书面授权的原创配音或明确允许商用的 AI 音色，并使用原创风格名，不复刻暴雪角色/演员。
