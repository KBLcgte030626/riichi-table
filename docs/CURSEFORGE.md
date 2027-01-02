# CurseForge submission sheet — Riichi Table 1.1.16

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
| Project License | MIT for code, plus separate asset notices from `LICENSE` and `NOTICE.md`; if Custom License is allowed, copy those key points. Do **not** claim the art, fonts or sound is MIT. The discard click is CC BY 4.0 by zenosounds. VOICEVOX call voices require the VOICEVOX and per-character credits and terms in `VOICE_CREDITS.txt`. |
| Logo | `docs/curseforge-logo.png` (512×512) |
| Game versions on first file | **WoW Forever 1.60.1** (required); optionally the Retail 12.x versions listed in the TOC. Do not select Classic / Wrath / Titan versions. |
| Release type | Release |
| File to upload | `RiichiTable-v1.1.16.zip` from the GitHub Release |
| Source / GitHub | `https://github.com/<your-GitHub-username>/riichi-table` |

### Screenshots to upload

All preview PNGs are **simulated UI renders produced offline by the addon's own UI code in a mocked WoW API harness — they are not in-game screenshots.** Add that note in each image description.

1. `docs/preview-table.png` — table overview and action dock placement
2. `docs/preview-action-dock.png` — compact action dock in the blank felt (self-draw / riichi)
3. `docs/preview-claim-compact.png` — compact call-card dock (chi + pass)
4. `docs/preview-claim.png` — wide action dock with all call options
5. `docs/preview-privacy-claim.png` — what non-claimers see (no waiting text, no call clock)
6. `docs/preview-help.png` — in-game rules / help panel with the new 役种一览 button and UI zoom controls
7. `docs/preview-yaku.png` — 11-page illustrated yaku encyclopedia (page 1)
8. `docs/preview-yaku-fourkans.png` — yaku encyclopedia showing 四暗刻 / 四暗刻单骑 / 四杠子 (page 9)
9. `docs/preview-hover.png` — own-hand hover assistance: 1m copies grey, 2m / 9m neighbours pale yellow across rivers and melds (simulated UI render, not an in-game screenshot)
10. `docs/preview-tenpai.png` — lower-right tenpai wait panel after discarding into a 5s / 8s wait: actual wait tile faces, 听牌 title and 可胡 2 种 count (simulated UI render, not an in-game screenshot)
11. `docs/preview-tenpai-turn.png` — riichi own turn: 立直 · 超时自动摸切 countdown hint, preserved wait panel and manual-draw info (simulated UI render, not an in-game screenshot)
12. `docs/preview-tenpai-many.png` — 13-sided kokushi tenpai panel: all 13 wait tiles in the compact two-row layout (simulated UI render, not an in-game screenshot)
13. `docs/preview-nagashi.png` — nagashi mangan result: dealer noten, seat2 wins 8,000 via mangan-tsumo settlement, winner tag 流满, no noten penalty, sticks retained (simulated UI render, not an in-game screenshot)
14. `docs/preview-nagashi-multi.png` — simultaneous dealer + nondealer nagashi winners: gross payments net to +8,000 / +4,000 / −6,000 / −6,000 with the multi-winner note (simulated UI render, not an in-game screenshot)
15. `docs/preview-tenpai-hover.png` — rich tenpai hover card: wait tiles 5s and 8s rendered as real faces, each with 荣和 4番 / 自摸 5番 labels, title 打出 九筒 后听牌, 可胡 2 种 and riichi notes (simulated UI render, not an in-game screenshot)
16. `docs/preview-tenpai-hover-many.png` — 13-sided kokushi rich hover card: all 13 wait tile faces and per-wait 双倍役满 labels laid out in two rows (7+6) (simulated UI render, not an in-game screenshot)
17. `docs/preview-opponent-hands.png` — opponent hands and melds after the 1.1.10 layout change: top one upright hand row with its 3-tile meld in a separate row below (river side), left/right sideways single-column hands with sideways meld columns toward the table centre, no wrapping (simulated UI render, not an in-game screenshot)
18. `docs/preview-tenpai-hover-mixed.png` — mixed wait: the yaku-less 1m wait is omitted, leaving only the open-tanyao 4m wait in the panel and rich hover card (simulated UI render, not an in-game screenshot)
19. `docs/preview-soul-table.png` — the supplied green table art with top-left dora panel (3 visible indicators + 2 orange unflipped slots, honba/riichi counters), centre console showing four winds/scores/round/remaining wall, and 1000-point riichi sticks in the left/right/bottom seat slots with carried-stick pile (simulated UI render, not an in-game screenshot)
20. `docs/preview-riichi-sideways.png` — riichi declaration tiles turned sideways in all four rivers plus the next-discard carry tile after a called declaration (simulated UI render, not an in-game screenshot)
21. `docs/preview-score-six.png` — six-digit centre scores rendered on all four seats (123456, 987654, 250000, 654321) with unified 18px typography (simulated UI render, not an in-game screenshot)
22. `docs/preview-online-paused.png` — host-paused online table: top-right button switched to gold 恢复, paused hint, action dock hidden (simulated UI render, not an in-game screenshot)

---

## 2. Project Description (copy-paste into the Description editor)

# Riichi Table

**Riichi Table** is a complete four-player Japanese riichi mahjong addon for *World of Warcraft*. Gather friends from the same party or raid around a private table, or practise solo against three computer opponents. Everything runs inside the addon using native WoW addon messages — there is no external server, account or library dependency.

> **Status:** 1.1.16 adds a host-only online pause/resume button: pressing 暂停 freezes every client (AI, timeouts, clocks, action dock and clicks), flips to 恢复, and resuming shifts all deadlines/display timers by the paused duration without consuming consideration time. Guest, local-practice and host-takeover paths are covered. Riichi Table 1.1.16 has been tested extensively offline (rules engine, network simulation, and the real UI code running in a mocked WoW API environment; 10,447 assertions across 21 suites). Live-client verification on WoW Forever 1.60.1 is ongoing: 1.1.1 fixed timer/layout feedback, 1.1.2 made side-river tiles sideways, 1.1.3 starts rivers at the table centre and adds own-hand hover highlighting, 1.1.4 raised all sound effects by +3 dB, 1.1.5 adds a further +3 dB to the wood discard click alone (total +6 dB; calls stay at +3 dB), 1.1.6 adds automatic riichi tsumogiri on timeout, wait/han hover previews, a lower-right tenpai wait panel, and local-practice minimize auto-pause, 1.1.7 adds Tenhou-style nagashi mangan with full result-screen settlement, 1.1.8 fixes forced riichi auto-tsumogiri to act immediately when no tsumo/ankan choice exists, adds the final-3-second countdown tick, and shows the countdown only on your own turn/claim, and 1.1.9 raises the countdown tick by +6 dB and fixes river reading order so every seat reads its own river left-to-right (left neighbour top-to-bottom, top player mirrored). 1.1.10 replaces the plain-text tenpai hand-hover tooltip with a rich card showing actual wait tile faces and each wait's ron/tsumo han in one or two rows; opponent hands are now one-line sideways rows for side seats and all melds sit in single river-side lines without wrapping. Real-client rendering / timing / audio levels should still be confirmed; please report any issues on GitHub. The screenshots on this page are offline UI renders, not in-game captures.

## Features

- **Complete four-player riichi mahjong rules** — 136 tiles with three red fives, yaku through yakuman, dora / red dora / ura dora / kan dora, riichi declaration, ippatsu, haitei / houtei / rinshan / chankan, furiten (including temporary and riichi furiten), exhaustive draw tenpai payments, honba and riichi sticks, bankruptcy and final ranking. East-only (tonpuusen) and East + South (hanchan) games.
- **Abortive draws (途中流局)** — 九种九牌 (nine terminals/honors: on your first uninterrupted turn with 9+ distinct terminal/honor types, the action dock offers a 九种九牌 button; bots ignore it), 四风连打 (all four first discards are the same wind with no call), 四家立直 (all four players have declared riichi and the fourth declaration is not won/called) and 四杠散了 (a fourth kan shared by two or more players; chankan, rinshan tsumo and a ron on the rinshan discard take precedence, that discard can only be ronned, otherwise the hand aborts; one player's four kans instead continue toward 四杠子 and disable a fifth kan). Abortive draws pay no noten penalty, leave scores unchanged, keep riichi sticks, repeat the dealer and add one honba. All 41 implemented yaku are charted in the new 役种一览 panel.
- **Nagashi mangan (流局满贯 / 流し満貫)** — at an exhaustive draw only (never at abortive draws), any seat whose own river contains at least one discard, consists entirely of terminals and honours (1/9 of each suit or any honour), and has no discard called by another player is awarded a mangan-tsumo payment: 8,000 for a non-dealer (dealer 4,000, other two 2,000 each) or 12,000 for the dealer (4,000 each). The seat's own calls, hand shape, tenpai and furiten do not matter; called discards disqualify. Multiple winners settle simultaneously and net against each other. Following Tenhou / Mahjong Soul draw treatment, the payment replaces the noten penalty completely, adds no honba and leaves riichi sticks on the table; dealer continuation still follows whether the dealer's hand is actually tenpai. The result screen shows 流局满贯, winner names and 流满 tags with net scores.
- **Double and stacked yakuman** — 大四喜, 四暗刻单骑, 纯正九莲宝灯 and 国士无双十三面 each count as double yakuman; multiple yakuman add their multipliers (e.g. 大四喜 + 字一色 + 四暗刻单骑 = 5x yakuman, 160,000 ron for a non-dealer). Kazoe yakuman (13+ han) stays single. Regular yakuman not listed above count single (大三元, 小四喜, 字一色, 清老头, 绿一色, 四暗刻 non-tanki, 九莲宝灯 non-pure, 国士无双 single-wait, 四杠子, 天和, 地和). Head-bump (头跳) is kept; kiriage mangan and triple-ron abort are not used. Nagashi mangan uses the draw-style settlement described in its own bullet above.
- **Play with friends** — create a room, share it with your party / raid, take seats or spectate. The host is authoritative; host migration, reconnection sync, disconnect auto-play and bot-fill for empty seats are built in. All seated players need the addon; spectators only see public information.
- **Practice and bot fill** — start solo practice instantly against three AI players, or fill empty online seats with bot players at game start.
- **All calls in a large floating action dock** — self-draw, riichi / cancel riichi, closed kan, added kan, ron, pon, open kan, each possible chi sequence and pass are presented as large buttons or real tile-combination cards above your hand. One or two choices sit in a compact panel in the lower-right blank felt without covering the discard river; three or more expand into a wide dock.
- **Opponent hands and exposed melds redesigned** — the top/opposite player keeps one upright horizontal row of tile backs, while every exposed meld moves to its own single horizontal row underneath the hand (toward the river), centred below the backs and never wrapped back into the hand line. Left/upstream and right/downstream concealed hands now use their river's sideways landscape backs and rotation bank (left clockwise, right counter-clockwise; tiles_river.tga) in one single vertical line (one row from that player's seat), replacing the old two rows of upright backs. Their melds are sideways too, in a single column on the river/centre side of the hand (left: right of hand; right: left of hand), vertically centred beside the row and never wrapped. Crowded cases compact automatically: a 14-tile dealer hand and 16 kan tiles (four four-tile kans) still fit inside the side panels; the top row holds up to 14 backs and 16 kan tiles without wrapping. Hover tooltips and the grey/yellow matching highlights are unchanged.
- **Per-hand shared long consideration + prominent left-side countdown** — every human discard or call decision starts with a fresh 5-second short consideration window. The 20-second long allowance is a **per-hand total** for each seat, shared across all of that seat's turns and call responses: only time spent after the 5-second short window is deducted, unused allowance carries over, and once 20 seconds have been used later decisions in that hand have only the 5-second short window until the next hand is dealt and the pool resets to 20 seconds. The remaining-time display is a large 24 px bold, left-aligned dark gold-edged card on the lower-left felt above your player panel; when a wide dock is open the countdown moves to the left end inside the dock. Short = cream, long = orange, expired = red. It is shown **only on your own discard turn or your own pending call response**; computer turns, other human players' turns, other players' call windows and the 1–3 s discard pause show no countdown and play no tick (other humans' clocks are still tracked silently for their later long pools). The random post-discard reveal pause does not consume anyone's clock. After riichi, a draw with no tsumo and no legal ankan is auto-tsumogiri immediately on the host's next tick with no deadline, clock entry, countdown or long-pool consumption; if tsumo or a legal ankan is available the normal clock runs, both remain manual clicks, and timeout discards only the drawn tile (never auto-tsumo or auto-ankan).
- **Centre-first rivers with sideways rotated landscape tiles, read left-to-right from each owner's seat** — every discard river starts against the table centre and extends outward. Left/right neighbours draw each tile as a **37×28 landscape tile rotated 90° toward its owner's seat** (left neighbour clockwise, face top right; right neighbour counter-clockwise, face top left; mirrored banks). Their rivers use two columns of up to six tiles, inner (center-side) column first: the **left/upstream neighbour (上家) fills each column top-to-bottom on screen**, matching their own left-to-right, with the partial outer column top-aligned; the **right/downstream neighbour (下家) fills each column bottom-to-top on screen**, also their own left-to-right, with the partial outer column bottom-aligned. Even one column of 1–6 discards is visibly sideways. Top and bottom rivers keep upright 28×37 tiles in 7-per-row horizontal rows: the bottom player fills rows screen left-to-right starting at the center-side row y440 and growing downward; the top/opposite player fills rows screen **right-to-left** (their own left-to-right) starting at center-side row y230 and growing upward, so a first discard sits at screen right. Up to 24 side-river discards (four columns) fit clear of the player panels; all non-river tiles keep the original upright atlas.
- **Own-hand hover assistance (rivers + melds)** — hovering any of your own hand tiles applies a **grey filter** to every matching tile type in all four discard rivers and all exposed melds (your own melds plus opponents' public melds in their player panels), and a **pale-yellow filter** to adjacent ranks of the same suit. Adjacency wraps within each number suit (1 ↔ 9) as requested: hovering 1m makes every river/meld 1m grey and 2m + 9m pale yellow; red and normal fives count as the same type (neighbours 4/6); honours have no adjacent-rank partners and only matching honours turn grey. Your own hand tiles (including the hovered one), dora indicators, gold dora badges and the small riichi mark are not tinted. Leaving the tile, discarding it / losing that type from hand, or hiding the window clears the filters.
- **Visual tenpai hover preview with wait tiles and ron/tsumo han** — on your discard turn, hovering a hand tile whose discard leaves tenpai replaces the plain-text GameTooltip with a mouse-transparent dark-green/gold card above the dock and hand (bottom at y456). Each waiting tile is drawn as a real 48×64 tile face, with that tile's **ron han** and **tsumo han** directly underneath (e.g. `荣和 4番` / `自摸 5番`; no-yaku shows 无役, yakuman shows 役满 or N倍役满). 1–7 waits use one row; 8–13 waits use two rows (7+6 for kokushi 13-sided), all inside the 1024×704 view. The title names the discard and action (`打出 九筒 后听牌` / `立直并打出 九筒 后听牌`), the count shows `可胡 N 种`, and the bottom hints/notes keep the action wording, riichi bonus (+1, or +2 double riichi on a first uncalled turn; ippatsu / ura additional) and hidden-ura note when already riichi. Numbers use the same live hand, visible dora, red fives, current riichi / ippatsu and open/closed yaku calculation as 1.1.6; face-down ura is never counted. Non-tenpai or unavailable-riichi discards, wait-panel tiles and all other tiles keep the normal GameTooltip (打出后不听牌 etc.); Waits that are 无役 for both ron and tsumo are never shown as winning waits or 听牌: an all-no-yaku formal tenpai hides the lower-right panel and rich hover card, mixed hands keep only their real winning waits (e.g. 4m tanyao kept, 1m yaku-less dropped), and hovering a discard that leaves only yaku-less formal tenpai says 打出后无役，不能和牌 instead of 不听牌. A closed kanchan with 荣和 无役 / 自摸 1番 stays visible because tsumo can win. The grey/yellow own-hand highlight is unchanged.
- **Lower-right tenpai wait panel** — once tenpai, whenever the compact lower-right blank-felt slot is not occupied by an action or call dock, a 听牌 panel shows the actual faces of all waiting tiles and a 可胡 N 种 count. One to eight waits use a centered single row; 9–13 waits automatically shrink into two rows, so even 13-sided kokushi fits. Hovering a wait tile shows current-state ron/tsumo han. The panel gives way while a dock is open and returns when it closes, and remains visible on the riichi player's own timeout turn.
- **Local-practice minimize auto-pause** — no separate pause button is added to practice mode. Clicking the existing header minimize button or hiding the window with `/mj` automatically pauses local practice: the short/long consideration clock, AI turns, call windows, bot timers and end-of-hand auto-advance all freeze. Opening the window again resumes from exactly the remaining time, with no long-pool consumed while hidden. Online rooms are unaffected.
- **Readable tiles and dora markers** — bold, enlarged tile faces on a custom table, with a gold "宝" corner badge on every tile that counts as dora (dora, red fives and ura dora on a riichi win). Red fives also keep their red seal.
- **Private call decisions** — other players' call choices no longer show "waiting for other players", "calling", or a countdown. In online games every discard is followed by a host-timed random 1–3 second pause before the call window or the next draw is revealed, so the pause itself does not tell observers whether anyone could call. A call's consideration clock starts only after that reveal, is charged to that player's per-hand long allowance, and is shown only to the player who actually has a call choice.
- **Fresh multi-entropy seeds and unbiased dealing** — every new hand generates a fresh 31-bit seed (1..2147483646) from optional client-side entropy (high-resolution time, system/local/server time, player GUID, realm/name/locale/region/build, `math.random` and a rolling counter) mixed through a text hash and chained Park–Miller rounds. Fisher–Yates shuffling and the random first dealer use rejection sampling instead of modulo so every result is strictly uniform over the stream; deals and the first dealer are no longer clock-only or modulo-biased. The seed is still broadcast with the hand so every client reproduces the same deal for sync/verification; `/mj seed` shows the current seed and hand number. This is well-mixed pseudo-randomness (addon sandbox has no OS CSPRNG), not anti-collusion protection against a malicious host.
- **Soft wood discard click** — every discard, including computer players' discards, plays a short soft wood click through the SFX channel (respects the game sound-effects volume). Since 1.1.4 all sounds carry a +3 dB base boost, and 1.1.5 adds another +3 dB to the discard click alone: the wood click now has +6 dB total versus the source preview (measured mean about −28.3 → −22.3 dB, peak −7.1 → −1.1 dB; no clipping, still headroom). Sound is on by default and can be toggled with the 音效 button at the bottom of the help panel or `/mj sound`; `/mj sound test` previews the click.
- **Final-three-second countdown tick** — for your own discard or call decision only, the last three seconds before the actual timeout deadline play `countdown_tick.mp3` once per second at remaining 3.0 s, 2.0 s and 1.0 s (three ticks total), stopping on timeout or any earlier action. The timing follows the actual deadline (5 s short + remaining long pool), so with a long pool left the ticks sound in the final 3 s of the long countdown rather than at short-5 s expiry; when the pool is exhausted they sound at short 2/3/4 s. In 1.1.9 the clip was raised by **+6 dB** versus 1.1.8 (2.0× gain) with a sample-peak ceiling at 0.95 (−0.45 dBFS; only six samples reach the limiter) and re-encoded at 44.1 kHz stereo 192 kbps; decoded RMS measures about −37.1 → −31.4 dBFS (+5.7 dB), peak about −5.1 → −0.1 dBFS. It uses the SFX channel, respects `/mj sound` and the game SFX slider, remains audible with `/mj voice off` (voice off only disables call voices), and does not double-fire or burst on local-practice pause/resume. Forced auto-tsumogiri turns have no timer and therefore no ticks.
- **VOICEVOX Japanese call voices with automatic race + gender casting** — eight original voice presets announce chi (チー), pon (ポン), kan (カン), riichi (リーチ), ron (ロン) and tsumo (ツモ). The default **auto** mode reads the public in-game race and sex of each seated party/raid character (`UnitRace` / `UnitSex`) and chooses a fitting preset from a 26-race style table: for example Human male → bright young man 玄野武宏, Human female → clear woman 四国めたん; Night Elf female → elegant 九州そら; Gnome male → boyish 白上虎太郎; Gnome female → high ずんだもん; Orc male → calm 雀松朱司; Blood Elf female → 九州そら. All mappings are listed in `docs/VOICES.md` in the repository. No extra network message is needed. If race/sex is unavailable (bot/offline/spectator seat, unknown future race, or a restricted secret value), it falls back to seat rotation: Dealer 玄野武宏, South 四国めたん, West 雀松朱司, North 九州そら. You can override auto with `/mj voice ensemble`, `/mj voice 1`–`8`, or `/mj voice off` (keeping the wood click). The voices are synthesized with VOICEVOX and are original style matches — not official or imitation Blizzard race/character or actor voices. Since 1.1.4 all 48 call clips are regenerated with a shared +3 dB base-gain stage and a soft peak limiter, raising their average mean level from about −14.9 to −12.0 dB while keeping peaks near full scale without hard clipping.
- **Top-right UI zoom** — adjust the whole window from 60% to 150% with the `−` / `UI%` / `+` controls in the header or `/mj scale 80`; click `UI%` to reset to 100%. The percentage is saved across hide/show, adapts automatically to the current resolution's fitting limit (e.g. 148% on 1920x1080, 100% on 1024x768, about 103% on 1366x768) and recomputes on display/UI-scale changes.
- **役种一览 illustrated yaku encyclopedia** — a new button at the bottom of the help panel (or `/mj yaku`) opens a separate 11-page, 41-entry guide covering every implemented yaku, with name, han tag, text description and a complete example hand drawn with the real tile faces (including 15- and 18-tile kan examples). Previous/next buttons wrap around; closing returns to the help panel.
- **Helpful UI** — draggable, position-remembering window, minimap button, rules/help panel, illustrated yaku encyclopedia, result screens with full yaku breakdown, and slash commands.

## Installation

1. Download `RiichiTable-v1.1.16.zip` from the **Files** tab.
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
| Illustrated yaku encyclopedia | Click the "役种一览" button at the bottom of the help panel, or use `/mj yaku` |
| UI zoom | Header `−` / `UI 100%` / `+` buttons (click `UI%` to reset), or `/mj scale 80`–`150` |
| Show current game seed | `/mj seed` |
| Reset saved window position | `/mj reset` |
| Leave current room | `/mj leave` |
| Play a tile | On your turn, click a tile in your hand. While declaring riichi, click a glowing tile; right-click any hand tile to cancel. |
| Call a tile | When choices are offered, click the large button or the whole tile-combination card in the action dock (ron, pon, kan, chi sequence, pass). |
| Leave a game | Red button in the top-right corner, or "离开牌桌" on result screens; a confirmation dialog protects against accidental exits. |
| Sound on/off | `/mj sound`, `/mj sound on`, `/mj sound off`, or the 音效 button at the bottom of the help panel |
| Preview the sound | `/mj sound test` |
| Change call voices | Default is automatic race + gender matching. Click the 语音 button at the bottom of the help panel to cycle modes (自动 → 轮换 → eight voices → 关); or use `/mj voice auto`, `/mj voice ensemble`, `/mj voice 1`–`8`, `/mj voice off`. |
| Preview a call voice | `/mj voice test` |

## Slash commands

- `/mj` or `/riichi` — open or hide the table window
- `/mj help` — open the rules help panel
- `/mj reset` — reset the saved window position
- `/mj leave` — leave the current room immediately
- `/mj sound` — toggle the discard wood-click sound
- `/mj sound on` / `/mj sound off` — explicitly enable or disable sound
- `/mj sound test` — play the sound once as a preview
- `/mj voice` or `/mj voices` — show the current call-voice preset and list the eight numbered voices
- `/mj voice auto` — default: read each seated character's public race and sex and pick an original-style voice from the 26-race table (`docs/VOICES.md`); fall back to seat rotation when unavailable
- `/mj voice ensemble` — ignore race/sex; fixed seat rotation: Dealer 玄野武宏, South 四国めたん, West 雀松朱司, North 九州そら
- `/mj voice 1` … `/mj voice 8` — use that single voice for all calls (override auto)
- `/mj voice off` — turn call voices off (the wood discard click remains under `/mj sound`)
- `/mj voice test` — preview the current voice with ロン
- `/mj yaku` — open the illustrated 11-page yaku encyclopedia
- `/mj scale 80` … `/mj scale 150` — set the window zoom percentage (clamped to 60–150% and the current resolution limit); `/mj scale up`, `/mj scale down`, `/mj scale reset`
- `/mj seed` — show the current hand's broadcast game seed and hand number

## Good to know

- **Multiplayer requires everyone seated at the table to install and enable Riichi Table.** Addon messages cannot be sent in encounters, dungeons, raids, battlegrounds/arenas or other restricted contexts; play from a safe open-world / city area.
- **Trusted groups only:** the host client is authoritative and there is no central server or anti-cheat. Play with friends you trust. Full game state is synced to seated clients so they can display the table and reconnect. Seeds are broadcast to clients for reproducible sync; the addon cannot detect a host that cherry-picks seeds before broadcasting.
- **Rules scope:** implemented abortive draws are 九种九牌, 四风连打, 四家立直 and 四杠散了. Head-bump remains in force. Nagashi mangan (流局满贯) is supported with Tenhou/Mahjong Soul draw-style settlement (replaces noten penalty, mangan tsumo payments with no honba or direct riichi-stick award, dealer continuation follows actual tenpai). Kiriage mangan (切上满贯) and triple-ron abort are not used. See `docs/RULES.md` for exact conditions, timing and settlement details. Consideration countdown is displayed and ticked only for the local player's own decisions; post-riichi forced tsumogiri happens without waiting when no tsumo/ankan choice exists.
- **Discussion of private decisions:** the random post-discard delay hides whether a call is available at the moment of discard and non-claimers see no call UI or clock. If a claim window opens and a human player thinks longer than their fresh 5-second short window, the table waits only within that player's remaining per-hand long allowance; once the allowance is spent, a later call window can last only 5 seconds.
- **Platform:** interfaces 16001 and 12.x as listed in the TOC. This is a fan-made addon and is not affiliated with or endorsed by Blizzard Entertainment. World of Warcraft is a trademark of Blizzard Entertainment.

## Credits and license

- **Code:** MIT License (see `LICENSE` / `LICENSE.txt` inside the zip). Original Lua rules engine, network layer, UI and tools by the Riichi Table contributors.
- **Tile, table and riichi-stick art:** provided by the project owner and bundled with permission; these assets are **not** covered by the MIT license (see `NOTICE.md`).
- **Fonts:** RiichiSans is a subset of Noto Sans SC (Google / Adobe), modified and renamed under the SIL Open Font License 1.1; the full license is bundled as `OFL-NotoSansSC.txt`.
- **Sound:** `UI Click Soft Wood V04` by **zenosounds** — https://freesound.org/people/zenosounds/sounds/885316/ — licensed under **Creative Commons Attribution 4.0 International (CC BY 4.0)**, https://creativecommons.org/licenses/by/4.0/. Bundled as `Media/Sounds/tile_click.mp3` (Freesound high-quality preview; renamed and adapted by +3 dB gain in 1.1.4 plus a further +3 dB click-only gain in 1.1.5 — +6 dB total — re-encoded as MP3 44.1 kHz stereo; source recording otherwise unchanged). This sound is **not** covered by the MIT license; full attribution is in `Media/Sounds/CREDITS.txt`. No endorsement by zenosounds or Freesound is implied. No World of Warcraft voice lines, music or actor voices are bundled.
- **Countdown tick:** `Media/Sounds/countdown_tick.mp3` was supplied by the project owner as `countdown_tick_1s.wav` and transcoded to MP3 44.1 kHz stereo. In 1.1.9 its 1.1.8 mix was raised by **+6 dB** (2.0×) with a sample-peak ceiling at 0.95 (−0.45 dBFS) and re-encoded at 192 kbps nominal; decoded RMS about −37.1 → −31.4 dBFS, peak about −5.1 → −0.1 dBFS. It is used only for the local player's final-three-second consideration ticks; see `Media/Sounds/CREDITS.txt` and `NOTICE.md` section 6.1.
- **VOICEVOX call voices:** synthesized with VOICEVOX CORE 0.17.1 and official voice models 0.17.1. No VOICEVOX software, runtime or `.vvm` model files are bundled; only the generated OGG recordings in `Media/Sounds/Voices/` are included. All 48 recordings carry a shared +3 dB base-gain stage with a soft peak limiter (see `tools/generate_voice_calls.py`). Required credits: **VOICEVOX:玄野武宏**, **VOICEVOX:雀松朱司**, **VOICEVOX:白上虎太郎**, **VOICEVOX:四国めたん**, **VOICEVOX:九州そら**, **VOICEVOX:中国うさぎ**, **VOICEVOX:東北ずん子**, **VOICEVOX:ずんだもん**. VOICEVOX and the respective voice libraries remain the property of their projects and voice providers; no endorsement is implied. Commercial/non-commercial use is permitted under their terms with credit: VOICEVOX terms https://voicevox.hiroshiba.jp/term/ ; Zunko project sound guidelines (四国めたん, 九州そら, 中国うさぎ, 東北ずん子, ずんだもん) https://zunko.jp/con_ongen_kiyaku.html ; VirVox Project terms (玄野武宏, 雀松朱司, 白上虎太郎) https://www.virvoxproject.com/voicevoxの利用規約 . These recordings are Japanese game-call exclamations, not copied from any existing game, anime, actor or voice-actor performance. **No World of Warcraft original voice lines, music, game audio or actor voices are bundled.** They are not official Blizzard race voices and should not be presented as such. Full credits, conditions and the official model terms are bundled as `Media/Sounds/VOICE_CREDITS.txt` and `Media/Sounds/VOICEVOX_MODEL_TERMS.txt`. These voices are **not** covered by the MIT license.
- **Other UI art:** original, programmatically drawn by `tools/generate_assets.py`.

---

## 3. Changelog for versions 1.1.16 / 1.1.15 / 1.1.14 / 1.1.13 / 1.1.12 / 1.1.11 / 1.1.10

### 1.1.16

- **Host-only online global pause:** a top-right 暂停 (host) button toggles to 恢复. Host PauseGame freezes scheduler timeouts/AI/auto-advance/claim windows and blocks actions; guests receive P/heartbeat pause state, cannot see or invoke the button, and see the paused prompt. Resume shifts all host/client deadlines and Table display clocks by the paused duration, preserving the remaining short/long consideration seconds; paused host takeover rebuilds a frozen scheduler and sends a reset clock flag on resume.
- **Tests/docs:** new `ui_online_pause_test.lua` (68 assertions), `network_tests.lua` 438 (+80); full matrix **21 suites, 10,447 assertions**. Added `docs/preview-online-paused.png`; updated README/public mirror, CI test list, RULES §25 and this sheet.

### 1.1.15

- **Score typography unified at 18px:** bottom/top horizontal scores use font size 18; rotated left/right glyphs are 22x11 with 11px top-to-bottom steps (effective 17.8px), replacing the oversized 26x13/13px-step glyphs. Left x434, right x568; start y 329/323/318/312 for 4/5/6/7 glyphs.
- **Six-digit scores verified:** six-digit positive values fit all four seats; a negative six-digit value (-123456 = 7 glyphs, 77px inside the 84px box) fits with the rotated minus first and red tint. Eight glyph slots remain per side.
- **Tests/docs:** `ui_river_test.lua` 378 assertions (+49); full matrix **20 suites, 10,299 assertions**. Updated README/public mirror, RULES §24 and this sheet; previews refreshed.

### 1.1.14

- **Centre side scores rotated top-to-bottom:** left/upstream and right/downstream scores now use a pre-rotated digit atlas (`score_digits.tga`) with textured glyphs instead of newline-stacked/hidden FontStrings; full number reads from top to bottom, including a rotated minus and red/gold/cream state colours. Fixes real-client clipping to the first digit only. Top/bottom scores are unchanged.
- **Tests/docs:** `ui_river_test.lua` 329 assertions (+49); full matrix **20 suites, 10,250 assertions**. Updated README/public mirror, RULES §21/§23 and this sheet; previews refreshed.

### 1.1.13

- **Sideways riichi declaration tile:** the declaration discard turns sideways in the river — top/bottom 28x21 landscape (cw/ccw banks), left/right 28x37 upright portrait — centred in its slot and clear of the stick slots. Tooltip 立直宣言牌 unchanged.
- **Called declaration → next discard sideways:** if another player calls the declaration tile (chi/pon/kan), `Game:doDiscard` marks the riichi player's next discard with `riichiCarry=true`, so it is also sideways (tooltip mentions 被鸣后的下一张). The following discard and an uncalled declaration's next discard stay normal; the carry is not recursive. Existing sound/voice riichi-discard detection keeps using the separate `riichi` declaration flag.
- **Tests/docs:** `game_tests.lua` 4,843 assertions (+16), `ui_river_test.lua` 280 (+45); full matrix **20 suites, 10,201 assertions**. Added `docs/preview-riichi-sideways.png`; updated README/public mirror, RULES §22 and this sheet.

### 1.1.12

- **User-supplied table art + Mahjong Soul-style layout:** the supplied green table (`riichi_table_clean.png`, 704x704 centred, dark side margins) replaces the flat felt and old centre console. Top-left: five dora slots (visible indicators fill leading slots; unused kan-dora slots use warm orange tile-backs) plus 100-point honba / 1000-point riichi-stick icon counters. Centre: all four seat winds (dealer red, active seat highlighted), four scores (left/right vertical), round/hand, remaining wall, honba and sticks. Riichi declarations place a visible 1000-point stick in that seat's supplied slot with a gold backlight (horizontal top/bottom, vertical left/right); leftover carried sticks stack in the bottom slot and match the game total. Rivers refit around the console: top/bottom compact 22x30 tiles, 8 per row x 3 rows; left/right 37x28 sideways tiles, 4 columns x 6, all clear of the stick slots. Existing hand/meld layouts, dock, tenpai panel, hover previews and all rules are unchanged.
- **Tests/docs:** `ui_river_test.lua` 235 assertions (was 163); full matrix 20 suites and **10,140 assertions**. Added `docs/preview-soul-table.png`, refreshed table-related previews; updated README/public mirror, RULES §21 and this sheet.

### 1.1.11

- **Fresh version for the final 1.1.10 build:** plugin code is identical to the final 1.1.10 build (visual tenpai hover card, yaku-less wait filtering, redesigned opponent hands and melds). The version number was bumped only because DD had cached an earlier 1.1.10 artifact without the opponent layout; 1.1.11 makes the update unambiguous on every platform.

### 1.1.10

- **Visual tenpai hover preview:** own-hand hover for a discard that reaches tenpai now shows a centered, mouse-transparent dark-green/gold hover card with real wait tile faces (48×64) and per-wait ron / tsumo han labels beneath each tile, replacing the plain-text GameTooltip for that state. 1–7 waits use one row, 8–13 use two rows (7+6 for 13-sided kokushi); title names the discard/action, 可胡 N 种 count, action hint, riichi bonus and hidden-ura notes are preserved. Other tiles and non-tenpai hovers keep normal tooltips. See the feature list above and `docs/preview-tenpai-hover*.png`.
- **Opponent hand/meld layout:** top one upright hand row with melds in their own row below; left/right sideways single-column hands with sideways meld columns on the river side; extreme 14-back and 16-kan layouts fit without wrapping.
- **Yaku-less formal waits filtered:** `Game:getWaitSummaries` keeps only waits with at least one yaku on ron or tsumo, records `omittedNoYaku` / `noYakuOnly`, and the 听牌 panel, rich hover card and wait count show only winnable waits. All-no-yaku formal tenpai hides the panel/card and a no-yaku-only discard hover explains 打出后无役，不能和牌; mixed hands drop no-yaku waits while a tsumo-only closed kanchan remains.
- **Tests/docs:** `ui_tenpai_test.lua` 245 assertions (was 216), `tenpai_tests.lua` 46 (was 33), `ui_hover_test.lua` 666 assertions (was 281); full matrix 20 suites and **10,062 assertions**. Added `preview-opponent-hands.png` and `preview-tenpai-hover-mixed.png`, refreshed all table-related previews; updated README/public mirror, RULES §12/§18/§19 and this sheet.

### 1.1.9

- **Countdown tick +6 dB:** `Media/Sounds/countdown_tick.mp3` was remastered from the 1.1.8 clip with a +6 dB (2.0×) gain stage and a sample-peak ceiling of 0.95 (−0.45 dBFS; only six of 88,200 stereo samples reach the limiter), then re-encoded as 44.1 kHz stereo 192 kbps MP3 (1.000 s). Decoded RMS rises about −37.1 → −31.4 dBFS (about +5.7 dB) and peak about −5.1 → −0.1 dBFS. `Sound.COUNTDOWN_GAIN_DB = 6.0` records the baked gain; timing and own-turn-only behavior are unchanged.
- **River reading order fixed for every owner:** left/upstream neighbour (上家) now fills each landscape-tile column top-to-bottom on screen with the partial outer column top-aligned; top/opposite player now fills each horizontal row screen right-to-left (their own left-to-right); right neighbour stays bottom-up/bottom-aligned and the bottom player stays screen left-to-right. All rivers still start against the table centre and extend outward; sizes, rotated atlas banks, counts and markers are unchanged.
- **Tests/docs:** `ui_river_test.lua` 161 assertions, `countdown_tick_tests.lua` 139 assertions, full matrix 20 suites and **9,535 assertions**; updated CREDITS/NOTICE, README/public mirror, RULES sections 5/6/14/17, this sheet and regenerated previews.

### 1.1.8

- **Forced riichi tsumogiri no longer waits:** `Game:isForcedRiichiTsumogiri(seat)` detects a riichi draw whose only legal action is discarding the freshly drawn tile (no tsumo, no legal ankan). On the host's next tick `_HostTick` immediately discards it as tsumogiri without opening `turnDeadline` or a ThinkClock entry, so the countdown never appears and no short/long time is consumed. If tsumo or a legal ankan is available the turn still waits on the 5 s short + remaining 20 s long pool, both remain manual clicks, and timeout still discards only the drawn tile (never auto-tsumo or auto-ankan). The forced-turn hint is 立直 · 自动摸切 with no timer; choice turns keep 立直 · 超时自动摸切.
- **Own-turn-only countdown:** the lower-left / wide-dock short/long timer now appears only on the local player's discard turn or own pending claim response. Computer turns, other human turns, other players' call windows and discardPause show no timer text, no expired red state and no tick sound. Other humans' ThinkClock entries are still tracked silently by `Table:ObserveDecision` so their later per-hand pools stay accurate.
- **Countdown tick audio:** added `Media/Sounds/countdown_tick.mp3` (from `countdown_tick_1s.wav`, transcoded with ffmpeg to 44.1 kHz stereo MP3, no gain/waveform changes; credits + NOTICE + packaging check updated). During the final three seconds before the local player's own discard/claim deadline it plays once per second at remaining 3.0 / 2.0 / 1.0 s, exactly three times, stopping on timeout or earlier action. Timing is tied to the actual deadline (short + remaining long pool): with a long pool left the ticks occur at the end of the long countdown, not at short-5 s expiry; with an exhausted pool they occur during short 2/3/4 s. Uses SFX, respects `/mj sound`, stays audible with `/mj voice off`, and does not replay/burst after local-practice pause/resume.
- **Tests/docs:** added `countdown_tick_tests.lua` (138 assertions) and updated UI expectations; full matrix 20 suites, 9,527 assertions. Updated help, README/public mirror, RULES sections 5/11/14/16, CHANGELOG, NOTICE, credits and refreshed previews.

### 1.1.7

- **Nagashi mangan (流局满贯 / 流し満貫):** established at exhaustive draw only when a seat has at least one discard, every tile in its own river is a terminal or honour (1/9 or honour; red fives and simples disqualify), and none of its discards was called by another player. The player's own calls/melds, hand shape, tenpai and furiten are irrelevant; abortive draws never count. `Game:isNagashiMangan` exposes the check.
- **Settlement:** Tenhou / Mahjong Soul draw-style payment as a mangan tsumo: non-dealer 8,000 (4,000 from dealer + 2,000 from each other non-dealer), dealer 12,000 (4,000 from each). Multiple winners settle independently and net against each other. It replaces the noten penalty entirely, adds no honba and leaves riichi sticks on the table; dealer continuation still depends on the dealer's actual tenpai and honba updates as on a normal exhaustive draw. Tobi is checked after payment. Result data adds nagashi / nagashiSeats / nagashiDetails; deltas and scoresAfter are net.
- **Result screen / previews:** displays 流局满贯 title, winner/tenpai counts, winner names, 满贯自摸清偿 summary, payment note (no honba, sticks retained, multi-winner netting), and 流满 tags with net deltas. Ordinary exhaustive and abortive result screens are unchanged. Added docs/preview-nagashi.png and docs/preview-nagashi-multi.png.
- **Tests:** added tests/nagashi_tests.lua (127) and tests/ui_nagashi_test.lua (35); full offline matrix is now 19 suites and 9,383 passing assertions. The legacy ordinary-draw game test fixture now includes a prior simple discard so it remains a normal exhaustive draw. Help panel, README, docs/RULES.md (section 15) and these notes updated.

### 1.1.6

- **Automatic riichi tsumogiri on timeout:** after declaring riichi, each subsequent own draw still runs the normal 5-second short consideration plus the remaining per-hand 20-second long pool. When the countdown expires, the freshly drawn tile is automatically discarded (tsumogiri). Tsumo and legal ankan remain manual clicks and are never auto-selected by timeout; the riichi turn hints and footer now explain this. Tests cover both a winning draw and an ankan opportunity, including a partially spent long pool.
- **Tenpai wait + han hover preview:** hovering a hand tile whose discard leaves tenpai lists all waiting tiles and per-wait ron/tsumo han, with no-yaku and yakuman labels, riichi / double-riichi bonus note, and no hidden ura dora leak. New Game helpers: getDiscardWaitInfo, getWaitSummaries, getTenpaiInfo; tooltip scoring runs lazily only for the hovered tile.
- **Lower-right tenpai wait panel:** shows actual wait tile faces and 可胡 N 种 in the blank compact dock slot whenever no action/call dock occupies it; 1–8 waits one row (24×32), 9–13 waits two rows (20×27); wait tile tooltips include current-state han. Preview images added: preview-tenpai.png, preview-tenpai-turn.png, preview-tenpai-many.png.
- **Local-practice minimize auto-pause:** existing header minimize or /mj hide pauses; /mj or window show resumes with all host, bot, claim, auto-advance, discard-pause and UI timer anchors shifted by the hidden duration. No new pause button; online rooms unchanged.
- **Tests:** added tenpai_tests (33), practice_pause_tests (76), ui_tenpai_test (113), ui_practice_pause_test (51); full offline matrix now 9,221 assertions across 17 suites, all passing.

### 1.1.5

- **Discard wood click gets an extra +3 dB by itself:** on top of the +3 dB shared boost from 1.1.4, `tile_click.mp3` was raised by another +3 dB and re-encoded (total +6 dB vs the original Freesound preview). Measured mean volume is about −22.3 dB (was −25.3 dB in 1.1.4, source −28.3 dB) and peak about −1.1 dB (was −4.1 dB, source −7.1 dB), so the click is clearly more present without clipping. The 48 VOICEVOX call clips are unchanged from 1.1.4 (still +3 dB).
- `Sound.DISCARD_EXTRA_GAIN_DB = 3.0` and `Sound.DISCARD_TOTAL_GAIN_DB = 6.0` document the click-only treatment; credits updated to describe the total +6 dB adaptation. Sound tests are now 255 (8,948 offline assertions total).

### 1.1.4

- **All sound effects have a louder base level (+3 dB):** WoW's `PlaySoundFile(path, channel)` offers no per-sound volume argument, so the shared +3 dB master gain is baked into the bundled audio. The wood discard click was re-mastered with +3 dB gain and re-encoded (mean about −28.3 → −25.3 dB, peak −7.1 → −4.1 dB). All 48 VOICEVOX call clips were regenerated with a +3 dB base-gain stage and a soft peak limiter: measured average mean level rose from −14.9 to −12.0 dB (+2.9 dB), peaks stay around full scale without hard clipping. Playback still uses the client SFX channel, respects the game's effects volume slider, and keeps the existing `/mj sound` and `/mj voice` toggles/modes.
- Updated `tools/generate_voice_calls.py`, `Sound.BASE_GAIN_DB`, `Media/Sounds/CREDITS.txt` (CC BY 4.0 modification notice), `Media/Sounds/VOICE_CREDITS.txt`, `NOTICE.md`, README and `docs/RULES.md`; sound tests now 254 (8,947 total offline assertions).

### 1.1.3

- **All four rivers now start against the table centre and extend outward:** top now fills its lowest/center-side row first (y230) and grows upward toward the top player; bottom fills its highest/center-side row first (y440) and grows downward toward the bottom hand; side rivers continue to fill the centre-side inner column before the outer column. This matches standard riichi placement of pushing discards toward the centre first.
- **Own-hand hover assistance:** hovering your own hand tile marks every copy of that tile type in all discard rivers and exposed melds grey (desaturated, 0.66 grey tint), and adjacent ranks in the same number suit pale yellow (1.00 / 0.94 / 0.62 tint). Neighbours wrap within each suit (1↔9), so hovering 1m shows 1m grey and 9m + 2m pale yellow across all rivers and melds; red and normal fives count as the same type; honours have no adjacent yellow tiles. Hand tiles, dora indicators/badges and riichi marks are untouched. Leaving the tile / losing it from hand / hiding the window clears the tint.
- **Tests / previews:** added `tests/ui_hover_test.lua` (281 assertions) and expanded `tests/ui_river_test.lua` to 154 assertions (total 8,946 offline assertions), plus an offline `docs/preview-hover.png` and refreshed table/dock previews (simulated UI renders, not in-game screenshots).

### 1.1.2

- **Side rivers now actually look sideways:** left/right neighbour river tiles are rendered as 37×28 landscape tiles rotated 90° (left neighbour clockwise, right neighbour counter-clockwise, mirrored toward their seats) instead of upright portrait tiles. Even a single column of six or fewer discards is now clearly sideways. The rotated cells are baked into a new pre-rotated atlas, `Media/tiles_river.tga` (1024×512; clockwise and counter-clockwise banks), generated reproducibly from `tiles.tga` by `tools/build_river_atlas.py`; top/bottom rivers and every other tile usage stay upright.
- **Inner column first, bottom-up, bottom-aligned outer column:** side rivers fill the center-side inner column first from the bottom upward, then the outer column from its bottom upward. Eleven discards therefore show as an inner full 6-tile column plus an outer bottom-aligned 5-tile column, matching the reference perspective; up to 24 discards (four columns) fit between the player panels and the center console. Dora corner badges and the small riichi mark remain upright overlays.
- **Tests / previews:** expanded `tests/ui_river_test.lua` to verify the landscape dimensions (37×28 vs 28×37 for horizontal rivers), the rotated atlas bank used by each side, inner-first bottom-up positions, bottom alignment and marked-discard order; 148 side-river assertions (8,659 offline assertions overall). Offline table/dock preview images refreshed (simulated UI renders, not in-game screenshots).

### 1.1.1

- **Fixed the long-consideration clock to be a per-hand total:** each human seat now has one 20-second long allowance for the whole hand, shared across all of that seat's discard turns and call windows. Every decision still starts with a fresh 5-second short window; only time beyond that short window is deducted. For example, an 8-second decision uses 3 seconds (17 left), then an 11-second decision uses 6 seconds (11 left); once the 20 seconds are spent, later decisions in that hand get only the 5-second short clock. The full 20 seconds return on the next hand's redeal. Time used does not reset every turn. Auto-seats / bots keep their own quick timers; multiple human claimants each get an independent deadline based on their own pool; host migration starts a fresh pool for the current hand.
- **Moved and enlarged the remaining-time display:** the 24 px bold, left-aligned countdown card now sits on the lower-left felt above your player panel (with a subtle dark gold-edged background). It stays visible with the compact 1–2 choice dock; with the wide dock, a 24 px bold countdown sits at the left end inside the dock and buttons clear it. Compact docks no longer show a small internal timer; short is cream, long orange, expired red, and an exhausted seat shows `短考 0.0s` rather than a new long phase.
- **Side-style rivers for left/right neighbours:** both side rivers are two columns of six, filled bottom-up in the outer column first with a partial second column bottom-aligned. Eleven discards therefore show as 6 + 5 aligned at the bottom, with discard 1 at the bottom of the outer column and discard 7 at the bottom of the next column. The two sides mirror each other; horizontal top/bottom rivers are unchanged.
- Updated the in-game help text, `docs/RULES.md`, tests, and offline preview renders (not in-game screenshots).

### 1.1.0

- **Fresh multi-entropy seeds and unbiased dealing:** every hand now draws a new seed in 1..2147483646 from mixed optional client entropy (high-resolution/system/server time, GUID, realm/player/locale/region/build, eight math.random draws and a rolling counter), instead of relying only on `math.random`. Fisher–Yates and first-dealer selection use rejection sampling to eliminate modulo bias. Seeds are still broadcast for deterministic sync; `/mj seed` displays the current seed. Not an OS CSPRNG and not anti-collusion.
- **Top-right UI zoom:** `−` / `UI%` / `+` in the header adjust the whole window 60–150% (10% steps; `/mj scale 80` for any integer), capped by the current resolution (e.g. 148% max at 1920x1080, 100% at 1024x768, about 103% at 1366x768); click `UI%` to reset; saved across hide/show and recalculated on resolution/UI-scale events.
- **Abortive draws and double yakuman:** added 九种九牌 with a table action-dock button and bot-safe protocol action, 四风连打, 四家立直 and 四杠散了 with fourth-kan precedence rules; abortive draws pay no noten penalty, repeat the dealer and add honba. 大四喜, 四暗刻单骑, 纯正九莲宝灯 and 国士无双十三面 are double yakuman and all yakuman multipliers stack; kazoe stays single. Head-bump is kept; nagashi mangan, kiriage mangan and triple-ron abort remain excluded.
- **役种一览:** help-panel button and `/mj yaku` open an 11-page, 41-entry panel with names, han tags, descriptions and complete tile examples, including kan hands; wrap-around page buttons and close back to help. Added `docs/RULES.md`, `docs/preview-yaku.png`, `docs/preview-yaku-fourkans.png`, and `tests/yaku_tests.lua`.

### 1.0.9

- **Automatic race + gender voice casting:** the voice mode now defaults to `auto`. The addon reads the public in-game race and sex of seated party/raid characters (`UnitRace` / `UnitSex`) and picks a fitting voice from the eight VOICEVOX presets. The table covers 26 race families with separate male/female choices in `docs/VOICES.md`; for example Human male → 玄野武宏, Human female → 四国めたん, Night Elf female → 九州そら, Gnome male → 白上虎太郎, Gnome female → ずんだもん, Orc male → 雀松朱司, Blood Elf female → 九州そら. No extra network traffic is added. Bots, spectators not in the group, offline seats, unknown future races and restricted secret values fall back safely (seat rotation or a gender-appropriate voice). This is an original style mapping, not an official Blizzard race voice or actor imitation.
- Manual overrides remain available: `/mj voice auto`, `/mj voice ensemble`, `/mj voice 1`–`8`, `/mj voice off`, `/mj voice test`. The help-panel 语音 button cycles 自动 → 轮换 → the eight voices → 关 → 自动 and starts as 语音：自动. Voice files and required VOICEVOX credits are unchanged.

### 1.0.8

- **VOICEVOX Japanese call voices:** eight selectable presets call chi (チー), pon (ポン), kan (カン), riichi (リーチ), ron (ロン) and tsumo (ツモ). Default ensemble mode rotates four voices by seat: Dealer 玄野武宏, South 四国めたん, West 雀松朱司, North 九州そら. You can also choose one voice for all calls, cycle the cast, or turn call voices off while keeping the wood discard click.
- Added the **语音** help-panel button (cycles presets) and `/mj voice`, `/mj voice 1`–`8`, `/mj voice ensemble`, `/mj voice off`, `/mj voice test` slash commands; the setting is saved in SavedVariables. A riichi declaration uses the riichi voice instead of stacking the wood tap under it, and the wooden tap returns when voices are off.
- Full credits: **VOICEVOX:玄野武宏**, **VOICEVOX:雀松朱司**, **VOICEVOX:白上虎太郎**, **VOICEVOX:四国めたん**, **VOICEVOX:九州そら**, **VOICEVOX:中国うさぎ**, **VOICEVOX:東北ずん子**, **VOICEVOX:ずんだもん** — synthesized with VOICEVOX CORE 0.17.1 and official models 0.17.1; no software or models are bundled. Required credits, terms links and conditions are in `Media/Sounds/VOICE_CREDITS.txt`; the official model terms are in `Media/Sounds/VOICEVOX_MODEL_TERMS.txt`. No WoW game voice lines, music or actor voices are used; these are not official Blizzard race voices.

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
- 自动配音只读取客户端公开的 `UnitRace` / `UnitSex`，不新增网络同步；读不到时自动回退轮换。种族映射只是原创风格匹配，不要宣称为暴雪官方声线或演员模仿；完整 26 族表见 `docs/VOICES.md`，修改映射只需改 `Sound.RACE_VOICES`。
- 不要直接使用 WoW 客户端原声、角色台词、游戏音乐或模仿特定 WoW 配音演员；本版语音是 VOICEVOX 合成，不是 WoW 原版，也不是暴雪官方种族配音。
- VOICEVOX 的要求是**保留署名**：项目说明/README/在线 Credits 必须出现 `VOICEVOX:玄野武宏`、`VOICEVOX:雀松朱司`、`VOICEVOX:白上虎太郎`、`VOICEVOX:四国めたん`、`VOICEVOX:九州そら`、`VOICEVOX:中国うさぎ`、`VOICEVOX:東北ずん子`、`VOICEVOX:ずんだもん`；不署名商用在部分条款下需另行付费/申请。`Media/Sounds/VOICE_CREDITS.txt` 与 `VOICEVOX_MODEL_TERMS.txt` 必须随 zip 分发。
- VirVox（玄野武宏、雀松朱司、白上虎太郎）与ずん子PJ（四国めたん、九州そら、中国うさぎ、東北ずん子、ずんだもん）允许商用/非商用但各有禁止用途（政治/宗教、虚假信息、侵权、名誉损害等）；本项目为免费非政治麻将插件，不要拿语音去制作政治/虚假/侵权内容。青山龍星因商业/事业主事前申请条件未纳入。
- 1.1.16 更新：多人对局房主专属「暂停」按钮，点击后全局暂停所有客户端（AI、超时、自动摸切、自动切局、计时、操作台与手牌点击），按钮自动切换为「恢复」；再次点击恢复并按暂停时长顺延所有截止时间与显示计时（不消耗短考/长考）。客人无按钮、仅显示等待恢复；房主掉线时新宿主继承暂停并在恢复时重置各家显示计时；本地练习不显示该按钮。新增 ui_online_pause_test 68项，network_tests 438项，全套21套10,447项通过。
- 1.1.15 更新：四家中央分数统一为18px粗体（上下 FontString 18；左右旋转字形22×11、步距11px，左x434/右x568），修正左右偏大问题；验证六位正分与负六位（-123456，7个字形77px）在四家都完整显示，负号旋转居首并染红。ui_river_test 378项，全套20套10,299项通过。
- 1.1.14 更新：中央控制台左右两家（上家/下家）的整串分数改为预旋转数字图集 `score_digits.tga`，顺时针横置、从上往下读，支持负号/负分红/行动金/普通米白；不再使用 FontString 换行或自定义字段，修复真机只显示首位“2”的问题。ui_river_test 329项，全套20套10,250项通过。
- 1.1.13 更新：立直宣言牌横摆——上下牌河变 28×21 横牌、左右牌河变 28×37 竖牌，居中并避开立直棒槽；若宣言牌被吃/碰/杠，立直者下一张舍牌也横摆（riichiCarry），再下一张恢复；tooltip 注明宣言牌/被鸣后下一张。新增 preview-riichi-sideways.png，game_tests 4,843 项、ui_river_test 280 项，全套 20 套 10,201 项通过。
- 1.1.12 更新：使用提供的绿色牌桌素材（table_soul.tga）与雀魂式布局：左上角宝牌指示牌（最多5个槽位，未翻开的杠宝牌显示橙色牌背）及本场/供托计数，中央显示四家座风与分数、当前局数、余牌、本场/供托；立直时在对应座位的牌河侧摆出1000点立直棒并加金色底光，流局留下的供托棒叠在下方槽位；牌河围绕新控制台重新排布并避开立直棒槽。新增预览 preview-soul-table.png，ui_river_test 235项，全套20套10,140项通过。
- 1.1.11 更新：仅提升版本号以避开 DD 对 1.1.10 的旧构建缓存，插件运行时代码与最终 1.1.10（`fe0bc1c`）完全一致，包含图形听牌悬停卡、无役形式听牌过滤、对手手牌 / 副露重排的全部内容；测试仍为 20 套 10,062 项通过。
- 1.1.10 更新：无役不能和牌的形式听牌不计入「可胡」也不显示听牌/等待牌——全无役时隐藏面板与悬停卡，手牌悬停改为「打出后无役，不能和牌」；混合听牌只保留能胡的牌（如保留断幺九 4m、去掉无役 1m），门清坎张仅自摸有役时继续显示。听牌时悬停手牌的纯文字提示改为图形化「听牌预览」卡：每个所听牌种以真实牌面（48×64）展示，牌下分别标注荣和番数与自摸番数；1–7 种单行、8–13 种两行（国士十三面 7+6）；保留可胡种数、动作提示、立直 +1 / 两立直 +2、一发与里宝牌说明，已立直时不泄露里宝牌；非听牌与不可立直仍显示原文字提示。对手手牌与副露重新布局：上家 / 下家改为与牌河同向的横放牌背单列，对家副露移到手牌下方牌河侧单行，上/下家副露放到靠牌河一侧的横放单列，均不换行（4 杠 16 张与 14 张庄家手牌也放得下）。新增预览 preview-tenpai-hover.png / preview-tenpai-hover-many.png / preview-tenpai-hover-mixed.png / preview-opponent-hands.png；ui_tenpai_test 245 项、tenpai_tests 46 项、ui_hover_test 666 项，总计 20 套 10,062 项通过。
- 1.1.9 更新：①倒计时提示音 `countdown_tick.mp3` 较 1.1.8 提高 **+6 dB**（2.0 倍线性增益），以 −0.45 dBFS 峰值上限限幅防削波（仅 6/88,200 采样触及上限）并以 44.1 kHz 立体声 192 kbps 重编码；解码实测 RMS 约 −37.1 → −31.4 dBFS（约 +5.7 dB），峰值约 −5.1 → −0.1 dBFS；最后 3 秒、仅自己回合与静音规则不变。②牌河改为每家视角从左往右：上家（左）每列屏幕上**从上往下**摆、外侧第二列顶部对齐；下家（右）保持从下往上、外侧底部对齐；对家（上）每行屏幕右→左（首张在最右）；自己（下）保持屏幕左→右。仍先贴桌心向外，牌面尺寸/旋转/上限/标记不变。测试更新 161+139 项，总计 20 套 9,535 项通过。
- 1.1.8 更新：修复立直后自动摸切仍要等倒计时——摸牌后若无可自摸也无合法暗杠，宿主立即摸切刚摸到的牌，不显示、不建立也不消耗短考/长考；有自摸或合法暗杠可选时仍照常等待，自摸/暗杠必须手点，超时仍只摸切刚摸到的牌。左下/宽操作台短考·长考倒计时只在**自己出牌回合或自己的未处理鸣牌响应**显示，电脑与其他真人回合不显示任何倒计时、也不播放提示音（其他人的长考池仍静默记录）。新增倒计时提示音 `countdown_tick.mp3`（由提供的 `countdown_tick_1s.wav` 无增益转码）：只在本地玩家自己的出牌/鸣牌决策**实际截止**前最后 3 秒，剩余 3.0 / 2.0 / 1.0 秒各响一声共 3 声；长考池仍有剩余时在长考剩余最后 3 秒响（不会在短考将尽时提前响），短考池耗尽时在短考 2/3/4 秒响；超时、提前操作、静音或暂停恢复后不重复不补发。测试新增 138 项，总计 20 套 9,527 项通过。
- 1.1.7 更新：补上流局满贯（天凤 / 雀魂式）：荒牌流局时自己牌河弃牌全为幺九牌且均未被鸣即成立；自己的鸣牌/手牌形状/听牌与否不影响，途中流局不成立，被鸣过的弃牌取消资格。每名成立者按满贯自摸收点（子 8000：庄 4000+另两家各 2000；庄 12000：三家各 4000），多人成立分别结算并相抵；替代听牌料、不计本场棒、立直供托保留；庄家是否连庄仍按实际听牌决定。结算画面新增「流局满贯」标题、成立者、流满标签与净收支。新增测试 127+35 项，总计 19 套 9,383 项通过；新增预览 preview-nagashi.png / preview-nagashi-multi.png。
- 1.1.6 更新：立直后仍走 5 秒短考 + 本局剩余 20 秒长考，倒计时到期自动摸切刚摸到的牌，自摸/暗杠仍需手点，超时不会自动和牌或开杠（UI 提示「立直 · 超时自动摸切」）。听牌悬停提示列出所听牌与每种牌的荣和/自摸番数，可立直时注明立直 +1 / 两立直 +2，不泄露未翻开的里宝牌；听牌后右下空白区显示真实牌面的等待面板（1–8 张单行、9–13 张双行），有操作台时让位。单机练习不设单独暂停按钮：用右上角「—」或 /mj 收起即自动暂停全部计时/电脑行动/结算推进，重新打开从原剩余时间继续，在线房间不受影响。新增 4 个测试文件共 273 项断言，总计 9,221 项通过；新增预览 preview-tenpai.png / preview-tenpai-turn.png / preview-tenpai-many.png。
- 1.1.5 更新：出牌木击声再单独 +3 dB（叠加 1.1.4 的 +3 dB 后相对源录音共 +6 dB；均值约 −22.3 dB、峰值约 −1.1 dB，无削波）；48 条语音保持 +3 dB 不变。
- 1.1.4 更新：全部音效基础响度提高约 +3 dB（木击声经 ffmpeg +3 dB 重新母带并编码为 MP3；48 条 VOICEVOX 语音用生成脚本的 +3 dB 母带增益与软限幅重新生成；平均 mean 从约 −14.9 到 −12.0 dB）；仍走 SFX 通道并受游戏音效滑杆控制；`CREDITS.txt` / `NOTICE.md` 已按 CC BY 4.0 注明木击声被修改。
- 1.1.3 更新：四家牌河全部改为先贴桌心再向各自方向延伸（对家第一行贴桌心 y230 向上，自己第一行贴桌心 y440 向下；左右仍内侧列先填）；新增手牌悬停辅助：悬停自己手牌时，所有牌河与公开副露中同牌种变灰（去色+灰），同花色循环旁张（1↔9）变淡黄；字牌只灰同字牌；手牌本身、宝牌指示牌/角标、立直标记不受影响。
- 1.1.2 修复：上家 / 下家牌河真正横放——牌面旋转 90° 成 37×28 横牌（左家顺时针、右家逆时针，镜像面向各自座位；使用新 `Media/tiles_river.tga`，按 `tools/build_river_atlas.py` 从 `tiles.tga` 派生）；布局改为靠桌心内侧列先填、每列自下而上，外侧第二列从底部对齐。即使只有一列 1～6 张也明显是侧向横牌。自己 / 对家与其余牌面保持原竖向图集。
- 1.1.1 修复：长考改为每名真人「本局总计」20 秒共享池（每次决策先有全新 5 秒短考，仅超时部分扣池；用尽后本手只剩 5 秒短考；下一局重新发牌恢复 20 秒，不再每轮恢复）；剩余时间显示改为左下 24px 粗体计时卡，宽操作台时在台内左侧；上家 / 下家牌河改为 2 列×6 自下而上、第二列底部对齐并按左右镜像。
- 1.1.0 规则：新增九种九牌 / 四风连打 / 四家立直 / 四杠散了；不付听牌料、庄家连庄且本场 +1、供托保留。多倍役满=大四喜、四暗刻单骑、纯正九莲宝灯、国士十三面各双倍并可按倍率叠加；累计役满仍单倍。头跳保留；不设流局满贯、切上满贯、三家和。
- 随机性：每手用客户端多源熵混出新的 31 位种子，Fisher–Yates 与庄家采用拒绝采样；种子仍随开局广播，客户端可复现校验。插件沙箱无 OS CSPRNG，也防不了恶意房主，别夸大成密码学随机或防作弊。
- 界面缩放：右上角 − / UI% / +，60–150%，受当前分辨率可容纳上限限制；默认按分辨率自动适配，持久化到 SavedVariables；`DISPLAY_SIZE_CHANGED` / `UI_SCALE_CHANGED` 重新夹紧。实机视觉截断仍需用户测试。
- 役种一览：玩法面板新增按钮 / `/mj yaku`，11 页 41 项，全部已实现役种与完整牌型；预览 docs/preview-yaku.png 与 preview-yaku-fourkans.png（离线渲染，非实机截图）。
