# C64 save game format

The game saves between complete rounds. After Dailor's gate phase it restores movement and increments the completed-round counter. Rounds 1–14 offer `WEITER` or `SAVE GAME`. At 15 the game ends. F1 on the title screen loads a save and resumes with Eldoin's movement phase. The [browser port](../PORTING.md) omits disk I/O.

## Save file structure

`$2307` calls KERNAL `SAVE` (`$FFD8`) with `A=$F7` pointing at the start word `$4FF0` and `X=$79`, `Y=$66` specifying the **exclusive** end `$6679`. The resulting PRG is **5,771 bytes**, including its two-byte load address. File offsets are decimal and start at zero.

| File offset | Memory range, inclusive | Bytes | Contents |
|------------:|-------------------------|------:|----------|
| 0 | — | 2 | Load address `F0 4F` |
| 2 | `$4FF0–$4FFF` | 16 | Counters and gate flags |
| 18 | `$5000–$5C7F` | 3,200 | Visible map codes |
| 3,218 | `$5C80–$5F9F` | 800 | Gap, saved verbatim |
| 4,018 | `$5FA0–$6677` | 1,752 | 292 unit records |
| 5,770 | `$6678` | 1 | Extra byte with no defined meaning |

The payload alone is `$6679 - $4FF0 = $1689` (5,769 bytes). VICE produced a file with this header and a payload matching the memory dump byte for byte. Preserve the gap and trailing byte when round-tripping an existing save. Their values need not be zero.

The first 80 bytes of the gap (`$5C80–$5CCF`) can affect play. The [southern boundary bug](original_bugs.md#losing-movement-points-at-the-top-or-bottom-edge) reads them as terrain when a unit tries to step below row 39. The map still contains exactly 40 rows.

### Game state variables

| Address | Meaning |
|---------|---------|
| `$4FF0` | Surviving Dailor units, **binary** `$9F` (159) initially |
| `$4FF1` | Unused by the game logic |
| `$4FF2–$4FFE` | One [gate flag](torphase.md) per site. `$00` permits toggling, `$FF` disables the destroyed gate |
| `$4FFF` | Completed rounds in packed BCD, initially `$00` |

The player, phase, cursor, scroll position and self-modified combat bonus index are outside this range. A disk save captures a round boundary. It cannot restore an arbitrary mid-action machine state.

### Map data and unit records

For zero-based coordinates, the visible byte is at `$5000 + 80*y + x`. A living unit covers its terrain with a glyph `$74–$83`. Subtract `$74` to recover the type. The underlying terrain is field 5 in the [unit record](units.md#unit-data-structure), which can change during the gate phase.

Read exactly **292** records starting at file offset 4,018. Record `i` is at `4018 + 6*i`. The initial split is 133 Eldoin and 159 Dailor. Destroyed units retain their slots with `Y=$FF`. If a reader needs the type of a destroyed unit, use its slot in the original [placement stream](units.md#initial-unit-placement). A record number is distinct from a type number.

### Why there is no reliable terminator

The placement stream ends with `$FF`. At `$1003`, `CMP #$FF` leaves A unchanged. The branch to `$1012` sets Y to 4 and stores **`$FF` at `$667C`**, four bytes past the first unused record address `$6678`. This write lies outside the file.

The loops at `$20C0` and `$20D3` instead stop at a **zero** in field 4. On a fresh game they continue past the records. In VICE, resetting attacks wrote `$01` to `$667B` and restoring movement wrote `$FF` there. Loading the file leaves `$667C` untouched. A reader should use the fixed record count. See the [reset trace](original_bugs.md#writes-past-the-last-unit-record).

## Filename and I/O

`$2347` accepts a single uppercase letter A–Z via `GETIN` and stores it in `$035C`. `SETNAM` receives length 1 and that address. The drive is device 8. The file is a PRG named, for example, `A`. `$2364` uses `LOAD` (`$FFD5`) with secondary address 1 so the header determines the load address. Both routines retry after a disk error. See the [file I/O listing](../disassembly/$2307-$23D7_file_io.asm).
