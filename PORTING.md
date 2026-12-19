# Weltendämmerung web port

The English browser version follows the rules of the archived C64 program. Two people share one device. See the [player manual](manual/manual.md) for controls and the [original brief](README.md#web-port) for the scope.

## Run and test

Use the Node.js version supported by the locked Vite package. From the repository root, run the following commands.

```sh
npm --prefix web ci
npm --prefix web run dev
```

Vite prints the local URL. For a production build and the Playwright suite, run the following from `web/`.

```sh
npm run build
npx playwright install chromium
npm test
```

Playwright starts Vite on `127.0.0.1:5174`. To use a compatible local Chromium binary, set `PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH` to its path. The [verification guide](docs/verification.md) also covers testing the C64 transcription and generated data.

## Architecture

Vite builds the [HTML shell](web/index.html) and strict TypeScript under [web/src/](web/src/). Tailwind CSS and the individual screen styles provide the interface. The map uses an HTML canvas with smoothing disabled. The header, status bar, title and victory screens are DOM elements.

| Area         | Source                                                   | Responsibility                                                                           |
|--------------|----------------------------------------------------------|------------------------------------------------------------------------------------------|
| Main loop    | [main.ts](web/src/main.ts)                               | Load 38 tiles, show the title, handle input, render and report victories                 |
| Game data    | [data/](web/src/data/)                                   | Original terrain, placements, gate sites, stats, movement costs and damage bonuses       |
| Types        | [types/game.ts](web/src/types/game.ts)                   | Coordinates, player, phase, terrain and unit fields                                      |
| State        | [GameState.ts](web/src/game/GameState.ts)                | Living units, current terrain, gate and wall changes, player, phase, counters and winner |
| Rules        | [game/](web/src/game/)                                   | Movement, combat, gate actions, phase transitions and victory                            |
| Map overlays | [CursorRenderer.ts](web/src/rendering/CursorRenderer.ts) | Selection, routes, range, legal targets and gates                                        |
| Screens      | [screens/](web/src/screens/)                             | Title, game header, status and victory presentation                                      |

The browser uses ordinary integers. C64 table values written in packed BCD are converted to their decimal values. The port omits SID audio and disk saves. Starting a new game resets the terrain, counters and bonus sequence. The C64 can retain modified operands if restarted without reloading the PRG.

The browser deliberately avoids two [original C64 bugs](docs/original_bugs.md). It rejects off-map steps before charging movement and limits phase resets to the units in `GameState.units`.

## Source Documentation Reference

| Topic                             | Documentation                                            |
|-----------------------------------|----------------------------------------------------------|
| Movement rules, terrain costs     | [docs/movement.md](docs/movement.md)                     |
| Combat formulas, range, damage    | [docs/attack.md](docs/attack.md)                         |
| Torphase fortification mechanics  | [docs/torphase.md](docs/torphase.md)                     |
| Unit types, statistics, placement | [docs/units.md](docs/units.md)                           |
| Victory conditions, win states    | [docs/victory_conditions.md](docs/victory_conditions.md) |
| Turn structure, state machine     | [docs/program_flow.md](docs/program_flow.md)             |
| Screen layout, phase display      | [docs/screen_display.md](docs/screen_display.md)         |
| Map structure, terrain types      | [docs/map.md](docs/map.md)                               |
| Memory layout, data structures    | [docs/memory_layout.md](docs/memory_layout.md)           |
| Original bugs and reproduction    | [docs/original_bugs.md](docs/original_bugs.md)           |
| Title screen, startup sequence    | [docs/title_screen.md](docs/title_screen.md)             |

## Data extraction

Run `python3 tools/extract_map_data.py` at the repository root to regenerate [map.ts](web/src/data/map.ts) and [initialUnits.ts](web/src/data/initialUnits.ts). [extract_map.py](tools/extract_map.py) uses the same decoder for the [terrain](assets/map.png) and [starting positions](assets/map_with_units.png). [extract_tiles.py](tools/extract_tiles.py) writes PNGs into [assets/tiles/](assets/tiles/). The web copies live in [web/public/tiles/](web/public/tiles/).

See [the memory layout](docs/memory_layout.md#original-binary-offsets) for the corresponding file offsets and C64 addresses.

### Map and units

The [map stream](docs/map.md) expands to **80 × 40** cells. Each character in a map row identifies a terrain glyph. Keep the original codes available because the two straight walls have different siege rules.

| Char | Hex Code  | Terrain                              |
|------|-----------|--------------------------------------|
| M    | 0x69      | Meadow (variant 1)                   |
| m    | 0x6A      | Meadow (variant 2)                   |
| R    | 0x6B      | River                                |
| F    | 0x6C      | Forest                               |
| E    | 0x6D      | ENDE corner (end phase)              |
| S    | 0x6E      | Swamp                                |
| G    | 0x6F      | Gate                                 |
| X    | 0x70      | Mountains                            |
| P    | 0x71      | Pavement                             |
| W    | 0x72      | Wall (action 9)                      |
| w    | 0x73      | Wall (action 10)                     |
| 1-8  | 0x61–0x68 | UI frame elements and fortress walls |

Use `GameState.getTerrainCode(pos)` when rendering current terrain and `getTerrainAt(pos)` for its category. These include changes to gates and walls. Draw living units over that layer. The C64 stores the visible glyph in the map and its underlying terrain in field 5. Separate layers preserve the same behavior when a unit moves or dies.

All web coordinates and [unit records](docs/units.md) are zero-based. Subtract one from **both axes** of a C64 cursor or gate-table entry. A unit's owner follows its type. Types 0–6 are Eldoin (133 units), types 7–15 Dailor (159 units). The five Eldoin pieces starting in the eastern half remain Eldoin's. `y = 255` marks a destroyed unit. `$74 + type` is the C64 glyph and `22 + type` is the PNG index.

## Turn system

[TurnManager](web/src/game/TurnManager.ts) advances one [phase slot](docs/program_flow.md#phase-sequence) per press. The slot number is `phase * 2 + player + 1`.

| Slot | Phase | Player | Transition                                                    |
|-----:|-------|--------|---------------------------------------------------------------|
| 1    | MOV   | Eldoin | Dailor moves                                                  |
| 2    | MOV   | Dailor | Reset attack flags and start Eldoin's attack                  |
| 3    | ATK   | Eldoin | Reset attack flags and start Dailor's attack                  |
| 4    | ATK   | Dailor | Eldoin operates gates                                         |
| 5    | FOR   | Eldoin | Dailor operates gates                                         |
| 6    | FOR   | Dailor | Restore movement, increment `turnCounter` and check the limit |

The header uses `currentRound`, starting at 1. `turnCounter` tracks completed rounds, starting at 0 like `$4FFF`. Round 15 begins after 84 advances and ends after 90. The port proceeds directly into play between rounds, skipping the C64 disk prompt. Movement and `hasAttacked` are separate fields. The C64 reuses field 3 for both purposes.

## Movement system

[MovementSystem](web/src/game/MovementSystem.ts) and the [terrain tables](web/src/data/terrain.ts) implement [`$0B10` and `$0B82`](docs/movement.md).

1. Require an active, living friendly unit with points left during MOV. Reject off-map, occupied and nonorthogonal steps.
2. Check permission using the **destination**. Eagles and Bloodsuckers can enter any vacant terrain. Warships require river. Ground units can enter rivers and ENDE, while mountains, closed gates and walls block them.
3. Charge the **source**. River, forest and swamp use the type-specific tables. Other cells cost one. Clamp the remaining balance at zero. One remaining point is enough for any legal last step.
4. Commit the step and check the western edge immediately. Stop at victory, even inside a longer path.

The route preview uses Dijkstra's algorithm with the same entry and cost rules. Capping the cumulative cost at the starting balance admits the final step. Never expand a node with no movement left or a winning Dailor position.

## Combat system

[CombatSystem](web/src/game/CombatSystem.ts) uses the [original attack rules](docs/attack.md). Selection requires ATK, a living friendly unit and an unused attack. The next click attempts the attack and clears selection. Only a valid hit spends the attack.

- **Range** uses `dx*dx + dy*dy < (range + 1) ** 2`. The ROM truncates distance. At range 1 a diagonal neighbor is valid. At range 8 an offset of (8,3) is valid. The range preview and legality checks use the same predicate.
- **Damage** is base attack plus `DAMAGE_BONUSES[damageIndex]`. The [256 bonuses](web/src/data/damage.ts) are derived outcomes for KERNAL 901227-03. Both players share the index. Advance it modulo 256 after each successful hit on a unit. At defense ≤ 0 mark the unit destroyed and check victory.
- **Siege** uses the visible code. Catapults and Dragons destroy `$61–$68` and `$72`. The `$73` wall has a different action index and survives. These two types and Battering Rams can destroy closed, enabled western gates. Occupied structures cannot be targeted directly. A successful siege makes pavement, spends the attack and leaves the bonus index unchanged.

## Torphase (fortification)

The [13 gate sites](web/src/data/gates.ts) match the [C64 coordinate tables](docs/torphase.md#position-table). In the browser, Eldoin controls the ten sites at `x < 59` and Dailor the three at `x >= 59`. For example, C64 cursor `(5,6)` becomes map `(4,5)`.

[FortificationSystem](web/src/game/FortificationSystem.ts) accepts surviving sites in the active player's territory during FOR. Opening an Eldoin gate exposes pavement (`$71`). A Dailor gate opens to meadow (`$69`). Another click restores the gate (`$6F`). The terrain can change beneath a unit and persists after departure or death. Destruction by siege permanently disables the gate.

## Victory conditions

[VictoryChecker](web/src/game/VictoryChecker.ts) distinguishes [four outcomes](docs/victory_conditions.md). Successful movement, lethal hits and round completion can end play. Once a winner exists, further actions and phase changes are disabled.

| Browser condition    | Result                                          |
|----------------------|-------------------------------------------------|
| `westEdge`           | Dailor wins with any living unit at `x = 0`     |
| `commanderDestroyed` | Dailor wins when Eldoin's type 6 Commander dies |
| `annihilation`       | Eldoin wins when no Dailor units survive        |
| `turnLimit`          | Eldoin wins after 15 complete rounds            |

The two C64 Dailor paths share selector `$11`. The browser gives each outcome a separate explanation. **Play Again** returns to the title.

## Screen layout and controls

The browser uses a 320 × 152 canvas for **40 × 19** tiles, with scroll limits 40 and 21. The framed [C64 display](docs/screen_display.md) shows **38 × 19** cells. The cursor starts on the Commander at map (19,12). Map and unit PNGs use the [C64 foreground mapping](docs/map.md#color-mapping). The browser adds reachability, path, attack and gate overlays.

| Input                               | Effect                                                                   |
|-------------------------------------|--------------------------------------------------------------------------|
| Enter or Start Game                 | Leave the title after the tiles load                                     |
| Arrow keys, edge hover or dragging  | Pan during every phase                                                   |
| Left click or tap                   | Select, move, attempt an attack or operate a gate                        |
| Right click                         | Cancel selection                                                         |
| End Turn, Space or uncovered corner | Advance one slot. A selected legal move onto the corner takes precedence |

[main.ts](web/src/main.ts) handles mouse and touch input, including edge scrolling for the mouse and drag scrolling for touch. The status bar shows terrain, the hovered or selected unit, range, movement or attacks left, attack power and defense. See the [illustrated manual](manual/manual.md).

## Regression checks

- [Rule tests](web/tests/rules.spec.ts) compare placement, stats, costs and gates with the archived PRG. They cover all unit types and map offsets for range, each victory, the last movement point, occupied gates, both wall codes and persistent damage.
- [Browser play tests](web/tests/play.spec.ts) drive the title, scrolling, movement, attacks, gates, phase controls and victories through the UI.
- [Navigation tests](web/tests/cursor-keys.spec.ts) compare canvas pixels after redraw and check all viewport boundaries independently of the surrounding fade and scanlines.
- [C64 checks](docs/verification.md) independently compare the listings, data files, reference tables, original machine routines and recorded emulator behavior.
