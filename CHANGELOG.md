# Riichi Table — Changelog

## 1.1.0 (2026-12-25)

- **Fresh multi-entropy seeds & unbiased dealing:** every new hand mixes optional client entropy (GetTime / GetTimePreciseSec / debugprofilestop / time / GetServerTime / GetSystemTime / GetLocalTime / UnitGUID / realm / player / locale / region / build / eight math.random draws / rolling counter) through Util.hashText + chained Park–Miller rounds into a seed in 1..2147483646. Fisher–Yates and the first-dealer draw now use rejection sampling (uniformInt) instead of modulo, so outcomes are strictly uniform over the 31-bit stream. The seed is still broadcast for deterministic sync; `/mj seed` shows it. This is engineered pseudo-randomness, not an OS CSPRNG or anti-collusion protection.
- **Top-right UI zoom:** header controls `−` / `UI 100%` / `+`, adjustable 60–150% (10% steps; any integer via `/mj scale 80`), capped by what the current resolution can fit; click `UI%` to reset. Saved in `db.uiScale`, persists across hide/show, auto-adjusts on DISPLAY_SIZE_CHANGED / UI_SCALE_CHANGED, and scales the whole window (table, help, yaku panel, results). `/mj scale up|down|reset` also works.
- **Abortive draws:** 九种九牌 (first uninterrupted turn, 14 tiles with 9+ terminal/honor types; action-dock button, protocol action `q`, bots ignore it), 四风连打, 四家立直, and 四杠散了 (fourth kan across 2+ players; chankan/rinshan tsumo/discard ron take precedence, the fourth-kan discard allows ron only, no ron → abort; one player's four kans continue to 四杠子 with no fifth kan). All abortive draws pay no noten penalty, leave scores unchanged, keep riichi sticks, repeat the dealer and add honba (+1).
- **Double & stacked yakuman:** 大四喜, 四暗刻单骑, 纯正九莲宝灯 and 国士无双十三面 each count double; multiple yakuman sum their multipliers (e.g. 大四喜 + 字一色 + 四暗刻单骑 = 5倍役满); kazoe yakuman remains single. Result overlays list each multiplier.
- **役种一览 yaku encyclopedia:** new help-panel button and `/mj yaku` open a separate 11-page, 41-entry panel with names, han tags, descriptions and complete tile examples drawn with the real tile atlas (including the 15- and 18-tile kan examples). Previous/next wrap around; close returns to help; hiding the window closes it. Added `docs/RULES.md`, preview images, and `tests/yaku_tests.lua` validating every example shape.
- **Tests:** 192 core, 4827 game, 358 network, 253 sound, 113 boot/UI, 1464 yaku data tests plus existing bot/UI suites, syntax and packaging checks. Not yet verified on a live WoW client (UI zoom rendering and in-game rule play need real-client confirmation).

## 1.0.9 (2026-12-25)

- **Automatic race + gender voice casting:** the default voice mode is now `auto`. The addon reads the public in-game race and sex of seated party/raid members (`UnitRace` / `UnitSex`) and picks one of the eight VOICEVOX voices as an original style match; see `docs/VOICES.md` for the full 26-race table. No extra network messages are needed. Bots, spectators, offline seats, unknown future races and restricted secret values fall back to seat rotation (or a gender-appropriate voice). This is not an official Blizzard race voice or actor imitation.
- Manual overrides remain: `/mj voice auto` (default), `/mj voice ensemble`, `/mj voice 1`–`8`, `/mj voice off`, `/mj voice test`. The help-panel 语音 button now cycles 自动 → 轮换 → the eight voices → 关 → 自动, and starts as 语音：自动.
- Added `docs/VOICES.md` and tests for all race/sex combinations, App UnitRace/UnitSex reading, fallbacks and manual overrides. No audio files or VOICEVOX credits changed.

## 1.0.8 (2026-12-25)

- **VOICEVOX Japanese call voices:** eight selectable voices now call chi (チー), pon (ポン), kan (カン), riichi (リーチ), ron (ロン) and tsumo (ツモ). Default ensemble mode gives each seat a different voice (Dealer: 玄野武宏, South: 四国めたん, West: 雀松朱司, North: 九州そら); choose one voice for every call, rotate the cast, or turn call voices off while keeping the wood discard click.
- Added the **语音** button to the help panel footer (cycles the presets) and `/mj voice` (show list), `/mj voice 1～8`, `/mj voice ensemble`, `/mj voice off`, `/mj voice test` commands. The setting is saved.
- Calls are synthesized with VOICEVOX CORE/models 0.17.1; only generated OGG audio is bundled, with required VOICEVOX and per-character credits in `Media/Sounds/VOICE_CREDITS.txt` and official terms in `Media/Sounds/VOICEVOX_MODEL_TERMS.txt`. The list includes 玄野武宏, 雀松朱司, 白上虎太郎, 四国めたん, 九州そら, 中国うさぎ, 東北ずん子 and ずんだもん. No WoW game voice or actor imitation is used.
- A riichi declaration plays the riichi voice instead of stacking the wood tap under it on the same SFX channel; voices off restores the tap.

## 1.0.7 (2026-12-25)

- **Soft wood discard sound:** every discard, including computer players' discards, now plays a short soft wood click. Sound cues are derived only from resolved public game state, so no sound leaks a private call decision.
- Sound is on by default and plays through the client SFX volume. Toggle it with the **音效** button at the bottom of the help panel, or with `/mj sound`; use `/mj sound on`, `/mj sound off`, and `/mj sound test` to preview.
- Sound credits: "UI Click Soft Wood V04" by zenosounds, licensed under CC BY 4.0; full attribution is bundled in `Media/Sounds/CREDITS.txt` and `NOTICE.md`.
- Packaging now includes `.mp3`/`.ogg` sound assets and their credits; CI runs the new offline sound tests.

## 1.0.6 (2026-12-24)

- Random first dealer; private call decisions with random post-discard delay; large floating action dock; 5-second short + 20-second long consideration clocks; larger tile faces, dora badges and call-combination cards; bot-echo freeze fix.

## 1.0.5 and earlier

- 1.0.5: floating large action dock replacing the cramped bottom call strip; compact right-felt and wide layouts.
- 1.0.4: bot-echo freeze fix, 5 + 20 second human clocks, gold dora badges, bolder enlarged tiles, tile-combination call cards.
- 1.0.0: initial complete riichi mahjong addon with online lobby, bots, spectators, full scoring and UI.
