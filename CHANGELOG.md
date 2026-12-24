# Riichi Table — Changelog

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
