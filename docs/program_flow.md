# Program flow and turn structure

## High-level program flow

```mermaid
flowchart TD
    Start[SYS 2061] --> Init[Clear state, prepare graphics and show title]
    Init --> Choice{Title choice}
    Choice -->|F3| New[Decode map and place 292 units]
    Choice -->|F1| Load[Load saved round from device 8]
    New --> Play[Reveal map and initialize cursor]
    Load --> Play
    Play --> Input[Read active joystick]
    Input -->|Direction| Move[Move cursor or selected unit]
    Move -->|Dailor reaches western edge| Win[Victory display]
    Move -->|Continue| Input
    Input -->|Fire alone| End{Uncovered ENDE?}
    End -->|No| Action[Movement selection, attack or gate action]
    Action -->|Combat victory| Win
    Action -->|Continue| Input
    End -->|Yes| Advance[Advance one slot]
    Advance -->|Same round| Input
    Advance -->|Sixth slot ended| Round[Restore movement and increment rounds]
    Round -->|15 completed| Win
    Round -->|1 to 14 completed| Menu[Continue or save]
    Menu --> Input
    Win -->|Key| Init
```

The BASIC stub at `$0801` enters [initialization](../disassembly/$080D-$0884_initialization.asm) at `$080D`. Startup clears both `CURRENT_PLAYER` and `GAME_STATE`. The [title screen](title_screen.md) offers F3 for a new game and F1 to load. After setting the gameplay IRQ, a successful load skips map expansion and unit placement. Both paths start with Eldoin's movement phase.

## Input and dispatch

- `$088D` indexes `$DC00` by `CURRENT_PLAYER XOR 1`. Eldoin uses joystick port 1 (`$DC01`), Dailor port 2 (`$DC00`). A direction plus fire speeds up movement. Releasing the joystick clears `PREV_JOY`. Fire alone is debounced.
- `$0ECF` reads the visible action via `$1F1C`. Action 4 (`$6D`) ends the active player's current phase **before** the phase-specific checks. There are four [ENDE corners](map.md#meadow-variation). A unit on a corner covers it.
- Otherwise, phase 0 toggles movement selection at `$12B1`, phase 1 calls `$12EE` for attack selection or resolution and phase 2 checks gate territory using X at `$0EE0`. The direction path at `$08BC` is separate. It permits cursor scrolling in every phase.

## Phase sequence

A **round** contains six slots. `$034A` holds the phase (0–2) and `$0347` holds the active player (0 Eldoin, 1 Dailor). [`end_phase_1EA8`](../disassembly/$1E8B-$2012_display_terrain.asm) calculates `2 * phase + player + 1`. The number in the first column is the value when **leaving** that slot.

| Slot | Player | Phase | On completion |
|-----:|--------|-------|---------------|
| 1 | Eldoin | 0 · [Bewegungsphase](movement.md) | Dailor moves |
| 2 | Dailor | 0 · Bewegungsphase | `$20D3` sets field 3 to one for all records, Eldoin attacks |
| 3 | Eldoin | 1 · [Angriffsphase](attack.md) | `$20D3` repeats the reset, Dailor attacks |
| 4 | Dailor | 1 · Angriffsphase | Eldoin operates gates |
| 5 | Eldoin | 2 · [Torphase](torphase.md) | Dailor operates gates |
| 6 | Dailor | 2 · Torphase | `$20C0` restores movement, `$227E` completes the round |

Field 3 of a [unit record](units.md#unit-data-structure) holds movement points in phase 0 and attacks remaining in phase 1. A successful attack writes zero, so the unit cannot attack twice in the same phase. The phase check at `$0A70` prevents moving units during phases 1 and 2. Field 4 holds maximum movement throughout.

For a new round the next slot index becomes zero. `$1ECE` stores its low bit as player and shifts right once for the phase. It then plays the transition sound, restores the cursor to screen cell `(20,13)` and redraws the [status](screen_display.md). The scroll position can persist across that cursor reset.

## Round boundary

`$4FFF` counts **completed rounds** in packed BCD. It starts at zero. After Dailor's gate phase, `$227E` increments it and displays the completed round. Values `$01–$14` lead to the `WEITER` / `SAVE GAME` prompt at `$22B1`. Joystick **port 1** selects with up or down and confirms with fire. `$22FF` checks for the arrow next to `WEITER`, returning if present or entering [disk save](save_format.md) if absent. After either choice play continues with Eldoin.

When the count reaches `$15`, Eldoin wins. The browser skips the disk prompt and offers **End Turn** or **Space** in addition to the uncovered corners. Each advances one slot. The displayed round runs from 1 through 15.

## Victory conditions

Dailor wins immediately on reaching the western edge with a unit or destroying Eldoin's Feldherr. Eldoin wins by eliminating all Dailor units or surviving all 15 rounds. See [the four paths to `$1456`](victory_conditions.md).
