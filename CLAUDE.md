# Weltendämmerung

Dirk Meier's 1987 C64 strategy game for two commanders. The project includes the archived PRG, disassembly, analysis tools and an English browser port.

## Where to look

- The [archive and module index](disassembly/archive/CLAUDE.md) lists the 17 annotated modules. The archive listing comes from [the disassembler](tools/c64_disasm.py). Keep the original PRG and byte dumps intact.
- [Verification](docs/verification.md) explains how to check both listings, regenerate assets and compare the rules with ROM and VICE runs.
- [Original C64 bugs](docs/original_bugs.md) documents movement costs at the map boundaries and writes past the unit list. Keep the browser's bounds checks and count-based resets.
- [Memory layout](docs/memory_layout.md), [variables](docs/variables.md) and [disk saves](docs/save_format.md) document the address ranges and field reuse.
- [Startup](docs/title_screen.md), [screen and cursor](docs/screen_display.md) and [program flow](docs/program_flow.md) cover the C64 input, IRQs and phases.
- [Map](docs/map.md) and [units](docs/units.md) describe all 3,200 cells, 38 custom glyphs and 292 initial records. [Map data extraction](tools/extract_map_data.py) produces the two generated TypeScript files. [Map rendering](tools/extract_map.py) uses the same decoder.
- [Movement](docs/movement.md), [combat](docs/attack.md), [gate actions](docs/torphase.md) and [victory](docs/victory_conditions.md) cover the original rules.
- The [porting guide](PORTING.md) covers web implementation and tests. The [manual](manual/manual.md) covers browser play.

## Conventions and phase order

The C64 cursor and gate tables use one-based X/Y. Unit records, map offsets and web coordinates use zero-based X/Y. Gate territory is set by **X**. Eldoin has cursor X below 60 (map X below 59), Dailor the rest.

The outgoing slot is `2 * GAME_STATE + CURRENT_PLAYER + 1`. Each phase alternates Eldoin then Dailor.

| Slots | Phase | Meaning |
|-------|-------|---------|
| 1–2 | 0 · Bewegungsphase | Orthogonal steps cost the terrain being left. A legal final step can spend the last point |
| 3–4 | 1 · Angriffsphase | Units stay put. Field 3 counts attacks left and is reset to one before each side attacks |
| 5–6 | 2 · Torphase | Toggle surviving gates in the active player's territory. After slot 6 restore movement and count the completed round |

`$4FFF` is packed BCD and starts at zero. Eldoin wins after 15 complete rounds or when the last Dailor unit dies. Dailor wins by destroying Eldoin's Feldherr or moving any Dailor unit to map X = 0. Ownership follows type, with 133 Eldoin and 159 Dailor units at startup.
