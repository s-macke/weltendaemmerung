# C64 memory layout

All ranges below include both endpoints. The [archived PRG](../disassembly/archive/weltendaemmerung.bin) is **7,129 bytes**. Its two-byte load address (`01 08`, little-endian) precedes 7,127 bytes at `$0801–$23D7`. To find a loaded address in the file, use `offset = address - $0801 + 2`.

| Address range | Bytes | Use |
|---------------|------:|-----|
| `$0340–$0371` | 50 | Scratch and state cleared by the two indexed stores at startup |
| `$0801–$080C` | 12 | BASIC line with `SYS 2061` and end-of-program pointer |
| `$080D–$23D7` | 7,115 | Machine code and embedded data, including the compressed map |
| `$4FF0–$4FFF` | 16 | Dailor count, unused byte, 13 gate flags and completed rounds |
| `$5000–$5C7F` | 3,200 | 80 × 40 cells, one visible terrain or unit code per cell |
| `$5C80–$5F9F` | 800 | Gap included in disk saves. The [bottom-edge bug](original_bugs.md#losing-movement-points-at-the-top-or-bottom-edge) reads its first 80 bytes as terrain |
| `$5FA0–$6677` | 1,752 | 292 six-byte unit records |
| `$6678` | 1 | Extra byte included in disk saves |
| `$C000–$C3E7` | 1,000 | 40 × 25 text screen |
| `$C3F8–$C3FF` | 8 | VIC-II sprite pointers |
| `$C400–$C43F` | 64 | Cursor sprite block |
| `$D800–$DBE7` | 1,000 | Color RAM for visible characters |
| `$E000–$FFFF` | 8,192 | RAM under the KERNAL, initialized with two copies of character ROM |
| `$E2F0–$E41F` | 304 | Within that RAM, 38 custom eight-byte glyphs (`$5E–$83`) |

The CPU sees different data at the same address depending on `$01`. With `$31`, character ROM is visible at `$D000` and RAM is accessible at `$E000`. With `$37`, the CPU reads KERNAL ROM at `$E000`. The VIC-II still reads character patterns in RAM. This distinction matters for both [startup](title_screen.md) and [combat damage](attack.md#damage-calculation).

See [variables](variables.md) for individual fields and [save format](save_format.md) for the exact disk offsets. The [unit reset overrun](original_bugs.md#writes-past-the-last-unit-record) touches RAM beyond the saved range, including `$667B` and `$667C` on a new game.

## Original binary offsets

File offsets include the two-byte PRG header. The [web porting guide](../PORTING.md#data-extraction) describes how to extract these tables and graphics.

| Data                          | File offset | C64 start | Contents                                            |
|-------------------------------|-------------|-----------|-----------------------------------------------------|
| River, forest and swamp costs | `$03C4`     | `$0BC3`   | 3 × 16 bytes                                        |
| Gate coordinates              | `$075E`     | `$0F5D`   | 13 X followed by 13 Y values                        |
| Unit stats                    | `$0818`     | `$1017`   | Defense, range, movement and attack, 16 values each |
| Unit placement                | `$0858`     | `$1057`   | 17 markers, 292 pairs and end byte                  |
| Damage bonus lookup           | `$0D7A`     | `$1579`   | 8 values, indexed from KERNAL ROM                   |
| Character graphics            | `$0DF1`     | `$15F0`   | 38 × 8 bytes                                        |
| Compressed terrain            | `$0F89`     | `$1788`   | 695 bytes including `$FF`                           |
