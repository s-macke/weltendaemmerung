#!/usr/bin/env python3
"""Verify the C64 transcription, documented tables and browser assets against the archived PRG."""

import argparse
import math
import re
from collections import Counter
from hashlib import sha256
from pathlib import Path

import annotate_variables
import c64_disasm as dis
import extract_map
import extract_map_data
import extract_tiles
from PIL import Image
from py65.assembler import Assembler
from py65.devices.mpu6502 import MPU
from py65.utils.addressing import AddressParser

if not __debug__:
    raise SystemExit("Verification needs assertions enabled. Start Python without -O.")

ROOT = Path(__file__).resolve().parents[1]
LISTINGS = ROOT / "disassembly"
WEB_DATA = ROOT / "web/src/data"
DOCS = ROOT / "docs"

prg = extract_map_data.BINARY_PATH.read_bytes()
base = int.from_bytes(prg[:2], "little")
assert (base, len(prg)) == (0x0801, 7129)
assert (
    sha256(prg).hexdigest()
    == "e6c33c3c727a14303a83f39d304abcf67170fe4750695c5ab1428cf0ca03f62b"
)
image = bytes(base) + prg[2:]


def assemble(paths):
    """Supply peripheral symbols from the repo. Resolve local labels in two passes."""
    symbols = {v: k for k, v in dis.C64_SYMBOLS.items()}
    for path in paths:
        for name in re.findall(r"^([a-zA-Z0-9_]+):", path.read_text(), re.MULTILINE):
            assert name not in symbols, name
            symbols[name] = 0xFFFF
    for resolve in (True, False):
        out = bytearray()
        instructions = set()
        assembler = Assembler(MPU(), AddressParser(labels=symbols))
        for path in paths:
            start = base + len(out)
            for i, line in enumerate(path.read_text().splitlines(), 1):
                line = line.partition(";")[0].strip()
                address = base + len(out)
                if line.startswith("*"):
                    assert int(line.split("$")[1], 16) == address
                    continue
                if ":" in line:
                    name, line = (s.strip() for s in line.split(":", 1))
                    if resolve:
                        symbols[name] = address
                    else:
                        assert symbols[name] == address
                if not line:
                    continue
                if line.startswith(".byte"):
                    encoded = bytes(int(v.strip()[1:], 16) for v in line[5:].split(","))
                else:
                    encoded = bytes(assembler.assemble(line, address))
                    instructions.add(address)
                if not resolve:
                    assert image[address : address + len(encoded)] == encoded, (
                        path,
                        i,
                        hex(address),
                    )
                out.extend(encoded)
            if path.name.startswith("$"):
                bounds = [int(x, 16) for x in re.findall(r"\$([0-9A-F]{4})", path.name)]
                assert bounds == [start, base + len(out) - 1], path
    assert prg[2:] == out
    assert len(instructions) == 2087
    for address, name in dis.WELT_LABELS.items():
        assert symbols.get(name) == address, name
    print(
        f"Reassembly of {len(paths)} file(s), {len(instructions):,} instructions, matches all {len(out):,} payload bytes."
    )
    return instructions


def table_rows(document, columns):
    """Read relevant Markdown tables, allowing code spans for hexadecimal values."""
    for line in (DOCS / document).read_text().splitlines():
        if line.startswith("|") and line.count("|") == columns + 1:
            yield [s.strip().replace("`", "") for s in line.split("|")[1:-1]]


def check_variables(instructions):
    # Direct writes to the program modify instruction operands. Compare
    # their addresses and initial values with the self-modifying code table.
    writes = set()
    for pc in instructions:
        op = dis.OPCODES[image[pc]]
        if op.addressing_mode != "abs" or op.mnemonic not in {
            "STA",
            "STX",
            "STY",
            "INC",
            "DEC",
            "ASL",
            "LSR",
            "ROL",
            "ROR",
        }:
            continue
        target = int.from_bytes(image[pc + 1 : pc + 3], "little")
        if base <= target < len(image):
            writes.add(target)

    patches = {}
    names = {}
    for location, value, _ in table_rows("variables.md", 3):
        if not location.startswith("$"):
            continue
        bounds = [int(x, 16) for x in re.findall(r"\$([A-F0-9]+)", location)]
        addresses = range(bounds[0], bounds[-1] + 1)
        if value.startswith("$"):
            values = [int(byte[1:], 16) for byte in value.split()]
            assert len(values) == len(addresses)
            patches.update(zip(addresses, values))
        else:
            for address in addresses:
                names[address] = value
    assert patches == {address: image[address] for address in writes}
    for address, (name, _) in annotate_variables.VARIABLES.items():
        assert names[int(address, 16)] == name, (address, name)
    print(
        f"Variable names and {len(writes)} operand bytes written by the program match the documentation."
    )


def check_code():
    modes = {
        "imp": "impl",
        "zpx": "zpg_x",
        "zpy": "zpg_y",
        "abx": "abs_x",
        "aby": "abs_y",
        "inx": "x_ind",
        "iny": "ind_y",
    }
    for number, (mnemonic, mode) in enumerate(MPU.disassemble):
        if mnemonic == "???":
            assert number not in dis.OPCODES
        else:
            op = dis.OPCODES[number]
            assert (op.mnemonic, op.addressing_mode) == (
                mnemonic,
                modes.get(mode, mode),
            ), hex(number)
    print(
        f"Opcode names and modes agree with py65 for all {len(dis.OPCODES)} documented opcodes."
    )
    archive = LISTINGS / "archive/weltendaemmerung.asm"
    modules = sorted(LISTINGS.glob("*.asm"))
    assert len(modules) == 17
    starts = assemble([archive])
    assert assemble(modules) == starts

    # Find indirect entries from the normal SYS traversal alone.
    memory = dis.Memory(prg[2:], base)
    assert memory.is_welt and dis.find_basic_sys_entry(memory) == 0x080D
    flow = dis.FlowAnalyzer(memory, [0x080D])
    flow.analyze()
    for handler, install in ((0x0DC2, 0x0DB3), (0x0E7A, 0x0E5E)):
        assert install in memory.bytes[handler].references_from
        assert memory.bytes[handler].instruction_start
    for address in range(0x158A, 0x15AA, 2):
        target = int.from_bytes(image[address : address + 2], "little")
        assert 0x15BA in memory.bytes[target].references_from
        assert target in flow.subroutines and memory.bytes[target].instruction_start
    assert 0x0457 not in flow.subroutines
    assert flow.visited == starts
    check_variables(starts)
    assert (
        sum(
            b.byte_type in (dis.ByteType.CODE, dis.ByteType.CODE_OPERAND)
            for b in memory.bytes.values()
        )
        == 4648
    )
    generated = dis.OutputFormatter(memory, flow).generate_output()
    assert generated == archive.read_text(), "Regenerate the archive listing"
    assert not dis.Memory(prg[2:-1], base).is_welt
    print(
        "Both IRQ handlers and all 16 sound table entries are followed from SYS 2061."
    )

    for path in modules:
        lines = path.read_text().splitlines(keepends=True)
        for i, line in enumerate(lines, 1):
            assert annotate_variables.annotate_line(line) == line, (path, i)
    for line in (".byte $61, $65", "LDA #$61", "STA $034B ; hand-written note"):
        assert annotate_variables.annotate_line(line) == line
    for address, key in (
        ("034B", "CURSOR_MAP_X"),
        ("034C", "CURSOR_MAP_Y"),
        ("0352", "MOVING_GLYPH"),
        ("0355", "ATTACK_SRC_X"),
        ("0356", "ATTACK_SRC_Y"),
    ):
        assert key in annotate_variables.annotate_line(f"LDA ${address}\n")


def call(cpu, start, stop=0x0400, budget=1_000_000):
    """Run an original subroutine with a synthetic return address of $0400."""
    cpu.pc, cpu.sp, cpu.p = start, 0xFD, 0x20
    cpu.memory[0x01FE:0x0200] = [0xFF, 3]
    for _ in range(budget):
        if cpu.pc == stop:
            return
        cpu.step()
    raise ValueError(f"No return from ${start:04X}, PC ${cpu.pc:04X}")


def action_name(index):
    """Decode a $1E9A label, including the two PETSCII bytes for custom umlauts."""
    start = 0x1DBE + image[0x1D39 + index]
    label = image[start : image.index(b"\\", start)]
    return label.replace(b"\xdf", "Ä".encode()).replace(b"\xff", "Ü".encode()).decode()


def check_map_tables(terrain):
    gates = [(image[a] - 1, image[a + 13] - 1) for a in range(0x0F5D, 0x0F6A)]
    assert set(gates) == {(i % 80, i // 80) for i, v in enumerate(terrain) if v == 0x6F}
    assert [i for i, v in enumerate(terrain) if v == 0x6D] == [0, 79, 3120, 3199]
    rows = [r for r in table_rows("torphase.md", 6) if r[0].isdigit()]
    assert len(rows) == len(gates)
    for i, (x, y) in enumerate(gates):
        owner = "Eldoin" if x < 59 else "Dailor"
        assert rows[i] == [
            str(i),
            f"${x + 1:02X}",
            f"${y + 1:02X}",
            str(x + 1),
            str(y + 1),
            owner,
        ], i
    print(
        f"Gate positions in docs, decompressed terrain and tables agree for all {len(gates)} gates."
    )
    rows = [r for r in table_rows("map.md", 6) if r[1].isdigit()]
    assert len(rows) == 11
    for i, row in enumerate(rows):
        assert row[:4] == [
            f"${0x69 + i:02X}",
            str(11 + i),
            str(i),
            action_name(i).title(),
        ]
        assert row[5] == f"tile_{11 + i}.png"


def check_unit_tables():
    rows = [r for r in table_rows("units.md", 9) if r[0].isdigit()]
    assert len(rows) == 16
    for i, row in enumerate(rows):
        name = action_name(i + 11)
        assert int(row[0]) == i and row[1].upper() == name
        german, _, owner = extract_map_data.UNIT_INFO[i]
        assert german.upper() == name and owner == int(i >= 7)
        assert list(map(int, row[3:7])) == [
            int(f"{image[a + i]:02X}") for a in (0x1027, 0x1037, 0x1047, 0x1017)
        ]
        assert int(row[7][1:], 16) == 0x74 + i and int(row[8][1:], 16) == 11 + i
    md = (DOCS / "movement.md").read_text()
    costs = [
        list(map(int, row.split()))
        for row in re.findall(r"^Cost: +([0-9 ]+)$", md, re.MULTILINE)
    ]
    assert costs == [list(image[a : a + 16]) for a in (0x0BC3, 0x0BD3, 0x0BE3)]
    summary = [r for r in table_rows("movement.md", 5) if r[1].isdigit()]
    assert len(summary) == 16
    for i, row in enumerate(summary):
        assert int(row[1]) == i
        assert row[2:] == [str(table[i]) if table[i] else "N/A" for table in costs]
    print(
        "All 16 unit names, 64 stat values, tile/action codes and 48 movement table values match."
    )
    return costs


def stats_and_placement():
    cpu = MPU()
    m = cpu.memory
    m[: len(image)] = image
    call(cpu, 0x1721)
    assert m[0xF9:0xFB] == [0x80, 0x5C]
    terrain = bytes(m[0x5000:0x5C80])
    print(
        f"Map ends at $5C7F. Meadow counts {terrain.count(0x69)} / {terrain.count(0x6A)}."
    )
    assert terrain.count(0x69) == 781 and terrain.count(0x6A) == 638
    raw = extract_map_data.decompress_map(prg)
    assert bytes(raw) == terrain
    assert extract_map_data.generate_map_ts(raw) == (WEB_DATA / "map.ts").read_text()
    units = extract_map_data.parse_unit_placement(prg)
    assert (
        extract_map_data.generate_initial_units_ts(units)
        == (WEB_DATA / "initialUnits.ts").read_text()
    )
    assert len(units) == 292
    check_map_tables(terrain)
    costs = check_unit_tables()

    call(cpu, 0x0FAC)
    assert m[0xF9:0xFB] == [0x78, 0x66]
    counts = Counter()
    east = []
    seen = set()
    for a in range(0x5FA0, 0x6678, 6):
        x, y, v, b, max_b, under = m[a : a + 6]
        assert (x, y) not in seen
        seen.add((x, y))
        i = 80 * y + x
        t = m[0x5000 + i] - 0x74
        assert 0 <= t < 16 and x < 80 and y < 40
        assert units[(a - 0x5FA0) // 6] == {
            "type": t,
            "x": x,
            "y": y,
            "owner": int(t >= 7),
        }
        assert [v, b, max_b, under] == [
            image[0x1017 + t],
            image[0x1037 + t],
            image[0x1037 + t],
            terrain[i],
        ]
        m[0x34F] = t + 11
        for player in (0, 1):
            m[0x347] = player
            call(cpu, 0x12D4)
            assert bool(cpu.p & cpu.CARRY) == (player == int(t >= 7))
        counts[int(t >= 7)] += 1
        if t < 7 and x >= 40:
            east.append((x, y))
    print(f"{len(seen)} distinct placements. Eldoin {counts[0]}, Dailor {counts[1]}.")
    assert len(east) == 5
    verify_assets(terrain, m[0x5000:0x5C80])
    assert counts == {0: 133, 1: 159} and image[0x80E] == counts[1]
    assert m[0x667C] == 0xFF
    m[0x667B] = 0x5A
    call(cpu, 0x20D3)
    assert m[0x667B] == 1
    call(cpu, 0x20C0)
    assert m[0x667B] == 0xFF
    print(
        "Value written at $667C is $FF. Attack/reset loops wrote $01, then $FF, to $667B."
    )
    check_movement(cpu, costs)


def check_movement(cpu, costs):
    """Exercise terrain permissions and the cost deduction routine directly."""
    m = cpu.memory
    m[0xB4:0xB6] = [0, 0x50]
    for t in range(16):
        m[0x34F] = t + 11
        for dest in range(0x61, 0x84):
            m[0x5000], cpu.y = dest, 0
            call(cpu, 0x0B10)
            allowed = (
                dest < 0x74
                if t in (2, 9)
                else dest == 0x6B
                if t == 4
                else dest in (0x69, 0x6A, 0x6B, 0x6C, 0x6D, 0x6E, 0x71)
            )
            assert bool(cpu.p & cpu.CARRY) == (not allowed), (t, dest)
        for src, cost in [
            (0x69, 1),
            (0x6B, costs[0][t]),
            (0x6C, costs[1][t]),
            (0x6E, costs[2][t]),
        ]:
            for points in (1, 5, 10, 15):
                m[0xF9:0xFB] = [0xA0, 0x5F]
                m[0x5FA5] = src
                cpu.a = int(str(points), 16)
                call(cpu, 0x0B82)
                assert cpu.a == int(str(max(0, points - cost)), 16)
    print(
        "560 destination checks and 256 cost deductions matched, including underflow clamping."
    )


def verify_assets(terrain, placed):
    """Compare rendered pixels with the PRG glyphs, original colors and emulated maps."""
    cpu = MPU()
    cpu.memory[: len(image)] = image
    call(cpu, 0x15CD)
    assert bytes(cpu.memory[0xE2F0:0xE420]) == image[0x15F0:0x1720]
    tiles = extract_tiles.extract_tiles(extract_map_data.BINARY_PATH)
    assert len(tiles) == 38 and b"".join(tiles) == image[0x15F0:0x1720]
    glyphs = {}
    for i, bits in enumerate(tiles):
        code = i + 0x5E
        cpu.a = code
        call(cpu, 0x1C01)
        assert (
            cpu.a == extract_tiles.get_tile_color(i) == extract_map.get_tile_color(code)
        )
        palette = extract_tiles.C64_PALETTE
        tile = extract_tiles.tile_to_image(bits, palette[cpu.a], palette[5])
        glyphs[code] = tile
        for folder in ("assets/tiles", "web/public/tiles"):
            path = ROOT / folder / f"tile_{i:02}.png"
            with Image.open(path) as png:
                assert tile == png.convert("RGB"), path
    for name, map_codes in (("map", terrain), ("map_with_units", placed)):
        expected = Image.new("RGB", (640, 320))
        for i, code in enumerate(map_codes):
            expected.paste(glyphs[code], (8 * (i % 80), 8 * (i // 80)))
        with Image.open(ROOT / f"assets/{name}.png") as png:
            assert expected == png.convert("RGB"), name
    print("Checked 38 glyphs in both tile sets and all pixels of both map images.")


def rom_check(folder, full):
    cpu = MPU()
    m = cpu.memory
    m[: len(image)] = image
    for address, name in (
        (0xA000, "basic-901226-01.bin"),
        (0xE000, "kernal-901227-03.bin"),
    ):
        rom = (folder / name).read_bytes()
        assert len(rom) == 8192, f"Expected an 8 KiB ROM for {name}"
        m[address : address + 8192] = rom
    modifiers = []
    for _ in range(256):
        cpu.a = 0
        call(cpu, 0x1567)
        modifiers.append(cpu.a)
    assert m[0x1569] == 0
    assert [modifiers.count(i) for i in range(5)] == [81, 68, 44, 47, 16]
    table = (WEB_DATA / "damage.ts").read_text().split("= [", 1)[1].split("]", 1)[0]
    assert list(map(int, re.findall(r"\d+", table))) == modifiers, (
        "Browser bonuses differ from KERNAL"
    )
    print("First five bonuses", modifiers[:5])
    print(
        "Bonus counts 0–4",
        [modifiers.count(i) for i in range(5)],
        "mean",
        sum(modifiers) / 256,
    )
    pairs = (
        ((dx, dy) for dx in range(80) for dy in range(40))
        if full
        else [
            (1, 0),
            (1, 1),
            (2, 0),
            (2, 1),
            (2, 2),
            (3, 0),
            (4, 3),
            (8, 4),
            (12, 4),
            (13, 0),
            (-1, -1),
        ]
    )
    n = 0
    for dx, dy in pairs:
        m[0x34B:0x34D] = [1 - min(dx, 0), 1 - min(dy, 0)]
        m[0x355:0x358] = [1 + max(dx, 0), 1 + max(dy, 0), 8]
        call(cpu, 0x13AE, 0x13F3, 120_000)
        assert cpu.a == 12 and m[0x65] == math.isqrt(dx * dx + dy * dy), (
            dx,
            dy,
            m[0x65],
        )
        n += 1
    print(f"All {n:,} distance checks matched floor(sqrt(dx² + dy²)).")


if __name__ == "__main__":
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument(
        "--rom-dir", type=Path, help="directory with C64 BASIC and KERNAL ROMs"
    )
    ap.add_argument(
        "--full-range", action="store_true", help="exercise all absolute displacements"
    )
    args = ap.parse_args()
    if args.full_range and not args.rom_dir:
        ap.error("--full-range requires --rom-dir")
    check_code()
    stats_and_placement()
    if args.rom_dir:
        rom_check(args.rom_dir, args.full_range)
