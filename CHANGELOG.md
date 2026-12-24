# Riichi Table — Changelog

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
