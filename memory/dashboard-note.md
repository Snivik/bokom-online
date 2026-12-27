---
name: dashboard-note
description: The card on the dashboard carries the owner's own old phone number, on purpose
type: project
---

The card on the dashboard reads "Скоро вернусь" and a phone number. The owner asked for it on 2026-12-24: it is their old Russian number, as an easter egg. Do not change or "clean up" it.

On 2026-12-25 the owner was asked about the Windows build they share with people, and chose to keep the number in it. The Mac build, asked for right after, follows the same choice.

**The repository is public** (the owner's decision, 2026-12-27), so the number is not in it. It stands only in `game/night_drive/card.txt` on the owner's computer, which `.gitignore` names. Old numbers are often given to someone else, who could then get calls.

**How to apply:**
- Never write the number into a commit, document, picture, test or message. Pictures for the documents must not show it readable, not even mirrored.
- Builds made on the owner's computer still have it, through `include_filter` in `game/export_presets.cfg`. That is for friends and family; ask again before publishing a build for everybody.
- If the file is missing, the card says only "Скоро вернусь". Ask the owner for the words, and do not look for them in old commits.
- Public also means: no home addresses, and nothing that says which house or street is the owner's.
