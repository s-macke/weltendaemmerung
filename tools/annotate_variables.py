#!/usr/bin/env python3
"""
Annotate assembler files with variable comments based on docs/variables.md
"""
import re
from pathlib import Path

# Variable mapping: address -> (name, short_description)
# Addresses in uppercase without $
VARIABLES = {
    # Zero page
    "01": ("CPU_PORT", "memory config"),
    "61": ("FAC_EXPONENT", "primary BASIC FAC exponent"),
    "65": ("FAC_LOW", "low byte of converted distance"),
    "A7": ("TEMP_SPRITE_Y", "sprite row"),
    "A8": ("TEMP_SPRITE_X", "sprite X, converted to column"),
    "A9": ("TEMP_SPRITE_MSB", "sprite X high bit"),
    "B4": ("MAP_PTR", "map data ptr lo"),
    "B5": ("MAP_PTR", "map data ptr hi"),
    "D1": ("SCREEN_PTR", "screen line ptr lo"),
    "D2": ("SCREEN_PTR", "screen line ptr hi"),
    "D3": ("CURSOR_COL", "cursor column"),
    "D6": ("CURSOR_ROW", "cursor row"),
    "F3": ("COLOR_PTR", "color RAM ptr lo"),
    "F4": ("COLOR_PTR", "color RAM ptr hi"),
    "F7": ("TEMP_PTR1", "general ptr lo"),
    "F8": ("TEMP_PTR1", "general ptr hi"),
    "F9": ("TEMP_PTR2", "general ptr lo"),
    "FA": ("TEMP_PTR2", "general ptr hi"),
    # Page 2
    "0286": ("CHARCOLOR", "char color"),
    "0288": ("HIBASE", "screen mem page"),
    # IRQ Vector
    "0314": ("IRQ_VECTOR", "IRQ vector lo"),
    "0315": ("IRQ_VECTOR", "IRQ vector hi"),
    # Game variables $0340+
    "0340": ("SCROLL_X", "map scroll X"),
    "0341": ("SCROLL_Y", "map scroll Y"),
    "0342": ("TEMP_CALC", "temp calc lo"),
    "0343": ("TEMP_CALC", "temp calc hi"),
    "0344": ("TEMP_STORE", "temp storage lo"),
    "0345": ("TEMP_STORE", "temp storage hi"),
    "0346": ("SCRATCH_VAR", "IRQ counter or temporary data"),
    "0347": ("CURRENT_PLAYER", "active player"),
    "0348": ("IRQ_COUNT", "IRQ timer"),
    "034A": ("GAME_STATE", "game phase"),
    "034B": ("CURSOR_MAP_X", "one-based map X"),
    "034C": ("CURSOR_MAP_Y", "one-based map Y"),
    "034D": ("PREV_JOY", "prev joystick"),
    "034E": ("UNIT_TYPE_IDX", "unit index or gate occupant marker"),
    "034F": ("ACTION_UNIT", "action index or victory flag"),
    "0350": ("STORED_PTR", "F9/FA backup lo"),
    "0351": ("STORED_PTR", "F9/FA backup hi"),
    "0352": ("MOVING_GLYPH", "unit glyph during movement"),
    "0353": ("MOVE_FLAG", "movement sound and blocked-step flag"),
    "0354": ("JOY_STATE", "joystick state"),
    "0355": ("ATTACK_SRC_X", "one-based attack source X"),
    "0356": ("ATTACK_SRC_Y", "one-based attack source Y"),
    "0357": ("ATTACKER_TYPE", "attacker type"),
    "0358": ("ATTACKER_PTR", "attacker data ptr lo"),
    "0359": ("ATTACKER_PTR", "attacker data ptr hi"),
    "035C": ("TEMP_COMBAT", "damage or disk filename letter"),
    "035D": ("MENU_SELECT", "new game or successful load"),
    # High memory - state variables (saved to disk)
    "4FF0": ("STATE_DAILOR_UNITS", "Dailor unit count (decremented on kill)"),
    # Gate/build location flags $4FF2-$4FFE
    "4FF2": ("STATE_GATE_FLAGS", "gate flags indexed by site"),
    "4FFF": ("STATE_TURN_COUNTER", "completed rounds, BCD"),
    # Sprite pointers
    "C3F8": ("SPRITE_PTRS", "sprite pointers"),
    "C3F9": ("SPRITE_PTRS", "sprite pointers"),
    "C3FA": ("SPRITE_PTRS", "sprite pointers"),
    "C3FB": ("SPRITE_PTRS", "sprite pointers"),
    "C3FC": ("SPRITE_PTRS", "sprite pointers"),
    "C3FD": ("SPRITE_PTRS", "sprite pointers"),
    "C3FE": ("SPRITE_PTRS", "sprite pointers"),
    "C3FF": ("SPRITE_PTRS", "sprite pointers"),
}

# Match an instruction operand, excluding immediates, directives and
# existing comments. A .byte containing $61 is data, not a FAC access.
ADDRESS_PATTERN = re.compile(r'^\s*[A-Za-z]{3}\s+\(?\$([0-9A-Fa-f]{2,4})(?=[,)\s]|$)')


def annotate_line(line):
    """Add missing variable annotations without overwriting manual notes."""
    if ';' in line:
        return line
    match = ADDRESS_PATTERN.match(line)
    entry = VARIABLES.get(match[1].upper()) if match else None
    if entry is None:
        return line
    name, description = entry
    instruction = line.rstrip()
    return f"{instruction:<32}; {name} ({description})\n"


def process_file(filepath):
    path = Path(filepath)
    before = path.read_text()
    after = ''.join(annotate_line(line) for line in before.splitlines(keepends=True))
    if before == after:
        return False
    path.write_text(after)
    return True


def main():
    directory = Path(__file__).resolve().parents[1] / 'disassembly'
    for path in sorted(directory.glob('*.asm')):
        status = "modified" if process_file(path) else "no changes"
        print(f"{path.name}: {status}")


if __name__ == '__main__':
    main()
