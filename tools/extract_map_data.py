#!/usr/bin/env python3
"""
Extract map and unit placement data from Weltendaemmerung C64 binary
and output TypeScript data files for the web port.
"""

from pathlib import Path

# Binary file location
BINARY_PATH = Path(__file__).parent.parent / "disassembly" / "archive" / "weltendaemmerung.bin"

# Output directory for TypeScript files
OUTPUT_DIR = Path(__file__).parent.parent / "web" / "src" / "data"

# Map dimensions
MAP_WIDTH = 80
MAP_HEIGHT = 40

# File offsets (accounting for 2-byte PRG load address header)
# Binary starts at $0801, so offset = address - $0801 + 2
MAP_DATA_OFFSET = 0x0F89    # $1788 - $0801 + 2
UNIT_DATA_OFFSET = 0x0858   # $1057 - $0801 + 2

# Compact string representation mapping
# Char code -> single character for compact map strings
CODE_TO_CHAR = {
    # UI Frame elements (fortress walls)
    0x61: '1', 0x62: '2', 0x63: '3', 0x64: '4',
    0x65: '5', 0x66: '6', 0x67: '7', 0x68: '8',
    # Terrain
    0x69: 'M',  # Meadow1
    0x6A: 'm',  # Meadow2
    0x6B: 'R',  # River
    0x6C: 'F',  # Forest
    0x6D: 'E',  # End
    0x6E: 'S',  # Swamp
    0x6F: 'G',  # Gate
    0x70: 'X',  # Mountains
    0x71: 'P',  # Pavement
    0x72: 'W',  # Wall1
    0x73: 'w',  # Wall2
}

# Reverse mapping for TypeScript generation
CHAR_TO_CODE = {v: k for k, v in CODE_TO_CHAR.items()}

# Unit type info: (German name, English name, owner: 0=Eldoin, 1=Dailor)
UNIT_INFO = [
    ('Schwertträger', 'Sword Bearers', 0),      # 0
    ('Bogenschützen', 'Archers', 0),            # 1
    ('Adler', 'Eagle', 0),                      # 2
    ('Lanzenträger', 'Spear Bearers', 0),       # 3
    ('Kriegsschiff', 'Warship', 0),             # 4
    ('Reiterei', 'Cavalry', 0),                 # 5
    ('Feldherr', 'Commander', 0),               # 6 - ELDOIN'S COMMANDER (victory condition)
    ('Bogenschützen', 'Archers', 1),            # 7
    ('Katapult', 'Catapult', 1),                # 8
    ('Blutsauger', 'Bloodsucker', 1),           # 9
    ('Axtmänner', 'Axe Men', 1),                # 10
    ('Feldherr', 'Commander', 1),               # 11
    ('Lindwurm', 'Dragon', 1),                  # 12
    ('Rammbock', 'Battering Ram', 1),           # 13
    ('Wagenfahrer', 'Wagon Drivers', 1),        # 14
    ('Wolfsreiter', 'Wolf Riders', 1),          # 15
]


def decompress_map(binary_data: bytes) -> list[int]:
    """Run the $1721 decoder, including the $1766 meadow variation on fresh boot."""
    # Only the low operand byte changes. After $08FF it reads $0800 (zero
    # before the BASIC program), then $0801 again.
    page = bytes([0]) + binary_data[2:257]
    meadow = 1
    cells = []
    for byte in binary_data[MAP_DATA_OFFSET:]:
        if byte == 0xFF:
            if len(cells) != MAP_WIDTH * MAP_HEIGHT:
                raise ValueError(f"Unexpected map size: {len(cells)}")
            return cells
        if byte < 4:
            cells.append(0x72 + byte)
            continue
        count, nibble = divmod(byte, 16)
        terrain = 0x6A + nibble - (0x11 if nibble >= 8 else 0)
        # X counts down after the first write. An initial zero wraps.
        for _ in range(count or 256):
            if terrain in (0x69, 0x6A):
                cells.append(0x69 + (page[meadow] & 1))
                meadow = (meadow + 1) & 0xFF
            else:
                cells.append(terrain)
    raise ValueError("Missing map terminator")


def parse_unit_placement(binary_data: bytes) -> list[dict]:
    """
    Parse the unit placement data from the binary.

    Format:
    - $8X: Unit type marker (X = 0-15)
    - X, Y pairs: Coordinates for each unit
    - $FF: End of data

    Returns list of unit dictionaries with x, y, type, owner
    """
    units = []
    offset = UNIT_DATA_OFFSET
    current_type = None

    while offset < len(binary_data):
        byte = binary_data[offset]

        if byte == 0xFF:
            break
        elif byte >= 0x80:
            current_type = byte - 0x80
            offset += 1
        else:
            if current_type is not None and offset + 1 < len(binary_data):
                x = binary_data[offset]
                y = binary_data[offset + 1]

                if current_type < len(UNIT_INFO):
                    _, _, owner = UNIT_INFO[current_type]
                    units.append({
                        'x': x,
                        'y': y,
                        'type': current_type,
                        'owner': owner,
                    })
                offset += 2
            else:
                offset += 1

    return units


def generate_map_ts(map_data: list[int]) -> str:
    """Generate TypeScript file with compact string-based map data."""
    lines = [
        "// Auto-generated map data from Weltendaemmerung C64 binary",
        "// DO NOT EDIT - regenerate with tools/extract_map_data.py",
        "",
        "import { TerrainType } from '../types';",
        "",
        "export const MAP_WIDTH = 80;",
        "export const MAP_HEIGHT = 40;",
        "",
        "// Compact map representation - each character represents one tile",
        "// Terrain: M/m=Meadow, R=River, F=Forest, E=End phase, S=Swamp, G=Gate, X=Mountains, P=Pavement, W/w=Wall",
        "// Frame elements: 1-8 (fortress walls, map to Wall for game logic)",
        "const MAP_STRINGS: string[] = [",
    ]

    # Output map data as compact strings
    for y in range(MAP_HEIGHT):
        row_start = y * MAP_WIDTH
        row_end = row_start + MAP_WIDTH
        row_data = map_data[row_start:row_end]
        row_str = ''.join(CODE_TO_CHAR[v] for v in row_data)
        lines.append(f'  "{row_str}",')

    lines.append("];")
    lines.append("")

    # Character to char code mapping
    lines.append("// Character to C64 char code mapping")
    lines.append("const CHAR_TO_CODE: Record<string, number> = {")
    char_mappings = ', '.join(f"'{c}': 0x{code:02X}" for c, code in sorted(CHAR_TO_CODE.items()))
    lines.append(f"  {char_mappings}")
    lines.append("};")
    lines.append("")

    # Logic and rendering use the same raw codes, even after siege or gate actions.
    terrain_types = ['Meadow', 'Meadow', 'River', 'Forest', 'End', 'Swamp',
                     'Gate', 'Mountains', 'Pavement', 'Wall', 'Wall']
    lines.append("// The fortress glyphs below $69 also display as walls.")
    lines.append("const TERRAIN_TYPES = [")
    for code, name in enumerate(terrain_types, 0x69):
        lines.append(f"  TerrainType.{name}, // ${code:02X}")
    lines.append("];")
    lines.append("")
    lines.append("export function terrainForCode(code: number): TerrainType {")
    lines.append("  return TERRAIN_TYPES[code - 0x69] ?? TerrainType.Wall;")
    lines.append("}")
    lines.append("")

    lines.append("export function isOnMap(x: number, y: number): boolean {")
    lines.append("  return Number.isInteger(x) && Number.isInteger(y) &&")
    lines.append("    x >= 0 && x < MAP_WIDTH && y >= 0 && y < MAP_HEIGHT;")
    lines.append("}")
    lines.append("")

    # Helper functions
    lines.append("// Get terrain at map coordinates")
    lines.append("export function getTerrainAt(x: number, y: number): TerrainType {")
    lines.append("  return terrainForCode(getCharCodeAt(x, y));")
    lines.append("}")
    lines.append("")

    lines.append("// Get raw char code at map coordinates (for rendering)")
    lines.append("export function getCharCodeAt(x: number, y: number): number {")
    lines.append("  if (!isOnMap(x, y)) {")
    lines.append("    return 0x6D; // End marker")
    lines.append("  }")
    lines.append("  const char = MAP_STRINGS[y]![x]!;")
    lines.append("  return CHAR_TO_CODE[char] ?? 0x6D;")
    lines.append("}")
    lines.append("")

    return '\n'.join(lines)


def generate_initial_units_ts(units: list[dict]) -> str:
    """Generate TypeScript file with initial unit placement."""
    lines = [
        "// Auto-generated unit placement data from Weltendaemmerung C64 binary",
        "// DO NOT EDIT - regenerate with tools/extract_map_data.py",
        "",
        "import { Player } from '../types';",
        "",
        "export interface InitialUnitData {",
        "  x: number;",
        "  y: number;",
        "  type: number;",
        "  owner: Player;",
        "}",
        "",
        f"// Total units: {len(units)}",
    ]

    # Count by owner
    eldoin_count = sum(1 for u in units if u['owner'] == 0)
    dailor_count = sum(1 for u in units if u['owner'] == 1)
    lines.append(f"// Eldoin: {eldoin_count} units, Dailor: {dailor_count} units")
    lines.append("")

    lines.append("export const INITIAL_UNITS: InitialUnitData[] = [")

    for unit in units:
        owner_str = "Player.Eldoin" if unit['owner'] == 0 else "Player.Dailor"
        lines.append(f"  {{ x: {unit['x']}, y: {unit['y']}, type: {unit['type']}, owner: {owner_str} }},")

    lines.append("];")
    lines.append("")

    return '\n'.join(lines)


def main():
    print(f"Loading binary: {BINARY_PATH}")

    if not BINARY_PATH.exists():
        print(f"Error: Binary file not found at {BINARY_PATH}")
        return 1

    with open(BINARY_PATH, "rb") as f:
        binary_data = f.read()

    print(f"Binary size: {len(binary_data)} bytes")

    # Decompress map
    print("Decompressing map...")
    map_data = decompress_map(binary_data)
    print(f"Decompressed {len(map_data)} tiles (expected {MAP_WIDTH * MAP_HEIGHT})")

    # Parse unit placement
    print("Parsing unit placement...")
    units = parse_unit_placement(binary_data)
    print(f"Found {len(units)} units")

    # Count by type and owner
    eldoin_count = sum(1 for u in units if u['owner'] == 0)
    dailor_count = sum(1 for u in units if u['owner'] == 1)
    print(f"  Eldoin: {eldoin_count} units")
    print(f"  Dailor: {dailor_count} units")

    # Create output directory
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)

    # Generate and write map.ts
    print(f"\nGenerating {OUTPUT_DIR / 'map.ts'}...")
    map_ts = generate_map_ts(map_data)
    with open(OUTPUT_DIR / "map.ts", "w") as f:
        f.write(map_ts)

    # Generate and write initialUnits.ts
    print(f"Generating {OUTPUT_DIR / 'initialUnits.ts'}...")
    units_ts = generate_initial_units_ts(units)
    with open(OUTPUT_DIR / "initialUnits.ts", "w") as f:
        f.write(units_ts)

    print("\nDone! TypeScript data files generated.")
    return 0


if __name__ == "__main__":
    exit(main())
