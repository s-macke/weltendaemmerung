# C64 title screen and startup

The title credits **Dirk Meier**, names Markt und Technik and gives the year 1987. It offers F1 to load and F3 to start a new game. The [author's account in Happy Computer](https://stcarchiv.de/happy-computer/1987/04/weltendaemmerung-auf) uses the same spelling.

## Startup sequence

The addresses below are instruction addresses in the [initialization listing](../disassembly/$080D-$0884_initialization.asm).

| Address | Operation |
|---------|-----------|
| `$080D` | Start at `SYS 2061` and write binary `$9F` (159) to `$4FF0` |
| `$0816` | Clear SID `$D400–$D418`, workspace `$0340–$0371` and `$4FF2–$500A`, including the gate flags and round counter |
| `$0825` | Call `$1B22` to disable interrupts and set the CPU port to `$31` |
| `$0837` | Copy 32 pages, stopping when the destination page wraps from `$FF` to `$00` |
| `$0846` | Call `$1B28` to set `$01 = $37` and enable interrupts |
| `$0849` | Set initial vertical scroll to `$ED` and configure the VIC-II bank, screen and character base |
| `$085D` | Call `$15CD` to load 38 custom glyphs |
| `$0860` | Call `$0BF3` to show the title and wait for F1 or F3 |
| `$0863` | Call `$0E56` to install the gameplay IRQ |
| `$0866` | Check `$035D` for the successful-load value `$C4` |
| `$086D, $0870` | On a new game call `$1721` for the map and `$0FAC` for the units |
| `$0873` | Begin the transition into play |

With `$01 = $31` the first 4 KiB copy character ROM at `$D000–$DFFF` into RAM at `$E000–$EFFF`. As both pointers advance, the next 4 KiB copy that RAM image into `$F000–$FFFF`. The transfer totals **8,192 bytes**. `$DD00 = $94` selects VIC bank `$C000–$FFFF` and `$D018 = $08` places the screen at `$C000` and character base at `$E000`. `$0288 = $C0` sets the screen page for the KERNAL.

The [glyph loader](../disassembly/$15CD-$1A3E_graphics_data.asm) copies `$15F0–$171F` into RAM at `$E2F0–$E41F`. The `$AB` at `$1720` stops it. That is 304 bytes, eight per code from `$5E` to `$83`. See the [memory layout](memory_layout.md).

## Screen initialization

[`$0BF3`](../disassembly/$0BF3-$0E13_menu_text.asm) calls the KERNAL screen clear at `$E544` and sets the border blue and background black. It draws a white frame with codes `$61–$68` around rows 0–20. Rows 1–19, columns 1–38, get dark gray meadow glyphs. `$0C51` reads a byte starting at `$0801`, uses bit 0 to choose `$69` or `$6A` and advances its low operand byte at `$0C52`. This is separate from the [map decoder](map.md#meadow-variation). Rows 21–24 are filled with blue reversed spaces.

## Title text data

The **208 bytes** at `$0CD3–$0DA2` contain eight records followed by a second terminator. Each record starts with a color and column, then PETSCII bytes terminated by `$5C`. `$0DA3` prints two carriage returns between lines. The table shows decimal offsets and normalized text, including the blank record.

| Offset | Column | Initial color | Text |
|-------:|-------:|---------------|------|
| 0 | 11 | Yellow `$07` | DIRK MEIER SCHRIEB: |
| 26 | 13 | White `$01` | WELTENDÄMMERUNG |
| 44 | 8 | Green `$05` | (C) 1987 MARKT UND TECHNIK |
| 82 | 7 | Light blue `$0E` | EIN FANTASY-STRATEGIE-SPIEL |
| 114 | 11 | Light blue `$0E` | FÜR ZWEI FELDHERREN |
| 140 | 0 | Black `$00` | (blank) |
| 143 | 9 | Purple `$04` | `<F1>` ALTES SPIEL LADEN |
| 174 | 8 | Purple `$04` | `<F3>` NEUES SPIEL STARTEN |

Inside the text, PETSCII `$97` chooses dark gray and `$A9` produces screen code `$69`, a meadow glyph used between words. `$9E`, `$1E`, `$9A` and `$9C` select yellow, green, light blue and purple. See the [C64 color codes](https://www.c64-wiki.com/wiki/Color).

## Title IRQ and input

`$0DAB` installs `title_irq_0DC2` in `$0314–$0315` and initializes `$0346` and `$0342` to two. Every second IRQ, the handler uses the low nibble of a byte read from page `$08` to select one of the 16 bytes at `$E348–$E357`, the two meadow glyphs. It changes that byte and modulates SID filter cutoff and voice frequency registers before chaining to `$EA31` for normal KERNAL service.

`$0CBB` polls `GETIN`. F3 (`$86`) reaches `$0CCF` directly. F1 (`$85`) calls [`$2364`](save_format.md#filename-and-io) for a disk load. On success the value reaching `$0CCF` is `$C4`. The byte stored at `$035D` is tested after the gameplay IRQ is installed.

## Gameplay IRQ

[`$0E56`](../disassembly/$0E14-$0F05_sound_sprites.asm) installs `game_irq_0E7A`. The handler acknowledges `$D019` and has two paths.

- Raster interrupts alternate the background register `$D021` between green (`$05`) near raster line 0 and blue (`$06`) at line 220. The routine schedules the next line via `$D012`.
- Other IRQs count down `$0348`. Every seventh tick, the routine rotates the eight bytes of the river glyph (`$E358–$E35F`), shifting rows and rotating bits. The jump at `$0EAB` normally goes to `$EA7E`. `$23B9` and `$23BD` patch its low operand byte at `$0EAC` to choose normal keyboard service at `$EA31` or the shorter exit at `$EA7E`.

## Transition into play

Both menu choices reach the same [scroll and sound sequence](../disassembly/$1A3F-$1E8A_utilities_render.asm).

1. `$1C88` calls `$1AB4` 19 times, shifting the title down while the filter and frequency high bytes descend. It temporarily changes the comparison operand at `$1ACF`.
2. `$15CD` reloads the glyphs modified by the title IRQ.
3. `$1CBC` calls `$1BF0` 19 times. The initial Y offset `$ED` wraps through zero as map rows enter from below. The SID sweep rises.
4. `$1C35` sets up the cursor, `$1CE2` writes the noise waveform to the three voice controls and `$1D0E` draws the initial status. The [input loop](program_flow.md#input-and-dispatch) begins at `$0885`.

The shared SID routine `$1CE4` writes the three voice control registers. `$20` selects sawtooth with the gate off and `$81` selects noise with the gate on. The actual delay loop is `$1CF3`, which calls the KERNAL busy wait at `$EEB3`. See the [SID register map](https://www.c64-wiki.com/wiki/SID) and [KERNAL listing](https://www.pagetable.com/docs/C64_KERNAL_03_LST.pdf).

The [victory fanfare](victory_conditions.md#victory-display) is a separate sequence at `$1456`.
