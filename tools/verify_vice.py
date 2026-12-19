#!/usr/bin/env python3
"""Run the C64 monitor scenarios in a fresh directory, or inspect a past run."""

import argparse
import shutil
import subprocess
import tempfile
from pathlib import Path

from extract_map_data import BINARY_PATH, decompress_map, parse_unit_placement
from vice_scenarios import scenarios

if not __debug__:
    raise SystemExit("Verification needs assertions enabled. Start Python without -O.")


def run(directory):
    for name in ("x64sc", "c1541"):
        if not shutil.which(name):
            raise SystemExit(f"Install VICE with {name} on PATH")
    shutil.copyfile(BINARY_PATH, directory / "game.bin")
    subprocess.run(["c1541", "-format", "save,02", "d64", "v2.d64"], cwd=directory, check=True)
    for name, script in scenarios().items():
        monitor = directory / (name + ".mon")
        monitor.write_text(script)
        print("Running", name, flush=True)
        command = [
            "x64sc",
            "-console",
            "-warp",
            "-sounddev",
            "dummy",
            "-initbreak",
            "ready",
            "-moncommands",
            str(monitor),
            "-monlog",
            "-monlogname",
            str(directory / (name + ".log")),
        ]
        with (directory / (name + ".out")).open("wb") as stream:
            subprocess.run(
                command,
                cwd=directory,
                check=True,
                timeout=110,
                stdout=stream,
                stderr=subprocess.STDOUT,
            )
    subprocess.run(
        ["c1541", "v2.d64", "-list", "-read", "a", "game-save.prg"], cwd=directory, check=True
    )


def check(directory):
    def read(name):
        return (directory / name).read_bytes()

    def rows(name, address, length):
        result = []
        prefix = f">C:{address:04x} ".lower()
        for line in read(name + ".log").decode("latin1").split("\n"):
            if line.lower().startswith(prefix):
                result.append(bytes.fromhex(" ".join(line[8:].split()[:length])))
        assert result, (name, prefix)
        return result

    def col(name, address, offset=0):
        return [r[offset] for r in rows(name, address, offset + 1)]

    def text_at(data, row, col, text):
        # Uppercase PETSCII letters use screen codes 1–26.
        pos = 40 * row + col
        assert data[pos : pos + len(text)] == bytes(ord(c) & 63 for c in text), (row, col, text)

    prg = BINARY_PATH.read_bytes()
    assert read("game.bin") == prg, "Test run refers to another PRG"
    assert rows("bootstrap", 0xF7, 4)[:2] == [
        bytes.fromhex(x) for x in ("3f 1a 80 5c", "b0 12 78 66")
    ]
    terrain = read("map.bin")[:3200]
    assert [terrain.count(i) for i in (0x69, 0x6A, 0x6D, 0x6F)] == [781, 638, 4, 13]
    assert terrain == bytes(decompress_map(prg))
    units = read("units.bin")
    assert units[0] == 159 and units[15] == 0 and units[0x667C - 0x4FF0] == 0xFF
    assert units[2:15] == bytes(13)
    for i, unit in enumerate(parse_unit_placement(prg)):
        x, y = unit["x"], unit["y"]
        address = 0x5FA0 - 0x4FF0 + 6 * i
        assert units[address : address + 2] == bytes([x, y])
        assert units[address + 5] == terrain[y * 80 + x]
        assert units[16 + y * 80 + x] == 0x74 + unit["type"]
    chars = read("charset.bin")
    assert len(chars) == 8192
    assert chars[:0x2F0] == chars[0x1000:0x12F0] and chars[0x420:0x1000] == chars[0x1420:]
    screen = read("screen.bin")
    for row in range(19):
        # One-cell frame, with terrain/units visible in columns 1–38.
        offset = 40 * (row + 1) + 1
        start = 16 + row * 80
        assert screen[offset : offset + 38] == units[start : start + 38]
    text_at(screen, 22, 10, "ELDOIN BEWEGUNGSPHASE")
    text_at(screen, 23, 15, "FELDHERR")
    text_at(screen, 24, 10, "R=1 B=10 A=6 V=16")
    text_at(read("save_menu.bin"), 23, 16, "WEITER")
    text_at(read("save_menu.bin"), 24, 14, "SAVE GAME")
    print(
        "New game. Map and record write pointers, meadow variants, gates, corners and initial counters verified."
    )

    for name, screen, expected in (
        ("edge", "edge_win", "DAILOR"),
        ("commander", "win_commander", "DAILOR"),
        ("last", "win_last", "ELDOIN"),
        ("fifteen", "win_15", "ELDOIN"),
    ):
        data = read(screen + ".bin")
        assert len(data) == 1000
        text_at(data, 9, 16, "SIEG")
        text_at(data, 11, 3, "HERREN VON THAINFAL SIND NUN DIE")
        winner = "".join(chr(v + 64) for v in data[12 * 40 + 15 : 12 * 40 + 21])
        assert winner == expected, (name, winner)
        log = read(name + ".log")
        assert b".C:1456" in log and b".C:1504" in log
        print(f"Victory for {winner} in {name}.")
    assert col("edge", 0x6420)[-2:] == [1, 0]
    assert col("edge", 0x5280)[-1] == 0x7E and col("edge", 0x034F)[-1] == 0x11
    assert col("commander", 0x62B8, 1) == [0xFF]
    assert col("last", 0x6390, 1) == [0xFF] and col("last", 0x4FF0) == [0]
    assert col("fifteen", 0x4FFF) == [int(str(i // 6), 16) for i in range(91)]
    assert read("fifteen.log").count(b".C:22d8") == 14
    print("Round limit. 90 phase changes, 14 continue prompts, final BCD counter $15.")

    assert col("actions", 0x610E, 5) == [0x71, 0x71]
    assert col("actions", 0x5193, 1) == [0x76, 0x71, 0x6F, 0x71]
    assert col("actions", 0x0350, 2) == [0x76]
    assert col("actions", 0x5FA0, 3)[:4] == [9, 7, 6, 0]
    assert col("actions", 0x6420, 2) == [9]
    assert col("actions", 0x035C) == [7]
    assert col("actions", 0x1569) == [1]
    assert col("actions", 0xD027) == [0xFA, 0xF1, 0xF1]
    assert rows("actions", 0x0340, 2) == [bytes(2), bytes(2)]
    assert rows("actions", 0x0355, 5) == [bytes.fromhex("08 08 00 a0 5f")]
    assert col("range", 0x65) == [1, 2, 2, 2, 3, 4, 5, 8, 12, 13, 1]
    print("Actions. Occupied gate stayed open, ordinary toggles worked, movement 9/7/6/0.")
    print("Combat. Diagonal hit for 7 and all 11 distance samples verified.")

    slots = [(row[0], row[3]) for row in rows("phases", 0x0347, 4)]
    assert slots == [(1, 0), (0, 1), (1, 1), (0, 2), (1, 2), (1, 2), (0, 0)]
    assert col("phases", 0x6672, 9)[1:7] == [0x5A, 1, 1, 1, 1, 0xFF]
    assert col("phases", 0x5FA0, 3) == [5, 1, 1, 1, 1, 0x10]
    assert col("siege", 0x5194) == [0x73, 0x71, 0x71, 0x71, 0x71]
    assert col("siege", 0x6393) == [1, 0, 0, 0, 1]
    assert col("siege", 0x4FF2) == [0, 0, 0, 0xFF]
    assert col("siege", 0x5225) == [0x6F, 0x69, 0x6F]
    print("Attack allowance and overrun at $667B verified. Wall and gate scenarios verified.")

    file = read("game-save.prg")
    assert len(file) == 5771 and file[:2] == b"\xf0\x4f"
    payload = file[2:]
    assert payload == read("expected.bin") == read("from-drive.bin") == read("loaded.bin")
    assert payload[0x5C80 - 0x4FF0 : 0x5C82 - 0x4FF0] == b"\x45\x23"
    assert payload[-1] == 0x33
    assert col("only-load", 0x035C, 1) == [0x85, 0xC4]
    assert col("only-load", 0x6672, 10) == [0, 0]
    print("Drive 8. PRG load address $4FF0 and all 5,769 payload bytes match after a fresh load.")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    arg = parser.add_mutually_exclusive_group()
    arg.add_argument("--inspect", type=Path, help="read results from a previous run")
    arg.add_argument(
        "--output", type=Path, help="create this new directory and retain test results"
    )
    options = parser.parse_args()
    if options.inspect:
        check(options.inspect)
    elif options.output:
        options.output.mkdir(exist_ok=False)
        run(options.output.resolve())
        check(options.output)
    else:
        with tempfile.TemporaryDirectory(prefix="welt-audit-") as work:
            run(Path(work))
            check(Path(work))
