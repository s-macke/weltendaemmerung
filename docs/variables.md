# Weltendaemmerung Game Variables

## Zero Page Variables

| Address   | Name            | Description                                                       |
|-----------|-----------------|-------------------------------------------------------------------|
| `$01`     | CPU_PORT        | `$31` exposes character ROM, `$37` restores BASIC, I/O and KERNAL |
| `$57–$5B` | FAC_TEMP        | First squared coordinate difference during the range calculation  |
| `$61`     | FAC_EXPONENT    | Primary BASIC floating-point accumulator exponent                 |
| `$65`     | FAC_LOW         | Low byte of the distance after conversion at `$BC9B`              |
| `$A7`     | TEMP_SPRITE_Y   | Sprite row after pixel-to-cell conversion                         |
| `$A8`     | TEMP_SPRITE_X   | Sprite X low byte, then column                                    |
| `$A9`     | TEMP_SPRITE_MSB | Sprite X high bit during conversion                               |
| `$B4–$B5` | MAP_PTR         | Map data pointer                                                  |
| `$D1–$D2` | SCREEN_PTR      | Current screen line pointer (KERNAL)                              |
| `$D3`     | CURSOR_COL      | Cursor column position (KERNAL)                                   |
| `$D6`     | CURSOR_ROW      | Cursor row position (KERNAL)                                      |
| `$F3–$F4` | COLOR_PTR       | Current color RAM pointer (KERNAL)                                |
| `$F7–$F8` | TEMP_PTR1       | General purpose pointer                                           |
| `$F9–$FA` | TEMP_PTR2       | Temporary pointer, including the selected unit record             |

## KERNAL and runtime state

The game clears `$0340–$0371` at startup. Cursor and attack coordinates include the one-cell frame. Subtract one from both axes to address the map or compare with a unit record. Scroll values refer to normal gameplay.

| Address       | Name           | Description                                             |
|---------------|----------------|---------------------------------------------------------|
| `$0286`       | CHARCOLOR      | Current character color                                 |
| `$0288`       | HIBASE         | Screen memory page (`$C0` = screen at `$C000`)          |
| `$0314–$0315` | IRQ_VECTOR     | KERNAL RAM IRQ vector (low byte, high byte)             |
| `$0340`       | SCROLL_X       | Map scroll X position (0-42)                            |
| `$0341`       | SCROLL_Y       | Map scroll Y position (0-21)                            |
| `$0342–$0343` | TEMP_CALC      | Temporary calculation storage (LO/HI)                   |
| `$0344–$0345` | TEMP_STORE     | Additional temp storage (LO/HI)                         |
| `$0346`       | SCRATCH_VAR    | Title IRQ counter or temporary data                     |
| `$0347`       | CURRENT_PLAYER | Active player (0 = Eldoin, 1 = Dailor)                  |
| `$0348`       | IRQ_COUNT      | IRQ countdown timer                                     |
| `$034A`       | GAME_STATE     | Current game phase (0 = Bewegung, 1 = Angriff, 2 = Tor) |
| `$034B`       | CURSOR_MAP_X   | One-based map X (1–80)                                  |
| `$034C`       | CURSOR_MAP_Y   | One-based map Y (1–40)                                  |
| `$034D`       | PREV_JOY       | Previous joystick state                                 |
| `$034E`       | UNIT_TYPE_IDX  | Initialization type or gate occupant marker             |
| `$034F`       | ACTION_UNIT    | Action index, or victory selector at `$1456`            |
| `$0350–$0351` | STORED_PTR     | Stored F9/FA pointer backup (LO/HI)                     |
| `$0352`       | MOVING_GLYPH   | Moving unit glyph (`$74–$83`)                           |
| `$0353`       | MOVE_FLAG      | Movement sound and blocked-step flag                    |
| `$0354`       | JOY_STATE      | Current joystick state                                  |
| `$0355`       | ATTACK_SRC_X   | One-based attack source X (1–80)                        |
| `$0356`       | ATTACK_SRC_Y   | One-based attack source Y (1–40)                        |
| `$0357`       | ATTACKER_TYPE  | Attacking unit type (0-15)                              |
| `$0358–$0359` | ATTACKER_PTR   | Pointer to attacker unit record (LO/HI)                 |
| `$035C`       | TEMP_COMBAT    | Hit damage or filename letter during disk I/O           |
| `$035D`       | MENU_SELECT    | F3 (`$86`) or successful F1 load (`$C4`)                |

## Self-modifying code

The program writes to the following instruction operands. They are outside the [disk save](save_format.md), so a load does not restore their values. An increment of a low byte wraps within its page.

| Operand       | Initial byte | Purpose                                                                                  |
|---------------|--------------|------------------------------------------------------------------------------------------|
| `$0886`       | `$32`        | Main-loop delay, changed to `$96` after direction input or `$14` with fire held          |
| `$0C52`       | `$01`        | Low byte of the title background read from page `$08`                                    |
| `$0DD0`       | `$01`        | Separate page `$08` read for the title IRQ meadow animation                              |
| `$0EAC`       | `$7E`        | Low byte of the IRQ jump to `$EA31` or `$EA7E`, controlling keyboard scanning            |
| `$1569`       | `$00`        | Low byte of the [damage bonus](attack.md#damage-calculation) read from KERNAL page `$E0` |
| `$15BB–$15BC` | `$57` `$04`  | Little-endian sound call target, replaced before the `JSR` by a pair from `$158A–$15A9`  |
| `$15D1`       | `$15`        | Source page for the custom glyph copy, restored after the copy                           |
| `$15D8`       | `$E2`        | Destination page for the custom glyph copy, restored after the copy                      |
| `$176F`       | `$01`        | Low byte of the [meadow variation](map.md#meadow-variation) read from page `$08`         |
| `$1ACF`       | `$01`        | Row where the scrolling loop stops, temporarily zero during the title transition         |
| `$2141`       | `$00`        | Low byte of a BASIC ROM read on page `$A0` used to vary sound pitch                      |

## Game Data Memory

The [save file](save_format.md) includes these fields plus an unused byte at `$4FF1`, the 800-byte gap at `$5C80–$5F9F` and one byte at `$6678`.

| Address       | Name               | Description                                      |
|---------------|--------------------|--------------------------------------------------|
| `$4FF0`       | STATE_DAILOR_UNITS | Dailor survivors (binary, initially `$9F` = 159) |
| `$4FF2–$4FFE` | STATE_GATE_FLAGS   | 13 gate flags, `$00` enabled or `$FF` destroyed  |
| `$4FFF`       | STATE_TURN_COUNTER | Completed rounds (BCD, `$00` through `$15`)      |
| `$5000–$5C7F` | STATE_MAP_DATA     | Visible map codes (80 × 40 cells)                |
| `$5FA0–$6677` | STATE_UNIT_DATA    | 292 six-byte records                             |

## Unit Stat Tables (BCD encoded)

| Address            | Name    | Description                                 |
|--------------------|---------|---------------------------------------------|
| `$1017` (16 bytes) | V_TABLE | Verteidigung (Defense) - initial values     |
| `$1027` (16 bytes) | R_TABLE | Reichweite (Range) - constant per unit type |
| `$1037` (16 bytes) | B_TABLE | Bewegung (Movement) - initial values        |
| `$1047` (16 bytes) | A_TABLE | Angriff (Attack) - constant per unit type   |

## Unit Record Structure (6 bytes at `$5FA0` and up)

| Offset | Name      | Description                                |
|--------|-----------|--------------------------------------------|
| 0      | X         | X coordinate on map (0-79)                 |
| 1      | Y         | Y coordinate on map (0-39)                 |
| 2      | V         | Current defense (decreases in combat, BCD) |
| 3      | B_current | Movement points or attacks left (BCD)      |
| 4      | B_max     | Maximum movement points (reset value, BCD) |
| 5      | terrain   | Current terrain under unit (char code)     |

`unit[1] = $FF` marks a destroyed unit. The reset loops look for a zero in field 4, but initialization writes `$FF` beyond the last record. See [the record limit](save_format.md#why-there-is-no-reliable-terminator).

## Sprite Pointers

| Address       | Name        | Description                             |
|---------------|-------------|-----------------------------------------|
| `$C3F8–$C3FF` | SPRITE_PTRS | Sprite block pointers (bank at `$C000`) |

## VIC-II Registers Used

| Address | Name       | Description                                             |
|---------|------------|---------------------------------------------------------|
| `$D000` | VIC_SP0X   | Sprite 0 X position (low byte)                          |
| `$D001` | VIC_SP0Y   | Sprite 0 Y position                                     |
| `$D010` | VIC_SPXMSB | Sprite X position MSB                                   |
| `$D015` | VIC_SPENA  | Sprite enable register                                  |
| `$D020` | VIC_EXTCOL | Border color (`$06` = Blue)                             |
| `$D021` | VIC_BGCOL0 | Background, green `$05` and blue `$06` during play      |
| `$D027` | VIC_SP0COL | Sprite 0, white idle, black moving, light red targeting |
