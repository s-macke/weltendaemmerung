# Attack phase

Each side takes one **Angriffsphase** per round. Each surviving unit can make **one successful attack** during its side's phase. The cursor can move and scroll while aiming. The unit stays in place. See the [attack listing](../disassembly/$12B1-$15CC_attack_turn.asm) and [unit statistics](units.md#unit-statistics).

## Combat flow

```mermaid
flowchart TD
    A[Fire on a friendly unit with an attack left] --> B[Store attacker and turn cursor light red]
    B --> C[Move cursor and fire on target]
    C --> D{In range?}
    D -->|No| E[Cancel without spending attack]
    D -->|Yes| F{Eligible structure?}
    F -->|Yes| G[Spend attack and replace with pavement]
    F -->|No| H{Enemy unit?}
    H -->|No| E
    H -->|Yes| I[Spend attack and apply damage]
    I --> J{Defense exhausted?}
    J -->|Yes| K[Restore terrain and check victory]
    J -->|No| L[Update defense]
```

1. The first fire at `$12EE` checks ownership via `$12D4` and reads field 3 of the unit record. If nonzero, `$1303` writes color `$0A` to `$D027`, stores one-based X/Y in `$0355–$0356`, the type in `$0357` and the record pointer in `$0358–$0359`.
2. On the second fire the register reads back as `$FA`. `$1328` checks range, structure eligibility and enemy ownership. A failed range check or ordinary invalid target returns to the white cursor via `$13A6`. Firing on an uncovered `ENDE` corner is handled earlier at `$0ECF` and ends the phase.
3. For a valid hit, `$1445` clears the attacker's field 3. The [phase transitions](program_flow.md#phase-sequence) set this field to one before each side's attack phase. The browser uses `hasAttacked` and displays `Act` separately from movement.

## Range calculation

`$13AE` computes the Euclidean distance, discards the fractional part and accepts equality at `$13F3–$13F5`. For integer positions and range R the following tests agree.

```text
floor(sqrt(dx² + dy²)) <= R
dx² + dy² < (R + 1)²
```

The strict upper bound in the second form matters. A range-one attacker can hit all eight adjacent cells. Intervening terrain and other units do not block the shot.

| R | In range (absolute X,Y difference) | Out of range |
|--:|-----------------------------------|--------------|
| 1 | (1,0), (1,1) | (2,0) |
| 2 | (2,1), (2,2) | (3,0) |
| 8 | (8,4) | (8,5) |
| 12 | (12,4) | (13,0) |

### BASIC ROM calls

| Entry | Role in this calculation |
|-------|--------------------------|
| `$BC3C` | Convert the signed byte difference in A to the primary floating-point accumulator (FAC) |
| `$BC0C` | Copy rounded FAC to the second accumulator (ARG) |
| `$BA2B` | Multiply FAC by ARG to square the difference |
| `$BBCA` | Save the first square in temporary storage starting at `$57` |
| `$BA8C` | Load that first square into ARG after calculating the second |
| `$B86A` | Add the two squares |
| `$BF71` | Take the square root |
| `$BC9B` | Convert the result to an integer, with low byte at `$65` |

The primary exponent lives at `$61`. `$13E7` reads the attacker's packed BCD range from `$1027`. The Katapult's `$12` becomes binary `$0C` before comparison. The other ranges are single digits. The [browser predicate](../web/src/game/CombatSystem.ts) uses the squared form. The original ROM calculation was checked for every absolute map offset (80 × 40). See also the [C64 ROM routine map](https://skoolkid.github.io/sk6502/c64rom/maps/all.html).

## Damage calculation

A valid unit hit subtracts **base attack A plus a bonus of 0–4** from current defense V. `$1388` reads A from `$1047 + type`, and `$1567` adds the bonus in decimal mode. `$1396–$13A4` subtracts in BCD. Zero or an underflow result (`>= $5A` for the game's valid values) destroys the unit. There is no separate hit roll or retaliation.

### Bonus sequence

`$1568` initially reads `$E000` with the KERNAL visible. `$156D` increments the low byte of that instruction's operand at `$1569`. The high byte stays `$E0`, so the sequence repeats after 256 unit hits. The low three bits of each byte index the table at `$1579`.

| Low bits as a number | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7 |
|----------------------|--:|--:|--:|--:|--:|--:|--:|--:|
| Bonus | 0 | 1 | 1 | 2 | 2 | 3 | 3 | 4 |

For **KERNAL 901227-03**, the first five bonuses are `3, 3, 0, 4, 2`. A Schwertträger's first attack therefore deals 4 + 3 = 7 damage, reducing a target with V = 16 to 9. The full sequence averages 361/256 ≈ 1.410 points.

| Bonus | 0 | 1 | 2 | 3 | 4 |
|-------|--:|--:|--:|--:|--:|
| Hits per cycle | 81 | 68 | 44 | 47 | 16 |

Both players share the index. Failed attacks and structure destruction leave it unchanged. The C64 code modifies itself, so the index survives a jump back to `$080D` and is outside the [disk save](save_format.md). Different KERNAL versions may give different bonuses. The port starts each new game at index zero in the [derived 256-entry sequence](../web/src/data/damage.ts).

## Structure attacks

`$134C–$1361` tests the **action index** of the visible target. A unit standing on a structure hides it from direct siege attacks. A successful siege consumes the attack, turns the cell into pavement (`$71`) and skips the damage calculation.

| Visible target | Action | Eligible attackers |
|----------------|-------:|--------------------|
| Fortress pieces `$61–$68` and wall `$72` | 9 | Katapult (8), Lindwurm (12) |
| Other wall `$73` | 10 | None, despite the identical `MAUER` label |
| Closed western gate `$6F` | 6 | Katapult (8), Lindwurm (12), Rammbock (13) |
| Eastern gate, open site or destroyed gate | — | None |

A gate also requires one-based X below 60 and an enabled [gate site](torphase.md). Destroying it writes `$FF` to its flag, preventing reconstruction. All three siege types can also attack enemy units.

## Unit destruction and sound

`$13FD` marks the victim's Y as `$FF`, pushes its current terrain and calls the death sound at `$2197`. `$140E` restores the screen glyph, color and map byte. `$1429–$143F` checks the [commander and Dailor count victories](victory_conditions.md).

`$15AC` dispatches unit sounds through 16 little-endian addresses at `$158A–$15A9`. It writes the chosen address into the operand of the `JSR` at `$15BA`. The on-disk operand `$0457` is a placeholder. The [victory fanfare](victory_conditions.md#victory-display) uses a separate frequency table at `$1512`.
