# Verifying the C64 analysis and web port

Run the commands below from the repository root. The reference is [the supplied PRG](../disassembly/archive/weltendaemmerung.bin), SHA-256 `e6c33c3c727a14303a83f39d304abcf67170fe4750695c5ab1428cf0ca03f62b`. Its first two bytes (`01 08`) specify the load address. The remaining 7,127 bytes occupy `$0801–$23D7`.

Matching the reference checks the transcription of this particular file. It does not authenticate the file against an independent historical copy. The [contemporary instructions](https://stcarchiv.de/happy-computer/1987/04/weltendaemmerung) provide a second source for player objectives and controls.

## Listings, reference tables and graphics

Use a Python 3 environment with Pillow and py65 installed. No ROMs are required for these checks.

```sh
python3 -m pip install Pillow py65==1.2.0
python3 -B tools/verify.py
```

[verify.py](../tools/verify.py) works in memory and leaves the repository files in place. It performs the following checks.

- Compare the 151 official opcode names and addressing modes with py65. Assemble the generated archive and the 17 annotated listings independently, resolving labels in two passes and checking module boundaries. Compare the addresses of individual instructions with the disassembler’s control flow analysis.
- Start at the BASIC `SYS 2061` entry. Follow both IRQ installations and every entry in the self-modified unit-sound call table. The two listings have 2,087 instructions, 4,648 instruction and operand bytes and 2,479 literal bytes. Byte equality alone cannot verify comments or prove that every possible code path was discovered.
- Compare generated assembly and TypeScript with the files in the tree. Check that running the variable annotator again would leave hand-written notes, immediate values and literal data intact. Check the [variable names and the 12 operand bytes modified by the program](variables.md#self-modifying-code).
- Execute the original map decoder, unit initializer, ownership test, character loader, color lookup and movement routines in py65. Compare the 3,200 terrain cells, 292 placements, two sets of 38 PNG tiles and both map images. The images use the stored glyphs before animation.
- Compare the documented 16 unit types, 64 stat values, 48 movement table values and 13 gate positions with the binary. Exercise 560 destination cases and 256 cost deductions, including a final move with too few points to pay the whole cost. Check the original [record overrun](save_format.md#why-there-is-no-reliable-terminator).

### Optional ROM checks

Use a local C64 ROM directory containing `basic-901226-01.bin` and `kernal-901227-03.bin`. Adjust the example path for your VICE installation. ROM files are not included here.

```sh
python3 -B tools/verify.py --rom-dir /usr/share/vice/C64
python3 -B tools/verify.py --rom-dir /usr/share/vice/C64 --full-range
```

Both modes execute `$1567` for a complete 256-hit cycle and compare the results with [the web bonus table](../web/src/data/damage.ts). The first mode checks 11 distance samples, including a negative delta. The full mode executes the [original range calculation](attack.md#range-calculation) for all 3,200 absolute displacements on this map. The browser independently tests each displacement for all 16 unit types.

## VICE integration tests

With `x64sc` and `c1541` on PATH and the corresponding ROMs available, run the following. The tested emulator was VICE 3.10 with KERNAL 901227-03.

```sh
python3 -B tools/verify_vice.py
```

[verify_vice.py](../tools/verify_vice.py) creates a temporary directory, copies the supplied PRG there and formats a fresh D64 image. It runs the [monitor scenarios](../tools/vice_scenarios.py) in separate emulator processes. To keep the monitor commands, logs, screenshots in screen-code form, disk image and memory dumps, choose a **new** output directory. To recheck retained results without starting VICE, use `--inspect`.

```sh
python3 -B tools/verify_vice.py --output /tmp/welt-vice
python3 -B tools/verify_vice.py --inspect /tmp/welt-vice
```

| Scenario | What it exercises |
|----------|-------------------|
| `bootstrap` | New game, map and placement pointers, counters, glyph RAM, viewport and initial status |
| `edge` | Dailor moves from column 1 to 0 with Eldoin's commander alive |
| `commander` | A Lindwurm kills Eldoin's Feldherr |
| `last` | The final counted Dailor unit dies |
| `fifteen` | All 90 phase advances, 14 continue prompts and the round-limit victory |
| `actions` | Gate under an eagle, movement costs, cursor scrolling, diagonal attack and allowance |
| `range` | Eleven distance examples at the actual comparison |
| `phases` | Six phase slots, attack resets, restored movement and the extra record write |
| `siege` | The two straight walls, fortress masonry and western and eastern gate behavior |
| `only-save` and `only-load` | A 5,771-byte PRG named A, extracted with `c1541` and reloaded through F1 |

The monitor prepares controlled positions in RAM to isolate each rule. It injects direction and fire values just after the joystick poll. The 15-round run starts with the normal counter and fires on a corner each time. The disk test puts recognizable bytes into the [saved gap and trailing byte](save_format.md). It compares the extracted file and fresh load with that run's own pre-save memory. Unused RAM can differ across runs.

### Checking the original bugs

- The `phases` scenario checks the [writes past the last unit](original_bugs.md#writes-past-the-last-unit-record). In the dumps starting at `$6672`, inspect offsets 9 and 10 for `$667B` and `$667C`.
- The [top-edge example](original_bugs.md#how-to-reproduce-it) is a separate manual check. The automated `edge` scenario tests Dailor's **western victory**. For the top-edge check, use the VICE monitor commands below before and after each step. The first line reads the Bloodsucker's record. The second reads the two off-map bytes for columns 73 and 74.

```text
m 63a8 63ad
m 9ff9 9ffa
```

## Browser tests

See [the porting guide](../PORTING.md#run-and-test) for dependency installation. With Chromium installed, run the following.

```sh
npm --prefix web run build
npm --prefix web test
```

The suite includes rule checks against the PRG and browser tests starting at the title screen. The build type-checks the source, tests and Playwright configuration. The tests cover mouse, touch and keyboard input, scrolling, combat, gates, the playable 15th round, a Bloodsucker reaching the west edge and restarting after victory.

## Regenerating files

These commands **write files**. Run the verifier again after regeneration.

```sh
python3 -B tools/c64_disasm.py disassembly/archive/weltendaemmerung.bin -o disassembly/archive/weltendaemmerung.asm
python3 -B tools/annotate_variables.py
python3 -B tools/extract_map_data.py
python3 -B tools/extract_tiles.py
python3 -B tools/extract_map.py
```

The disassembler recognizes this payload by its digest. Its game-specific entry points and names do not apply to unrelated PRGs. The archive listing is generated. The [split listings](../disassembly/archive/CLAUDE.md#module-index) retain manual explanations, and the annotation script only adds missing variable notes. The tile extractor writes `assets/tiles/`. If glyphs intentionally change, copy the corresponding tiles into `web/public/tiles/` as well.
