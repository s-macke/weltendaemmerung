# Movement

During **Bewegungsphase** (`$034A = 0`), fire on a friendly unit to toggle movement selection. Use the joystick to move it one cell at a time. The unit stays on the map when deselected. A free cursor can move and scroll during all three phases, including while choosing an attack target. Only a selected unit in phase 0 can change its position.

## Movement points system

The [six-byte record](units.md#unit-data-structure) stores current B at offset 3 and maximum B at offset 4. Both start with the packed BCD value at `$1037 + type`. A value of `$10` means ten points.

**The game checks the destination for entry, then charges for leaving the source.** A unit with any points left can take a legal last step even if it cannot pay the full cost. For normal point totals this is equivalent to `remaining = max(0, B - cost(source, type))`.

In VICE a Schwertträger with ten points went from meadow to forest with **9** left, back to meadow with **7**, then onto a river with **6**. With B set to one on the river, it reached pavement with **0** left. A further movement attempt at zero cancels selection (`$09C2 → $12B6`).

## Terrain movement costs

### Destination rules

`$0B10` reads the candidate map cell. Carry clear permits entry, carry set blocks it. A unit glyph (`$74` or higher) blocks every unit, including a flier.

| Unit | May enter, provided the cell is vacant |
|------|----------------------------------------|
| Adler (2), Blutsauger (9) | All on-map terrain including walls, closed gates and mountains |
| Kriegsschiff (4) | River (`$6B`) only |
| All other types, including Lindwurm (12) | Meadows (`$69–$6A`), river (`$6B`), forest (`$6C`), ENDE (`$6D`), swamp (`$6E`) and pavement (`$71`) |

Closed gates (`$6F`), mountains (`$70`), fortress masonry (`$61–$68`) and both wall variants (`$72–$73`) block ordinary ground units. An uncovered `ENDE` corner is a valid destination for those units. Firing there while it is uncovered advances the [phase](program_flow.md#phase-sequence).

### Unit-specific cost tables

`$0B82` selects these tables from the **old** terrain in offset 5. All other source codes cost one point. The two zeros for ships are unreachable in normal play.

**River** uses the table at `$0BC3` for terrain `$6B`.

```
Index: 0  1  2  3  4  5  6  7  8  9  10 11 12 13 14 15
Cost:  4  4  1  4  1  4  4  2  4  1  2  2  4  4  5  2
```

**Forest** uses the table at `$0BD3` for terrain `$6C`.

```
Index: 0  1  2  3  4  5  6  7  8  9  10 11 12 13 14 15
Cost:  2  2  1  3  0  4  2  2  4  1  2  2  1  3  7  2
```

**Swamp** uses the table at `$0BE3` for terrain `$6E`.

```
Index: 0  1  2  3  4  5  6  7  8  9  10 11 12 13 14 15
Cost:  3  3  1  3  0  4  3  3  4  1  3  3  1  4  7  4
```

### Unit Cost Summary

| Unit          | Type  | River   | Forest | Swamp |
|---------------|-------|---------|--------|-------|
| Sword Bearers | 0     | 4       | 2      | 3     |
| Archers (E)   | 1     | 4       | 2      | 3     |
| Eagle         | 2     | 1       | 1      | 1     |
| Spear Bearers | 3     | 4       | 3      | 3     |
| Warship       | 4     | 1       | N/A    | N/A   |
| Cavalry       | 5     | 4       | 4      | 4     |
| Commander (E) | 6     | 4       | 2      | 3     |
| Archers (D)   | 7     | 2       | 2      | 3     |
| Catapult      | 8     | 4       | 4      | 4     |
| Bloodsucker   | 9     | 1       | 1      | 1     |
| Axe Men       | 10    | 2       | 2      | 3     |
| Commander (D) | 11    | 2       | 2      | 3     |
| Dragon/Wyrm   | 12    | 4       | 1      | 1     |
| Battering Ram | 13    | 4       | 3      | 4     |
| Wagon Drivers | 14    | 5       | 7      | 7     |
| Wolf Riders   | 15    | 2       | 2      | 4     |

A Lindwurm is especially cheap to move out of forest and swamp. It pays four to leave a river. See [unit statistics](units.md#unit-statistics) for maximum B.

## Movement algorithm

```mermaid
flowchart TD
    A[Direction input] --> B{Moving a selected unit?}
    B -->|No| C[Move cursor or scroll]
    B -->|Yes| D{Points left?}
    D -->|No| E[Drop selection]
    D -->|Yes| F[Restore terrain at source]
    F --> G{Entry test passes?}
    G -->|No| H[Put unit back at source]
    G -->|Yes| I[Deduct source cost and clamp to zero]
    I --> N{Trying to cross the top or bottom map edge?}
    N -->|Yes| O[Stay in place without a refund]
    N -->|No| J[Update position and save destination terrain]
    J --> K{Dailor at x = 0?}
    K -->|Yes| L[Dailor wins]
    K -->|No| M[Refresh status]
```

1. `$09B4` calls `$0A70` to check phase and cursor color. `$09C5` saves the record pointer in `$0350–$0351` and the **unit glyph** in `$0352`. It restores the latest terrain from field 5 to both screen and map.
2. The selected-unit handlers validate the destination before moving the sprite. `$0B01` calls `$0B82` in decimal mode. The code temporarily leaves decimal mode to convert the action index to a type, then subtracts the table cost in BCD. `$0BB4–$0BC2` clamps results at or above `$20` to zero. This catches underflow because the largest valid B is `$15`.
3. `$09F2` writes the glyph back to screen and map, saves zero-based X and Y in the record and stores the destination's terrain in offset 5. If blocked, it puts the glyph back on the same cell. The sound path depends on the type and `$0353`. For example, commanders call `$209C` via `$0B78` on legal entry.
4. `$08D0` calls `$23C3` after movement. A Dailor unit at map `x=0` [wins immediately](victory_conditions.md), even on its last point.

## Joystick and scrolling

`$088D` selects port 1 for Eldoin and port 2 for Dailor. The program inverts the five active-low bits. Fire alone triggers the action handler on a new press. Fire together with a direction reduces the repeat delay.

| Bit | Meaning | Direction handler | Unit validation | Scroll routine |
|----:|---------|-------------------|-----------------|----------------|
| 0 | Up | `$08ED` | `$0AD5` | `$1BDC` |
| 1 | Down | `$0911` | `$0AEB` | `$1BF0` |
| 2 | Left | `$092E` | `$0AA3` | `$1BBE` |
| 3 | Right | `$096F` | `$0ABB` | `$1BCC` |
| 4 | Fire | `$08AA` | — | — |

The loop tests up, down, left, then right. When moving a unit it stops after the first direction, so a unit moves orthogonally. A free cursor can continue to a second direction on the same poll. At an edge of the 38 × 19 viewport, the scroll routines bound the offsets to X = 0–42 and Y = 0–21.

The horizontal validators explicitly reject columns outside 0–79. At the top and bottom, the C64 tests a byte outside the map before the scroll routine checks the limit. If the byte passes the entry test, the unit **loses points without moving**. See the [edge traces and reproduction steps](original_bugs.md#losing-movement-points-at-the-top-or-bottom-edge). The web port bounds both axes before looking up terrain.

## Movement reset mechanics

Ending Dailor's movement and ending Eldoin's attack each call `$20D3`. It writes one to field 3 for all records. During the attack phase this byte means **attacks remaining**. `$1445` clears the attacker's byte on a successful attack. After Dailor's gate phase `$20C0` copies field 4 back into field 3, ready for the next round. See the [phase sequence](program_flow.md#phase-sequence) and the [writes past the last record](original_bugs.md#writes-past-the-last-unit-record).

The [web pathfinder](../web/src/game/MovementSystem.ts) applies the same entry test and source cost to each orthogonal step. Its reachability search stops at zero points. The port tracks the attack allowance separately.
