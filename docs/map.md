# C64 map

The map has **80 × 40 cells** at `$5000–$5C7F`. Each holds one screen code, displayed using an 8 × 8 glyph. The address of zero-based `(x,y)` is `$5000 + 80*y + x`. The [screen cursor](screen_display.md) uses `(x+1,y+1)`. A unit hides its current terrain in field 5 of its [record](units.md).

## Map compression

The [decoder at `$1721`](../disassembly/$15CD-$1A3E_graphics_data.asm) expands the 695-byte stream at `$1788–$1A3E` (including the end marker).

| Input     | Meaning                                                                       |
|-----------|-------------------------------------------------------------------------------|
| `$FF`     | End of stream                                                                 |
| `$00–$03` | Emit `$72 + byte` once. The stream uses `$00` and `$01` for two wall variants |
| `$04–$FE` | Run length in the high nibble and terrain in the low nibble                   |

For low nibble `n < 8` the run emits `$6A + n`. For `n >= 8` it emits `$6A + n - $11`. The 6502 decrements the repeat counter after writing, so a high nibble of zero in a run would produce 256 cells.

### Meadow variation

Before each store, `$1766` replaces each meadow with `$69 + (source_byte & 1)`. The instruction at `$176E` initially reads `$0801`. Each meadow increments only its low operand byte at `$176F`. After `$08FF` it reads `$0800` (zero on the tested fresh boot), then `$0801` again.

The regenerated terrain matches all 3,200 fresh-game cells in VICE, including **781** copies of `$69` and **638** of `$6A`. These two glyphs have the same gameplay properties. The four `$6D` cells are at `(0,0)`, `(79,0)`, `(0,39)` and `(79,39)`. Firing on an uncovered `ENDE` cell [ends the current phase for that player](program_flow.md#phase-sequence). An occupied cell shows the unit instead.

### Extracted map

Run `python3 tools/extract_map_data.py` for the TypeScript data and `python3 tools/extract_map.py` for the 640 × 320 map images. Both use the same decoder and placement data.

![Terrain before units are placed](../assets/map.png)

## Terrain types

At `$1F1C`, codes from `$69` upward give `ACTION_UNIT = code - $69`. Codes below `$69` default to action 9. An offset table at `$1D39` maps each action to a string at `$1DBE + offset`. The two `MAUER` names share a string but have different [siege rules](attack.md#structure-attacks).

| Char Code | Tile | Index | German   | English   | Tile File                           |
|-----------|------|-------|----------|-----------|-------------------------------------|
| `$69`     | 11   | 0     | Wiese    | Meadow    | `tile_11.png`                       |
| `$6A`     | 12   | 1     | Wiese    | Meadow    | `tile_12.png`                       |
| `$6B`     | 13   | 2     | Fluss    | River     | `tile_13.png`                       |
| `$6C`     | 14   | 3     | Wald     | Forest    | `tile_14.png`                       |
| `$6D`     | 15   | 4     | Ende     | End phase | `tile_15.png`                       |
| `$6E`     | 16   | 5     | Sumpf    | Swamp     | `tile_16.png`                       |
| `$6F`     | 17   | 6     | Tor      | Gate      | `tile_17.png`                       |
| `$70`     | 18   | 7     | Gebirge  | Mountains | `tile_18.png`                       |
| `$71`     | 19   | 8     | Pflaster | Pavement  | `tile_19.png`                       |
| `$72`     | 20   | 9     | Mauer    | Wall      | `tile_20.png`                       |
| `$73`     | 21   | 10    | Mauer    | Wall      | `tile_21.png`                       |
| `$61–$68` | 3–10 | 9     | Mauer    | Wall      | `tile_03.png` through `tile_10.png` |

The text glyphs `$5E` and `$5F` draw Ü and Ä. The KERNAL output routine at `$E7D4` maps PETSCII `$FF` and `$DF` to those two screen codes. Glyph `$60` is blank. The game reuses the eight frame pieces `$61–$68` as fortress walls on the map. Unit codes are `$74 + type`. For entry restrictions and the costs of **leaving** terrain, see [movement](movement.md#terrain-movement-costs).

## Tile Index to Character Code Mapping

The first bitmap starts at `$E2F0`. Its screen code is `($E2F0 - $E000) / 8 = $5E`.

| Tile Index | Char Code | Color      | Terrain/Purpose                     |
|------------|-----------|------------|-------------------------------------|
| 0–2        | `$5E–$60` | Text color | Ü, Ä, blank                         |
| 3–10       | `$61–$68` | Dark Gray  | Frame pieces used as fortress walls |
| 11         | `$69`     | Black      | Wiese (Meadow) - variant 1          |
| 12         | `$6A`     | Black      | Wiese (Meadow) - variant 2          |
| 13         | `$6B`     | Blue       | Fluss (River)                       |
| 14         | `$6C`     | Red        | Wald (Forest)                       |
| 15         | `$6D`     | White      | Ende (End phase)                    |
| 16         | `$6E`     | Blue       | Sumpf (Swamp)                       |
| 17         | `$6F`     | Dark Gray  | Tor (Gate)                          |
| 18         | `$70`     | Dark Gray  | Gebirge (Mountains)                 |
| 19         | `$71`     | Dark Gray  | Pflaster (Pavement)                 |
| 20-21      | `$72–$73` | Dark Gray  | Mauer (Wall)                        |
| 22-28      | `$74–$7A` | Yellow     | Eldoin units                        |
| 29-37      | `$7B–$83` | Black      | Dailor units                        |

## Color Mapping

The [map color routine](../disassembly/$1A3F-$1E8A_utilities_render.asm) at `$1C01` selects a foreground color for the green (`$05`) playfield. Title text and status lines set their own colors.

| Char Code Range | Color Code | C64 Color | Visual Result                   |
|-----------------|------------|-----------|---------------------------------|
| `$00–$68`       | `$0B`      | Dark Gray | Gray on green (includes walls)  |
| `$69`           | `$00`      | Black     | Black pattern on green (Meadow) |
| `$6A`           | `$00`      | Black     | Black pattern on green (Meadow) |
| `$6B`           | `$06`      | Blue      | Blue waves on green (River)     |
| `$6C`           | `$02`      | Red       | Red trees on green (Forest)     |
| `$6D`           | `$01`      | White     | White markers (End phase)       |
| `$6E`           | `$06`      | Blue      | Blue pattern (Swamp)            |
| `$6F–$73`       | `$0B`      | Dark Gray | Gray terrain (Tor/Gebirge/etc)  |
| `$74–$7A`       | `$07`      | Yellow    | Yellow unit icons               |
| `$7B+`          | `$00`      | Black     | Black unit icons                |
