# Torphase (gate phase)

Each player may toggle any of their surviving gate sites, including occupied sites, during phase 2. Fire at an eligible location to open or close it. Fire on an uncovered `ENDE` corner to finish. There is no per-gate action counter.

| Current terrain          | Eldoin's action          | Dailor's action                  |
|--------------------------|--------------------------|----------------------------------|
| Closed gate (`$6F`)      | Open to pavement (`$71`) | Open to meadow (`$69`)           |
| Open, active site        | Close to `$6F`           | Close to `$6F`                   |
| Site destroyed in combat | Disabled permanently     | No eastern sites can be attacked |

## Territory

At `$0EE0` the program loads **cursor X** from `$034B` and compares it with `$3C` (60). Eldoin controls one-based columns 1–59 and Dailor controls 60–80. The [browser data](../web/src/data/gates.ts) uses zero-based coordinates, so the boundary there is `x < 59` versus `x >= 59`. Y identifies the site within that territory.

## Gate Positions

There are **13 fixed gate positions** on the map. The cursor must be on one of these positions for torphase actions to work.

### Position Table

| Index | X (hex) | Y (hex) | X (dec) | Y (dec) | Territory |
|-------|---------|---------|---------|---------|-----------|
| 0     | `$05`   | `$06`   | 5       | 6       | Eldoin    |
| 1     | `$11`   | `$05`   | 17      | 5       | Eldoin    |
| 2     | `$1D`   | `$0A`   | 29      | 10      | Eldoin    |
| 3     | `$0E`   | `$15`   | 14      | 21      | Eldoin    |
| 4     | `$2A`   | `$15`   | 42      | 21      | Eldoin    |
| 5     | `$2F`   | `$15`   | 47      | 21      | Eldoin    |
| 6     | `$34`   | `$15`   | 52      | 21      | Eldoin    |
| 7     | `$19`   | `$19`   | 25      | 25      | Eldoin    |
| 8     | `$05`   | `$23`   | 5       | 35      | Eldoin    |
| 9     | `$0B`   | `$22`   | 11      | 34      | Eldoin    |
| 10    | `$46`   | `$07`   | 70      | 7       | Dailor    |
| 11    | `$45`   | `$11`   | 69      | 17      | Dailor    |
| 12    | `$4B`   | `$22`   | 75      | 34      | Dailor    |

The table uses **one-based** cursor coordinates. Subtract one from both X and Y to get a map cell or unit position. The 13 X bytes are at `$0F5D–$0F69` and the 13 Y bytes at `$0F6A–$0F76`. The first ten belong to Eldoin and the last three to Dailor.

## Validation and updates

```mermaid
flowchart TD
    A[Fire in own territory] --> B{Fixed site and flag enabled?}
    B -->|No| C[No change]
    B -->|Yes| D{Unit present?}
    D -->|Yes| E[Read field 5]
    D -->|No| F[Read map glyph]
    E --> G[Toggle gate or open terrain]
    F --> G
    G --> H{Unit present?}
    H -->|Yes| I[Update field 5 and keep unit visible]
    H -->|No| J[Update screen, color and map]
```

- `$0F8C` searches sites 12 down to 0 and checks the sign bit of `$4FF2 + index`. An unmatched coordinate or negative flag exits the calling operation.
- `$0F06` uses `$034E` as an occupant marker. For a unit, `$1FF6` finds its record and field 5 supplies the actual terrain. `$0F77` writes the new terrain into that same field. An unoccupied site is updated at `$0F33–$0F48`.
- `$09C5–$09EF` restores the **latest** field 5 when the unit leaves. `$0352` holds the unit glyph. `$09F2` saves the new destination terrain, and `$13FD` also uses field 5 when a unit dies.

In VICE, opening gate 0 beneath an Adler changed field 5 from `$6F` to `$71`. After the Adler flew west, `$5194` (zero-based `4,5`) held pavement and `$0352` held the Adler glyph `$76`. The gate change persisted.

## Combat damage

Only a **visible, closed, enabled western gate** can be destroyed. A Katapult, Lindwurm or Rammbock in range can do so. `$135E` decrements the site's flag from `$00` to `$FF`. The cell becomes pavement and the site remains disabled, including after a [save and load](save_format.md). An opened gate also looks like ordinary terrain, but its flag remains zero and it can be closed again. See [structure attacks](attack.md#structure-attacks) and the [gate listing](../disassembly/$0F06-$0FAB_torphase.asm).
