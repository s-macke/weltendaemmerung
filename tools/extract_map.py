#!/usr/bin/env python3
"""
Extract and render the game map from Weltendaemmerung C64 binary.

Decompresses the map from its RLE format and renders it using the game’s color indices.
"""

from pathlib import Path

try:
    from PIL import Image
except ImportError:
    print("Error: PIL/Pillow is required. Install with: pip install Pillow")
    exit(1)

if __package__:
    from . import extract_map_data as data
    from . import extract_tiles as graphics
else:
    import extract_map_data as data
    import extract_tiles as graphics

BINARY_PATH = data.BINARY_PATH
MAP_WIDTH, MAP_HEIGHT = data.MAP_WIDTH, data.MAP_HEIGHT
decompress_map = data.decompress_map

# Output paths
OUTPUT_DIR = Path(__file__).parent.parent / "assets"
MAP_OUTPUT = OUTPUT_DIR / "map.png"
MAP_WITH_UNITS_OUTPUT = OUTPUT_DIR / "map_with_units.png"

TILE_SIZE = graphics.TILE_WIDTH
C64_PALETTE = graphics.C64_PALETTE
BG_COLOR = graphics.BACKGROUND_COLOR


def get_tile_color(char_code: int) -> int:
    """Map a screen code to its color via the same $1C01 rules as individual tiles."""
    return graphics.get_tile_color(char_code - graphics.CHAR_CODE_BASE)


def load_tiles(binary_data: bytes) -> dict[int, bytes]:
    """Index the 38 custom glyphs by their screen codes."""
    return dict(enumerate(graphics.tile_bytes(binary_data), graphics.CHAR_CODE_BASE))


def parse_unit_placement(binary_data: bytes) -> dict:
    """Group the shared placement stream by unit type for rendering."""
    units = {i: [] for i in range(len(data.UNIT_INFO))}
    for unit in data.parse_unit_placement(binary_data):
        units[unit['type']].append((unit['x'], unit['y']))
    return units


def render_tile(img: Image.Image, tiles: dict, char_code: int, x: int, y: int):
    """Render a single tile at the given position with correct color."""
    tile = graphics.tile_to_image(
        tiles[char_code], C64_PALETTE[get_tile_color(char_code)], C64_PALETTE[BG_COLOR]
    )
    img.paste(tile, (x * TILE_SIZE, y * TILE_SIZE))


def main():
    print(f"Loading binary: {BINARY_PATH}")

    if not BINARY_PATH.exists():
        print(f"Error: Binary file not found at {BINARY_PATH}")
        return 1

    with open(BINARY_PATH, "rb") as f:
        binary_data = f.read()

    print(f"Binary size: {len(binary_data)} bytes")

    # Load tile graphics
    print("Loading tile graphics...")
    tiles = load_tiles(binary_data)
    print(f"Loaded {len(tiles)} tiles (char codes $5E-$83)")

    # Decompress map
    print("Decompressing map...")
    map_data = decompress_map(binary_data)
    print(f"Decompressed {len(map_data)} tiles (expected {MAP_WIDTH * MAP_HEIGHT})")

    # Analyze terrain distribution
    terrain_counts = {}
    for char_code in map_data:
        terrain_counts[char_code] = terrain_counts.get(char_code, 0) + 1

    terrain_names = {
        0x69: "Wiese (Meadow) var 1",
        0x6A: "Wiese (Meadow) var 2",
        0x6B: "Fluss (River)",
        0x6C: "Wald (Forest)",
        0x6D: "Ende (End phase)",
        0x6E: "Sumpf (Swamp)",
        0x6F: "Tor (Gate)",
        0x70: "Gebirge (Mountains)",
        0x71: "Pflaster (Pavement)",
        0x72: "Mauer (Wall)",
        0x73: "Mauer (Wall)",
    }

    print("\nTerrain distribution:")
    for code in sorted(terrain_counts.keys()):
        name = "Mauer (Fortress wall)" if code < 0x69 else terrain_names[code]
        print(f"  ${code:02X}: {terrain_counts[code]:4d} tiles - {name}")

    # Create output image
    img_width = MAP_WIDTH * TILE_SIZE
    img_height = MAP_HEIGHT * TILE_SIZE

    print(f"\nRendering {img_width}x{img_height} pixel map...")
    img = Image.new("RGB", (img_width, img_height), C64_PALETTE[BG_COLOR])

    # Render all tiles
    for y in range(MAP_HEIGHT):
        for x in range(MAP_WIDTH):
            idx = y * MAP_WIDTH + x
            if idx < len(map_data):
                char_code = map_data[idx]
                render_tile(img, tiles, char_code, x, y)

    # Save terrain-only map
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    graphics.save_png(img, MAP_OUTPUT)
    print(f"\nTerrain map saved to: {MAP_OUTPUT}")

    # Parse unit placement
    print("\nParsing unit placement data...")
    units = parse_unit_placement(binary_data)

    # Count and display unit distribution
    total_units = 0
    eldoin_count = 0
    dailor_count = 0

    print("\nUnit distribution:")
    for unit_type in range(16):
        if units[unit_type]:
            count = len(units[unit_type])
            total_units += count
            _, english, owner = data.UNIT_INFO[unit_type]
            # $12D4 checks the unit type. Five Eldoin units start east of X = 39.
            eldoin = count if owner == 0 else 0
            dailor = count if owner == 1 else 0
            eldoin_count += eldoin
            dailor_count += dailor

            print(f"  Type {unit_type:2d} ({english:15s}): {count:3d} units "
                  f"(Eldoin: {eldoin:3d}, Dailor: {dailor:3d})")

    print(f"\nTotal: {total_units} units (Eldoin: {eldoin_count}, Dailor: {dailor_count})")

    # Create map with units
    print("\nRendering map with units...")
    img_with_units = img.copy()

    # Render units on top of terrain
    for unit_type in range(16):
        char_code = 0x74 + unit_type  # Unit tiles are $74-$83
        for x, y in units[unit_type]:
            if 0 <= x < MAP_WIDTH and 0 <= y < MAP_HEIGHT:
                render_tile(img_with_units, tiles, char_code, x, y)

    # Save map with units
    graphics.save_png(img_with_units, MAP_WITH_UNITS_OUTPUT)
    print(f"Map with units saved to: {MAP_WITH_UNITS_OUTPUT}")

    return 0


if __name__ == "__main__":
    exit(main())
