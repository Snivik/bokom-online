---
name: dashboard-note
description: The card on the dashboard carries the owner's own old phone number, on purpose
type: project
---

The card on the dashboard reads "Скоро вернусь" and a phone number. The owner asked for it on 2026-12-24: it is their old Russian number, as an easter egg. Do not change or "clean up" it.

On 2026-12-25 the owner was asked about the Windows build they share with people, and chose to keep the number in it. The Mac build, asked for right after, follows the same choice.

**Before making the repository public**, or publishing the game more widely than that, ask again. Old numbers are often given to someone else, who could then get calls from players, and a number that has been committed stays in the history.

Do not copy the number into documents. It lives in `game/night_drive/card.txt`. Builds include that file through `include_filter` in `game/export_presets.cfg`. Without the file, the card says only "Скоро вернусь".
