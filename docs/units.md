# Weltendaemmerung Unit System

This document describes the unit types, statistics, and initial placement in the game.

## Unit Data Structure

The 292 records start at `$5FA0`, one per placement pair. Record `i` starts at `$5FA0 + 6*i`.

| Offset | Source | Description |
|-------:|--------|-------------|
| 0 | placement | Zero-based X (0–79) |
| 1 | placement | Zero-based Y (0–39), or `$FF` when destroyed |
| 2 | `$1017,X` | Current defense V, reduced by hits |
| 3 | `$1037,X` | Current movement B, reused for attacks remaining |
| 4 | `$1037,X` | Maximum movement, copied to offset 3 after each round |
| 5 | map | Terrain currently under the unit, including any [gate change](torphase.md) |

Here X in the source column is the type index. Fields 2–4 use packed BCD. The map stores the unit glyph. The type, range and attack are derived from that glyph and the tables. The lookup at `$1FF6` adds one to each stored coordinate before comparing it with the cursor. See the [save format](save_format.md#why-there-is-no-reliable-terminator) for the reset loops' zero test and the actual end of the array.

## Unit Types

A unit glyph is `$74 + type`. Its `ACTION_UNIT` value is `glyph - $69`. The type determines ownership.

- **Eldoin** controls types 0–6, with action indices `$0B–$11`.
- **Dailor** controls types 7–15, with action indices `$12–$1A`.

### Unit Statistics

Each table holds 16 packed BCD values. Defense (`V` at `$1017`) and movement (`B` at `$1037`) initialize the unit records. Range (`R` at `$1027`) and attack (`A` at `$1047`) are constant for each type.

### Eldoin's Units (Types 0-6)

| Idx | German        | English       | R | B  | A  | V  | Tile  | Action |
|-----|---------------|---------------|---|----|----|----|-------|--------|
| 0   | Schwertträger | Sword Bearers | 1 | 10 | 4  | 16 | `$74` | `$0B`  |
| 1   | Bogenschützen | Archers       | 8 | 10 | 5  | 12 | `$75` | `$0C`  |
| 2   | Adler         | Eagle         | 2 | 12 | 7  | 11 | `$76` | `$0D`  |
| 3   | Lanzenträger  | Spear Bearers | 2 | 10 | 5  | 14 | `$77` | `$0E`  |
| 4   | Kriegsschiff  | Warship       | 8 | 8  | 20 | 18 | `$78` | `$0F`  |
| 5   | Reiterei      | Cavalry       | 5 | 15 | 6  | 10 | `$79` | `$10`  |
| 6   | Feldherr      | Commander     | 1 | 10 | 6  | 16 | `$7A` | `$11`  |

Destroying Eldoin's Feldherr (`ACTION_UNIT = $11`) wins the game for Dailor.

### Dailor's Units (Types 7-15)

| Idx | German        | English       | R  | B  | A  | V  | Tile  | Action |
|-----|---------------|---------------|----|----|----|----|-------|--------|
| 7   | Bogenschützen | Archers       | 8  | 10 | 5  | 12 | `$7B` | `$12`  |
| 8   | Katapult      | Catapult      | 12 | 9  | 1  | 5  | `$7C` | `$13`  |
| 9   | Blutsauger    | Bloodsucker   | 1  | 12 | 8  | 10 | `$7D` | `$14`  |
| 10  | Axtmänner     | Axe Men       | 1  | 10 | 4  | 16 | `$7E` | `$15`  |
| 11  | Feldherr      | Commander     | 1  | 10 | 6  | 16 | `$7F` | `$16`  |
| 12  | Lindwurm      | Dragon/Wyrm   | 2  | 10 | 30 | 30 | `$80` | `$17`  |
| 13  | Rammbock      | Battering Ram | 1  | 10 | 1  | 5  | `$81` | `$18`  |
| 14  | Wagenfahrer   | Wagon Drivers | 7  | 14 | 10 | 16 | `$82` | `$19`  |
| 15  | Wolfsreiter   | Wolf Riders   | 3  | 12 | 8  | 18 | `$83` | `$1A`  |

Bogenschützen (1 and 7) and Feldherr (6 and 11) share names and base statistics across factions. Their ownership and movement costs follow their respective type indices. Killing Dailor's Feldherr counts as one Dailor casualty.

### Unit Name Resolution

`$1F1C` derives `ACTION_UNIT`. The byte at `$1D39 + ACTION_UNIT` selects a string at `$1DBE + offset`. `$1E9A` prints through the byte preceding `$5C`. The list below transliterates the umlauts in the custom character set.

```
Index $0B (type 0): offset $37 → SCHWERTTRAEGER
Index $0C (type 1): offset $45 → BOGENSCHUETZEN
Index $0D (type 2): offset $53 → ADLER
Index $0E (type 3): offset $59 → LANZENTRAEGER
Index $0F (type 4): offset $66 → KRIEGSSCHIFF
Index $10 (type 5): offset $73 → REITEREI
Index $11 (type 6): offset $9A → FELDHERR
Index $12 (type 7): offset $45 → BOGENSCHUETZEN (same as type 1)
Index $13 (type 8): offset $7C → KATAPULT
Index $14 (type 9): offset $85 → BLUTSAUGER
Index $15 (type 10): offset $90 → AXTMAENNER
Index $16 (type 11): offset $9A → FELDHERR (same as type 6)
Index $17 (type 12): offset $A3 → LINDWURM
Index $18 (type 13): offset $AC → RAMMBOCK
Index $19 (type 14): offset $B5 → WAGENFAHRER
Index $1A (type 15): offset $C1 → WOLFSREITER
```

### Ownership check

`$12D4` splits the unit action indices at `$12`. This also explains the threshold in the [west-edge check](victory_conditions.md). The starting X coordinate is unreliable for ownership. Five Eldoin units start at `x >= 40`.

## Initial Unit Placement

The [placement routine](../disassembly/$0FAC-$12B0_game_logic.asm) at `$0FAC–$1016` reads `$1057–$12B0`. The stream has 17 type markers (type 9 occurs twice), 292 distinct coordinate pairs and a final `$FF`. A marker `$80–$8F` sets the type for all following pairs until the next marker.

| Faction | Types in order | Starting counts in that order | Total |
|---------|----------------|--------------------------------|------:|
| Eldoin | 0–6 | 27, 34, 16, 31, 6, 18, 1 | 133 |
| Dailor | 7–15 | 35, 4, 20, 66, 1, 2, 4, 8, 19 | 159 |

For each pair the routine copies X and Y, defense and both movement fields. It replaces the map cell with `$74 + type` and saves the previous terrain in field 5. The lone Eldoin Feldherr starts at zero-based `(19,12)`. Only Dailor has a live counter, initialized to binary `$9F` at `$4FF0`.

![Starting positions, Eldoin in yellow and Dailor in black](../assets/map_with_units.png)
