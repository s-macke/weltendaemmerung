# C64 archive

[weltendaemmerung.bin](weltendaemmerung.bin) is the reference PRG, including the load address. [xxd.txt](xxd.txt) and [strings.txt](strings.txt) are historical dumps. [weltendaemmerung.asm](weltendaemmerung.asm) is the generated listing. Regenerate it with [the disassembler](../../tools/c64_disasm.py) after changing symbols or flow analysis. Keep hand-written explanatory comments in the annotated files one directory up.

See the [repository guide](../../CLAUDE.md) for rule conventions and [verification](../../docs/verification.md) for the hash, byte comparisons, ROM checks and VICE tests.

## Module index

The filenames give inclusive address ranges. Together the modules span all 7,127 loaded bytes at `$0801–$23D7`.

| Listing | Contents |
|---------|----------|
| [`$0801–$080C`](../$0801-$080C_basic_header.asm) | BASIC line 1990, `SYS 2061` |
| [`$080D–$0884`](../$080D-$0884_initialization.asm) | Clear state, set up character RAM and enter the title and game |
| [`$0885–$0A6F`](../$0885-$0A6F_main_loop_input.asm) | Joystick polling, scrolling, source restoration, movement commit and west-edge call |
| [`$0A70–$0BF2`](../$0A70-$0BF2_movement.asm) | Movement selection, destination validation, source costs and three tables |
| [`$0BF3–$0E13`](../$0BF3-$0E13_menu_text.asm) | Title frame, text, F1/F3 and title IRQ at `$0DC2` |
| [`$0E14–$0F05`](../$0E14-$0F05_sound_sprites.asm) | SID setup, gameplay IRQ at `$0E7A`, fire and territory dispatch |
| [`$0F06–$0FAB`](../$0F06-$0FAB_torphase.asm) | Gate toggles, occupied sites, coordinate tables and flags |
| [`$0FAC–$12B0`](../$0FAC-$12B0_game_logic.asm) | Unit initialization, four stat tables and placement stream |
| [`$12B1–$15CC`](../$12B1-$15CC_attack_turn.asm) | Ownership, combat, victory display and fanfare, bonus sequence and unit-sound dispatch |
| [`$15CD–$1A3E`](../$15CD-$1A3E_graphics_data.asm) | Glyph loader, character data, map decoder and compressed map |
| [`$1A3F–$1E8A`](../$1A3F-$1E8A_utilities_render.asm) | Scrolling, bank switching, color, cursor sprite, startup sweeps and status strings |
| [`$1E8B–$2012`](../$1E8B-$2012_display_terrain.asm) | Text printing, phase transitions, terrain and stat display, record lookup |
| [`$2013–$20B6`](../$2013-$20B6_sound_effects.asm) | Movement and other SID effects |
| [`$20B7–$20E6`](../$20B7-$20E6_unit_management.asm) | Record stride, movement restoration and attack reset |
| [`$20E7–$227D`](../$20E7-$227D_sound_effects2.asm) | SID helpers, unit sounds and death effect |
| [`$227E–$2306`](../$227E-$2306_turn_victory.asm) | Completed rounds, time limit and continue/save choice |
| [`$2307–$23D7`](../$2307-$23D7_file_io.asm) | Disk I/O, IRQ keyboard switch and west-edge victory at `$23C3` |

The IRQ vectors and the self-modified `JSR` at `$15BA` contribute entry points beyond the normal call graph. `$158A–$15A9` contains 16 little-endian sound addresses. `$1512–$153B` holds the victory chord data. `$1C88` and `$1CBC` are startup transitions.
