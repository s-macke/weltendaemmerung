# C64 screen display

## Screen layout

The screen has 40 columns and 25 rows. All screen positions below are zero-based. The playable viewport shows **38 × 19** cells. Map units are character glyphs. The cursor is sprite 0.

| Rows | Columns | Contents |
|------|---------|----------|
| 0, 20 | 0–39 | Top and bottom frame |
| 1–19 | 0, 39 | Side frame |
| 1–19 | 1–38 | Visible section of the 80 × 40 map |
| 21 | 0–39 | Space above status |
| 22 | From 10 | Player and phase |
| 23 | From 15 | Terrain or unit name |
| 24 | From 10 | R, B, A and V for a unit, otherwise cleared |

Screen RAM starts at `$C000`, visible color RAM at `$D800` and the cursor pointer at `$C3F8`. The [game IRQ](title_screen.md#gameplay-irq) switches the background between green (`$05`) and blue (`$06`) via `$D021`. The border register is `$D020`.

### Coordinates

`$1C35` initializes sprite X to `$B6` and Y to `$98`, corresponding to screen column 20 and row 13. `$1F1C` uses the ninth X bit in `$D010` and computes the following values.

```text
column = (spriteX - $16) >> 3
row    = (spriteY - $30) >> 3
cursorX = column + SCROLL_X
cursorY = row    + SCROLL_Y
mapX = cursorX - 1
mapY = cursorY - 1
```

Cursor X/Y at `$034B–$034C` run from 1–80 and 1–40. Scroll offsets at `$0340–$0341` run from 0–42 and 0–21 during play. With zero scroll the initial cursor is over the Eldoin commander at map `(19,12)`. The browser uses a wider **40 × 19** viewport and zero-based map positions.

### One-pixel cursor shift

The [horizontal input handlers](../disassembly/$0885-$0A6F_main_loop_input.asm) normally change sprite X by eight pixels. Between screen columns 29 and 30, `$0991` switches from `$0FE` to `$107` and `$0949` reverses the transition. That step is **nine pixels**. The cursor sits one pixel farther right from column 30 onward. The conversion above still gives adjacent columns, so no tile is skipped.

## Status area

[`$1D0E`](../disassembly/$1A3F-$1E8A_utilities_render.asm) prints the player and phase, such as `ELDOIN BEWEGUNGSPHASE`. [`$1EE2`](../disassembly/$1E8B-$2012_display_terrain.asm) uses the action index and the table at `$1D39` for the name. An eligible gate location with a visible code other than `TOR` gets a `(TOR)` suffix, including when a unit covers it. `$1FAB` prints the stats for a unit.

| Letter | Meaning | Source |
|--------|---------|--------|
| R | Reichweite, range | `$1027 + type` |
| B | Movement points, then attacks remaining | Record field 3 |
| A | Angriff, base attack | `$1047 + type` |
| V | Verteidigung, current defense | Record field 2 |

B is reset to one before each side attacks. It drops to zero on a valid attack and can still show that value during the gate phase. Maximum movement returns after Dailor's gate phase. During the [round menu](program_flow.md#round-boundary) the three status rows instead show the completed round and the two choices.

## Cursor and unit colors

The VIC-II color register `$D027` uses four bits. Its high bits read as ones. This explains the different constants used for writing a color and testing it. See the [VIC-II reference](https://github.com/martinpiper/C64Docs/blob/master/VIC/vic-ii.txt) and [color numbers](https://www.c64-wiki.com/wiki/Color).

| Cursor | Low nibble | Readback | Meaning |
|--------|------------|----------|---------|
| White | `$01` | `$F1` | Free cursor |
| Black | `$00` | `$F0` | Movement selection, toggled by `$12B6` |
| Light red | `$0A` | `$FA` | Attacker selected, next fire resolves the target |

`$FA` is the readback of light red. The [attack sequence](attack.md#combat-flow) takes two fire presses in total. The free cursor can scroll in every phase. Units have separate foreground colors. `$1C01` gives Eldoin glyphs `$74–$7A` yellow (`$07`) and Dailor glyphs `$7B–$83` black (`$00`). See [terrain colors](map.md#color-mapping).

## Victory screen

All [four victories](victory_conditions.md) use the same presentation. Following the fanfare, flash and screen clear, `$1456` and its continuation print the following text. Each position is a zero-based starting cell.

| Row | Column | Text |
|----:|-------:|------|
| 9 | 16 | `SIEG` |
| 11 | 3 | `HERREN VON THAINFAL SIND NUN DIE` |
| 12 | 15 | `ELDOIN` or `DAILOR` |

A key press returns to the title via `$080D`.
