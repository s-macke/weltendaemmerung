# Weltendämmerung · Web game manual

![Weltendämmerung title screen](title.png)

Two players share one screen to decide who rules Thainfal. **Eldoin** commands the 133 yellow defenders. **Dailor** commands the 159 dark invaders. [Play in the browser](https://s-macke.github.io/weltendaemmerung/).

## Victory conditions

| If this happens | Winner |
|-----------------|--------|
| Any Dailor unit reaches the **leftmost column** of the map | Dailor, immediately |
| Eldoin's Commander is killed | Dailor, immediately |
| The last Dailor unit is killed | Eldoin, immediately |
| Both players finish all three phases of round 15 | Eldoin |

Dailor can win without attacking the Commander. Eldoin needs to guard the whole western edge, including routes over mountains and walls. Dailor's own Commander can fall without ending the game.

After victory, press **Enter** or choose **PLAY AGAIN** to return to the title. Start another game to reset both armies, the gates and the round counter.

## Getting started

Click **START GAME** or press **Enter**. The map opens on Eldoin's side. Move the pointer over a unit to see its name and statistics.

| Control | Action |
|---------|--------|
| Arrow keys, pointer near a map edge or touch drag | Scroll the map |
| Left click or tap | Select a unit, choose a destination or target, or operate a gate |
| Right click | Cancel selection |
| **END TURN** or **Space** | Finish the current player's part of the current phase |

You can also click an uncovered **ENDE** corner to finish. If a selected unit can move there, clicking the corner moves it instead. Right-click first to cancel the selection.

## Turn structure

Each numbered turn is one full round. **Eldoin goes first in every phase.**

| Phase | First | Then |
|-------|-------|------|
| MOV · Movement | Eldoin moves | Dailor moves |
| ATK · Attack | Eldoin attacks | Dailor attacks |
| FOR · Fortification | Eldoin operates gates | Dailor operates gates |

Take as many legal actions as you want before pressing **END TURN**. You can pass without acting. The number in the header changes only after Dailor finishes FOR. **Turn 15 is fully playable.**

## Movement phase (MOV)

![Eldoin movement phase with reachable destinations](movement-phase.png)

1. Select one of your units. The highlighted area shows the cells it can reach.
2. Point at a destination to preview the route. Click to follow it. Every step goes up, down, left or right.
3. Keep moving while the unit has points left, or switch to another unit. Each unit gets its full allowance back next round.

**You pay for the cell you leave.** A Sword Bearer pays one point to go from meadow into forest, then two to leave the forest. With just one point left, the unit can still take one legal step. The balance stops at zero. No unit can enter or pass through an occupied cell.

### Terrain reference

| Terrain | Cost to leave | Who can enter |
|---------|--------------:|---------------|
| Meadow or pavement | 1 | All except Warships |
| River | 1–5 | All units, including ground troops |
| Forest | 1–7 | All except Warships |
| Swamp | 1–7 | All except Warships |
| Mountains, closed gates and walls | 1 | Eagles and Bloodsuckers |
| ENDE corner | 1 | All except Warships |

Eagles and Bloodsuckers fly over any terrain for one point per step. Warships stay on rivers. Dragons move on the ground. See [costs by unit](../docs/movement.md#unit-cost-summary).

## Attack phase (ATK)

![Eldoin attack phase with range and available targets](attack-phase.png)

Select one of your units with **Act 1/1**, then click an enemy or an eligible structure. The second click resolves the attack. An invalid target cancels selection without spending the attack. Each unit gets **one successful attack** per attack phase. You can scroll to aim, but units stay in place.

### Range and damage

Attacks can travel diagonally and cross obstacles. The game rounds distance down. At range 1, all eight neighboring cells are in reach. At range 2, a target two cells across and two down is in reach, while a target three cells straight ahead is too far.

Damage equals **Atk plus a bonus of 0–4**. Both players draw from the same repeating [C64 bonus sequence](../docs/attack.md#bonus-sequence). Only hits on units advance it. The first hit gets +3. Damage reduces **Def**. A unit at zero defense is destroyed.

### Siege

Catapults and Dragons can destroy fortress masonry, certain wall sections and closed western gates. Battering Rams can destroy those gates. Some wall sections look similar and withstand siege. Use the white target outlines to identify eligible structures. A unit standing on a structure covers it.

A successful siege leaves pavement. Destroyed gates cannot be rebuilt.

## Fortification phase (FOR)

![Eldoin gate phase with eligible gate sites highlighted](fortification-phase.png)

Click a highlighted gate site to open or close it. Eldoin controls ten sites and opens gates to pavement. Dailor controls three and opens them to meadow. Clicking again closes the gate. There is no limit on toggles during your phase.

You can operate a gate even with a unit on top. The unit stays put. The new terrain remains when it leaves.

## Status display

The header shows the current player, phase and round. The bar below the map shows terrain and the unit under the pointer. When you point at empty terrain it can also show the selected unit.

| Stat | Meaning |
|------|---------|
| Rng | Attack range |
| Mov | Movement left / maximum |
| Act | Attacks left / maximum, shown during ATK |
| Atk | Base attack damage |
| Def | Current / starting defense |

See the [unit reference](../docs/units.md#unit-statistics) for all 16 types.

## Strategic tips

**Eldoin** can use walls to funnel ground units. Keep archers near open routes to the western edge. A single Bloodsucker getting through ends the game.

**Dailor** can threaten two objectives at once. Send a flier west while siege units open a path to the Commander. Use the movement phase of turn 15 even if you have no time for another round.

The browser game is silent and has no disk saves. For the original C64 controls and between-round save prompt, see [program flow](../docs/program_flow.md).
