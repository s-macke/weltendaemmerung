# Victory conditions

There are **four** ways to win. The first condition reached ends the game immediately. The [April 1987 instructions](https://stcarchiv.de/happy-computer/1987/04/weltendaemmerung) describe the two objectives for each side. All four were reproduced using the archived PRG in VICE.

| Winner | Condition | C64 check | Value in `$034F` at `$1456` |
|--------|-----------|-----------|---------------------------|
| Dailor | Any surviving Dailor unit reaches the westernmost map column | `$23C3` | `$11` |
| Dailor | Eldoin's Feldherr dies | `$1429` | `$11` |
| Eldoin | The last Dailor unit dies | `$1435` | `$01` |
| Eldoin | Dailor finishes its 15th gate phase with the game still running | `$22A7` | `$15` |

## Western edge

After updating the unit, [`$08D0`](../disassembly/$0885-$0A6F_main_loop_input.asm) calls [`check_west_edge_23C3`](../disassembly/$2307-$23D7_file_io.asm). It tests `$034B = 1` (one-based cursor X) and `$034F >= $12` (Dailor unit). The routine sets `$034F = $11` and jumps to `$1456`. The commander can still be alive.

The [web port](../web/src/game/VictoryChecker.ts) uses zero-based `x = 0`. It checks every step of a path, including a step that spends the last movement point. Scrolling the cursor to the edge does not move a unit. In VICE, moving a Dailor Axtmann from `(1,8)` to `(0,8)` ended the game with Dailor as winner.

## Combat victories

The [destruction path](../disassembly/$12B1-$15CC_attack_turn.asm) restores the underlying terrain before testing the victim's action index. `$034F` still identifies the victim at that point.

- **Feldherr.** Eldoin has one commander, type 6, glyph `$7A`, action `$11`, initially at zero-based `(19,12)`. Its death branches directly to `$1456`. Dailor's Feldherr is type 11, glyph `$7F`, action `$16`. Killing it removes one Dailor unit.
- **Last Dailor unit.** Only Eldoin kills decrement `$4FF0`. This binary counter starts at `$9F` (159). On reaching zero, the program writes `$01` to `$034F` and jumps to `$1456`. Structure damage does not count as a casualty.

## Round limit

The [round routine](../disassembly/$227E-$2306_turn_victory.asm) increments `$4FFF` in BCD after **both** players finish all three phases. It starts at `$00`. At `$14` there is still a full round to play. At `$15` it stores that value in `$034F` and jumps to `$1456`. A full game to the time limit takes **90** individual [phase advances](program_flow.md#phase-sequence).

## Victory display

All paths enter `show_victory_1456`. It plays seven three-voice chords from `$1512–$153B`, disables raster interrupts and sprites, flashes the border and background and clears the screen. The text at `$153C–$1566` prints `SIEG` and the line naming the new rulers of Thainfal. At `$14E4` the routine chooses Dailor for `$11` and Eldoin for the other two values. Both Dailor victories therefore share the same C64 screen. The [screen reference](screen_display.md#victory-screen) gives the positions.

The routine restores the normal IRQ vector at `$0314–$0315`, waits for a key, resets the stack pointer and jumps to `$080D`. The browser also reports which objective ended the game.
