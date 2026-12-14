# SoloRaidTargetIcons (Patched for WoW 1.12 / Turtle WoW)

> Place and manage client-local raid target icons through the default Blizzard UI while playing solo or as a non-lead member in a party/raid.

## Client Mods Used

At least **one** of the three local-marking backends below is required for solo marking (priority order: **Nampower → SuperWoW → ClassicAPI**).

| Mod | Purpose in this addon | Required? |
|---|---|---|
| **Nampower** (`brues-code` fork, v4.6.1+) | Primary local-marking backend (`SetLocalRaidTargetIndex`, `GetRaidTargets`, `GetUnitGUID`, `mark1..mark8`). Works **solo and as non-lead in party/raid**. | Optional (one backend required) |
| **SuperWoW** | Secondary local-marking backend (`SetRaidTarget(unit, index, true)`, `UnitExists` GUID, `mark1..mark8`). Works **solo and as non-lead in party/raid**. | Optional (one backend required) |
| **ClassicAPI** (v1.24.2+) | Third local-marking backend (`SetRaidTarget(unit, index)` solo local marking, `CanBeRaidTarget(unit)` eligibility check, `UnitGUID`, `mark1..mark8`, `softenemy` fallback in `/srti mark`, `hooksecurefunc`, and inline `|T...|t` raid icons in `/srti list`). Works **solo**. | Optional (one backend required) |
| **UnitXP SP3** | Powers `/srti next [order]` and `/srti prev [order]` via `UnitXP("target", "nextMarkedEnemyInCycle" / "previousMarkedEnemyInCycle")`. Falls back to `mark8..mark1` cycling if absent. | Optional |

## Features

- **Native Blizzard Unit Dropdown Marking:** Right-click **Target**, **Player (self)**, **Pet**, **Focus**, **Party**, or **Raid** unit frames to open the **Target Raid Icon** submenu while solo or as a non-lead group member — without faking party status or showing fake group buttons (*Leave Party*, *Promote*, *Loot Method*).
- **Blizzard Key Bindings Support:** Works seamlessly with Blizzard's built-in *Assign Star..Skull to Target* key bindings (`SetRaidTargetIcon`).
- **Multi-Backend Automatic Selection:** Automatically chooses server marks when you are party/raid leader or assistant, otherwise selects **Nampower → SuperWoW → ClassicAPI** (solo) or **Nampower → SuperWoW** (non-lead in group).
- **Quick Marking & Management:**
  - Mark `mouseover` (or `target`) with a specific icon or the **next free icon** (`Skull → Star`), skipping icons on alive units.
  - Cycle through marked enemies with UnitXP SP3 (including custom mark order like `876`) or automatic `mark8..mark1` fallback.
  - Target any mark (`1..8`) directly, list active marks, or clear all local marks at once.
- **Custom Key Bindings:** Built-in `Bindings.xml` entries under **Esc → Key Bindings → SoloRaidTargetIcons**.
- **Built-in Diagnostics & Debug Tracing:** `/srti` shows the active backend and detected mod versions; `/srti trace` toggles live debug output.

## What Was Added / Improved

- **Fixed `UnitPopup_HideButtons` architecture:** Removed the fragile `GetNumPartyMembers` / `IsPartyLeader` global monkey-patch (which could permanently leak fake-party state on Lua errors and clobber other addons' hooks). Now unhides all `"RAID_TARGET_*"` entries directly via `UnitPopupShown[UIDROPDOWNMENU_MENU_LEVEL]` (Turtle WoW) or flat `UnitPopupShown` (stock 1.12.1) using `hooksecurefunc` when available — enabling dropdown marking on `target` (including direct NPC icon lists), `player`, `pet`, `focus`, `party`, and `raid` frames safely for both solo and non-lead group play.
- **ClassicAPI v1.24.3+ synergy:** While ClassicAPI v1.24.3+ already ships built-in solo raid-target marking (`RaidTargetSet.cpp` + `Util/UnitPopupRaidTargets.lua`), this addon complements it with non-lead party/raid local marking (via Nampower/SuperWoW), `softenemy` fallback in `/srti mark`, inline `|T...|t` icons in `/srti list`, `UnitGUID` support, mark cycling, bulk clearing, and `Bindings.xml` key bindings.
- **Fixed backend priority & status mismatch:** Aligned `/srti` reporting with actual runtime priority (**Nampower → SuperWoW → ClassicAPI**) and added an explicit `Active backend:` status line with detected versions.
- **Added ClassicAPI backend & `CanBeRaidTarget` support:** Replaced `IsAddOnLoaded("!!!ClassicAPI") == 1` with `CLASSIC_API_VERSION ~= nil`, added ClassicAPI solo local marking as backend #3, and used `CanBeRaidTarget(unit)` (with a cross-faction-safe fallback) to guard mark eligibility.
- **Fixed Nampower CVar gating & parameter safety:** `SetLocalRaidTargetIndex` no longer disables itself when `NP_EnableLocalSetRaidTarget` is `0` (that CVar only affects stock `SetRaidTarget`), validated `unit` and `0..8` index bounds before calling Nampower, and guarded `GetRaidTargets()` nil returns.
- **Fixed global leak & slash parsing:** Made `Blizzard_SetRaidTargetIcon` local and trimmed leading/trailing whitespace in `/srti`.
- **Added QoL commands & key bindings:** Added `/srti next [order]`, `/srti prev [order]` (with `mark8..1` fallback when UnitXP SP3 is absent), `/srti mark [0-8|next]`, `/srti target <1-8>`, `/srti clear`, `/srti list`, `/srti trace`, and `Bindings.xml`.

## Usage

### Slash Commands
- `/srti` — Show active backend, detected DLL mods/versions, and command summary.
- `/srti next [order]` — Target next marked enemy (e.g. `/srti next` or `/srti next 876` for Skull → Cross → Square).
- `/srti prev [order]` — Target previous marked enemy.
- `/srti mark [0-8|next]` — Mark `mouseover` (or `target` if no mouseover). Omit argument or use `next` to apply the next free icon (`Skull → Star`); `0` clears the unit's mark.
- `/srti target <1-8>` — Directly target `mark1` (Star) through `mark8` (Skull).
- `/srti clear` — Clear all active local marks (`1..8`).
- `/srti list` — Print all currently marked units.
- `/srti trace` — Toggle debug trace logging to chat.

### Key Bindings
Open **Esc → Key Bindings → SoloRaidTargetIcons** to bind:
- **Target Next Marked Enemy**
- **Target Previous Marked Enemy**
- **Mark Mouseover/Target (Next Free Icon)**
- **Clear All Local Marks**

### Example Macros
- Mark mouseover (or target) with Skull (`8`):
  ```
  /srti mark 8
  ```
- Mark mouseover (or target) with the next free icon:
  ```
  /srti mark
  ```
- Cycle Skull, Cross, and Square only:
  ```
  /srti next 876
  ```

## Credits & License
- Original addon: [refaim/SoloRaidTargetIcons](https://github.com/refaim/SoloRaidTargetIcons) (MIT License)
- Community extension & Turtle WoW client-mod upgrades: workspace fork (`v1.3-community`)
- License: MIT (same as original addon)
