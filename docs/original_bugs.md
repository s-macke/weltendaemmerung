# Bugs in the original C64 game

The [archived C64 game](../disassembly/archive/weltendaemmerung.bin) can charge for a step that never happens. It also writes past the unit list during phase changes. The browser avoids both bugs. A separate [one-pixel cursor shift](screen_display.md#one-pixel-cursor-shift) affects only the sprite position.

Coordinates here are zero-based. Movement points in the examples are decimal. A `$` prefix denotes hexadecimal.

## Losing movement points at the top or bottom edge

A selected unit can spend movement points without changing cells when the player pushes up on the top row or down on the bottom row. Even two adjacent cells can give different results.

### How to reproduce it

1. Start a new game with **F3**. Use joystick port 1 to move the cursor to an uncovered `ENDE` corner and press fire to end Eldoin's movement.
2. Switch to port 2 for Dailor. Press fire on the Blutsauger (Bloodsucker) at `(74, 1)`.
3. Give each direction in the table one short press. Watch **B** in the status line or use the [VICE monitor](verification.md#checking-the-original-bugs) to inspect the [unit record](units.md#unit-data-structure) at `$63A8`. The movement allowance is at `$63AB`.

| Input | Position afterwards | B | What the game read |
|-------|---------------------|--:|--------------------|
| Select | (74, 1) | 12 | Starting position |
| Up | (74, 0) | 11 | A legal step onto mountains |
| Up again | (74, 0) | 11 | `$FF` at `$9FFA` blocked entry |
| Left | (73, 0) | 10 | A legal step west |
| Up | (73, 0) | 9 | `$00` at `$9FF9` passed the entry test |

This trace came from VICE 3.10 with the original starting positions. RAM contents can differ between machines and runs. An Adler or Blutsauger accepts any destination byte below `$74`. If both attempts have the same result, check the byte at `$9FB0 + x` for another column and try there.

The same problem occurs at the bottom. In py65, running the original routines with a fresh VICE memory dump, the Blutsauger from `(74, 30)` reached `(74, 39)` with 3 points. One more down input left it there with 2. At `(78, 39)` the Blutsauger from `(78, 29)` kept both its remaining points. The bytes read were `$00` at `$5CCA` and `$FF` at `$5CCE` respectively.

### Why it happens

1. The [vertical movement checks](../disassembly/$0A70-$0BF2_movement.asm) at `$0AD5` and `$0AEB` calculate a neighboring row before checking the world boundary. The horizontal checks explicitly reject invalid columns.
2. `$0F82` subtracts one from the one-based row. At the top, zero wraps to `$FF` (255). At the bottom the result is 40. Applying `$5000 + 80 * row + x` reads `$9FB0–$9FFF` or `$5C80–$5CCF`. The [map](map.md) ends at `$5C7F`. The southern read lands in the [gap included in saves](save_format.md#save-file-structure).
3. If `$0B10` accepts that byte as terrain, `$0B01` charges the normal [cost of leaving the current cell](movement.md#movement-points-system). `$0B0C` stores the reduced balance.
4. Only then do the [scroll routines](../disassembly/$1A3F-$1E8A_utilities_render.asm) at `$1BDC` and `$1BF0` find the limit. The branch to `$1BEA` stops scrolling without refunding the points.

The [browser movement code](../web/src/game/MovementSystem.ts) checks both coordinates before reading terrain or spending points.

## Writes past the last unit record

The original resets movement and attack allowances past the end of the army list. The last of the **292** six-byte records occupies `$6672–$6677`. The next address, `$6678`, is already outside the list.

The [initializer](../disassembly/$0FAC-$12B0_game_logic.asm) recognizes the placement stream's `$FF` at `$1003`. The comparison leaves that value in A. At `$1012–$1014` it stores `$FF` at offset 4 from `$6678`, which is **`$667C`**. Both [reset loops](../disassembly/$20B7-$20E6_unit_management.asm) stop on **zero** at offset 4. They therefore process at least one extra record on a fresh game.

| When | Routine | Write outside the list |
|------|---------|------------------------|
| Entering either player's attack phase | `$20D3` | Stores `$01` at `$667B` |
| Finishing Dailor's gate phase | `$20C0` | Copies `$FF` from `$667C` to `$667B` |

The loops advance six bytes at a time. In the observed run, the next test at `$6682` found zero. Different RAM contents can allow further writes. The observed effect was a change to unrelated RAM. The test did not show a crash or an extra playable unit.

### How to verify it

Run the [VICE scenarios](verification.md#vice-integration-tests) and inspect `phases.log`. The scenario puts `$5A` at `$667B` so the writes are easy to see. The value becomes `$01` when Eldoin starts attacking, then `$FF` after Dailor finishes the gate phase. The [Python verifier](../tools/verify.py) also runs both reset routines without requiring VICE.

The [save file](save_format.md#why-there-is-no-reliable-terminator) ends at `$6678` inclusive. Loading it leaves `$667B` and `$667C` untouched, so the first reset after a load can behave differently. Read exactly 292 records, including the slots of destroyed units. The [browser resets](../web/src/game/GameState.ts) iterate over the unit array.
