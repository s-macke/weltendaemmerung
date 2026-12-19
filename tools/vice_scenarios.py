"""VICE monitor scripts for the supplied C64 program.

Inputs enter at $08AA just after joystick polling. Set up a small board position
in RAM when necessary, then let the original game handle the action and redraw.
All monitor numbers are hex. Paths are relative to a private test directory.
"""

BOOT = 'load "game.bin" 0\nbank cpu\nbreak 0cbb\ng 080d'
NEW = BOOT + "\n> 0277 86\n> 00c6 01"  # F3 in the keyboard buffer
PLAY = NEW + "\nbreak 0885\nx"
GAME = PLAY + "\nbreak 1456\nbreak 1504"
DISK = 'attach "v2.d64" 8'


def cursor(x, y):
    """Place sprite 0 on a zero-based cell within the current viewport."""
    pixel_x = 0x1E + 8 * x
    return f"> d000 {pixel_x & 255:02x} {0x38 + 8 * y:02x}\n> d010 {pixel_x >> 8:02x}"


def joystick(bits=0x10):
    """New press, with fire as the default."""
    return f"> 0354 {bits:02x}\n> 034d 00\nr a={bits:02x}\ng 08aa"


def turn(player, phase):
    return f"> 0347 {player:02x}\n> 034a {phase:02x}\n> d027 01"


def fire(x, y):
    return cursor(x, y) + "\n" + joystick()


def commands(*parts):
    return "\n".join((*parts, "quit", ""))


def scenarios():
    """Return scripts in run order. The disk load must follow the save."""
    corner = fire(0, 0)
    # $22D8 waits for joystick input with WEITER already highlighted.
    # $22FF tests that selection and resumes play.
    round_steps = [corner + "\nm 0347 034a\nm 4fff 4fff"] * 6
    full_game = "\ng 22ff\nm 0347 034a\n".join(["\n".join(round_steps)] * 15)

    # Break just before CMP $65. Exercise integer and fractional distances,
    # including a negative difference and the packed BCD catapult range.
    samples = [
        (1, 1, 0),
        (2, 0, 0),
        (2, 1, 2),
        (2, 2, 2),
        (3, 0, 2),
        (3, 3, 15),
        (4, 3, 5),
        (8, 4, 1),
        (12, 4, 8),
        (13, 0, 8),
        (-1, -1, 0),
    ]
    ranges = [
        f"> 034b 14 14\n> 0355 {20 + dx:02x} {20 + dy:02x} {unit:02x}\n"
        "r sp=f3\ng 13ae\nm 0355 0357\nm 0065 0065"
        for dx, dy, unit in samples
    ]

    # Catapult at (3,5) attacks each of the two straight wall codes, one
    # fortress piece, then a closed western gate at (4,5).
    attacks = [
        f"> 6393 01\n> 5194 {code:02x}\n> c0f5 {code:02x}\n"
        f"{turn(1, 1)}\n{fire(3, 5)}\n{fire(4, 5)}\n"
        "m 5194 5194\nm 6393 6393\nm 4ff2 4ff2"
        for code in (0x73, 0x72, 0x67, 0x6F)
    ]

    return {
        "bootstrap": commands(
            BOOT,
            "r\nm 0340 035d\nscreen\n> 0277 86\n> 00c6 01",
            'break 0fac\nx\nr\nbsave "map.bin" 0 5000 5f9f\nm 00f7 00fa',
            "break 0873\nx\nr\nm 4ff0 4fff\nm 6672 6690\nm 00f7 00fa",
            'bsave "units.bin" 0 4ff0 6690\nbreak 088d\nx\nr',
            "m 0340 035d\nm d000 d02f\nm 00f7 00fa\nscreen\nbank ram",
            'bsave "screen.bin" 0 c000 c43f\nbsave "charset.bin" 0 e000 ffff\nbank cpu',
        ),
        "edge": commands(
            # Move an axeman one step west with both commanders alive.
            GAME,
            "> 5189 69\n> 5281 7e\n> c16a 7e\n> 6420 01 08 16 10 10 71",
            cursor(1, 8),
            "> 0347 01",
            joystick(),
            "m 0340 035f\nm d027 d027\nm 6420 6425\nm 5280 5284",
            joystick(4),
            "m 0340 035f\nm d027 d027\nm 6420 6425\nm 5280 5284",
            'x\nbsave "edge_win.bin" 0 c000 c3e7\nm 034f 034f',
        ),
        "commander": commands(
            # A Lindwurm at (18,12) targets the original Eldoin commander.
            GAME,
            "> 0347 01\n> 034a 01\n> 54fe 69\n> 53d2 80\n> c21b 80\n> 65b2 12 0c 30 01 10 69",
            fire(18, 12),
            fire(19, 12),
            "m 034f 034f\nm 62b8 62bd\nm 65b2 65b7\nm 4ff0 4ff0\nm 53d3 53d3",
            'x\nbsave "win_commander.bin" 0 c000 c3e7',
        ),
        "last": commands(
            # Set the counter to one and put the final victim next to Eldoin's commander.
            GAME,
            "> 4ff0 01\n> 034a 01\n> 536e 69\n> 5383 7c\n> c1f4 7c\n> 6390 13 0b 05 01 09 69",
            fire(19, 12),
            fire(19, 11),
            "m 034f 034f\nm 62b8 62bd\nm 6390 6395\nm 4ff0 4ff0\nm 5383 5383",
            'x\nbsave "win_last.bin" 0 c000 c3e7',
        ),
        "fifteen": commands(
            GAME, "break 22d8\nm 4fff 4fff", full_game, 'x\nbsave "win_15.bin" 0 c000 c3e7'
        ),
        "actions": commands(
            GAME,
            # Open a gate under an eagle, fly left, close and reopen the same gate.
            "> 542d 69\n> c24e 69\n> 5194 76\n> c0f5 76\n> 610e 04 05 11 12 12 6f",
            turn(0, 2),
            fire(4, 5),
            "m 610e 6113\nm 5193 5196",
            turn(0, 0),
            fire(4, 5),
            joystick(4),
            "m 610e 6113\nm 5193 5196\nm 0350 0353",
            turn(0, 2),
            fire(4, 5),
            "m 5193 5196",
            joystick(),
            "m 5193 5196",
            # A Schwertträger moves through a prepared row of terrain.
            "> 528c 69\n> c175 69\n> 5233 74\n> c144 74\n> 5fa0 03 07 16 10 10 69",
            "> 5234 6c\n> c145 6c\n> 5235 69\n> c146 69\n> 5236 6b\n> c147 6b\n> 5237 71\n> c148 71",
            turn(0, 0),
            fire(3, 7),
            *([joystick(8) + "\nm 5fa0 5fa5"] * 3),
            "> 5fa3 01",
            joystick(8),
            "m 5fa0 5fa5",
            # Diagonal melee, then a second selection attempt and two scroll tests.
            "> 5189 69\n> 5288 7e\n> c171 7e\n> 6420 08 08 16 01 10 71\n> 5fa3 01",
            turn(0, 1),
            fire(7, 7),
            "m d027 d027\nm 0355 0359",
            joystick(10),
            "m 034b 034f",
            joystick(),
            "m 5fa0 5fa5\nm 6420 6425\nm 035c 035c\nm 1569 1569\nm d027 d027",
            fire(7, 7),
            "m d027 d027",
            turn(0, 1),
            cursor(0, 5),
            "> 0340 01",
            joystick(4),
            "m 0340 0341",
            turn(0, 2),
            cursor(0, 5),
            "> 0340 01",
            joystick(4),
            "m 0340 0341",
        ),
        "range": commands(PLAY, "break 13f3", *ranges),
        "phases": commands(
            GAME,
            "break 22d8\nm 4fff 4fff\nm 6672 668f\n> 5fa3 05\n> 667b 5a",
            *([corner + "\nm 0347 034b\nm 4fff 4fff\nm 5fa0 5fa5\nm 6672 668f"] * 6),
            'bsave "save_menu.bin" 0 c000 c3e7\ng 22ff\nm 0347 034b\nm 4fff 4fff',
            "> 4fff 14",
            turn(1, 2),
            corner,
            "m 4fff 4fff\nm 034f 034f",
        ),
        "siege": commands(
            GAME,
            "> 536e 69\n> 5193 7c\n> c0f4 7c\n> 6390 03 05 05 01 09 71",
            *attacks,
            turn(0, 2),
            fire(4, 5),
            "m 5194 5194",
            # Try to attack an eastern gate, then toggle it as Dailor.
            "> 0340 2a\n> 6390 44 06 05 01 09 69\n> 5224 7c\n> c133 7c 6f",
            turn(1, 1),
            fire(26, 6),
            fire(27, 6),
            "m 5225 5225\nm 6393 6393\nm 4ffc 4ffc",
            turn(1, 2),
            fire(27, 6),
            "m 5225 5225",
            joystick(),
            "m 5225 5225",
        ),
        "only-save": commands(
            DISK,
            GAME,
            "break 22d8\nbreak 2346\nbreak 2391\nbreak 0873",
            # Distinctive bytes in the header area, gap and extra byte of the payload.
            "> 4ff0 9e\n> 4fff 04\n> 5c80 45 23\n> 6678 33",
            turn(1, 2),
            corner,
            "> c3a4 20\n> 0277 41\n> 00c6 01\ng 22ff",
            'm 4ff0 4fff\nm 035c 035d\nm 6672 667d\nbsave "expected.bin" 0 4ff0 6678',
            # Allow the drive time to finish writing before detaching.
            "x\nr\nm 0340 035d\n> 01f2 84 08\nr sp=f1,x=08\ng 1581\nr\ndetach 8",
        ),
        "only-load": commands(
            DISK,
            BOOT,
            "> 0277 85\n> 00c6 01\nbreak 234f\nx",  # F1
            "> 0277 41\n> 00c6 01\nbreak 2391\nbreak 0ccf\nbreak 0873\nx\nr",
            "m 4ff0 4fff\nm 035c 035d\nm 5c80 5c81\nm 6672 667d",
            'bsave "from-drive.bin" 0 4ff0 6678\nx\nr',
            "m 4ff0 4fff\nm 035c 035d\nm 5c80 5c81\nm 6672 667d",
            'bsave "loaded.bin" 0 4ff0 6678\ndetach 8',
        ),
    }
