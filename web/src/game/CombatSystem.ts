import { Coord, Phase, Player, TerrainType, Unit } from '../types';
import { GameState, GateState } from './GameState';
import { UNIT_STATS } from '../data/units';
import { DAMAGE_BONUSES } from '../data/damage';
import { findGateAt } from '../data/gates';
import { checkVictory } from './VictoryChecker';

// $13AE converts the nonnegative distance to an integer before comparing.
// floor(sqrt(d2)) <= R is equivalent to d2 < (R + 1)^2.
export function isPositionInRange(attacker: Unit, pos: Coord): boolean {
  const range = UNIT_STATS[attacker.type]!.range;
  const dx = pos.x - attacker.x;
  const dy = pos.y - attacker.y;
  return dx * dx + dy * dy < (range + 1) ** 2;
}

export const isInRange = isPositionInRange;

export function canSelectAttacker(state: GameState, attacker: Unit): boolean {
  return state.winner === null && state.phase === Phase.Attack &&
    state.currentPlayer === attacker.owner && state.isUnitAlive(attacker) && !attacker.hasAttacked;
}

export function canAttack(state: GameState, attacker: Unit, target: Unit): boolean {
  return canSelectAttacker(state, attacker) && state.isUnitAlive(target) &&
    attacker.owner !== target.owner && isInRange(attacker, target);
}

export function canAttackStructure(state: GameState, attacker: Unit, pos: Coord): boolean {
  const stats = UNIT_STATS[attacker.type]!;
  if (!canSelectAttacker(state, attacker) || !stats.canAttackStructures ||
      !isPositionInRange(attacker, pos) || state.getUnitAt(pos)) return false;

  if (state.getTerrainAt(pos) === TerrainType.Gate) {
    const gate = findGateAt(pos);
    return gate?.territory === Player.Eldoin && !state.isGateDestroyed(gate.index);
  }

  // $1F1C maps fortress pieces and $72 to action 9. $73 displays the
  // same name but has action 10, which $134C never accepts.
  const tile = state.getTerrainCode(pos);
  return !stats.canAttackGatesOnly && (tile < 0x69 || tile === 0x72);
}

export function calculateDamage(attackerType: number, index = 0): number {
  return UNIT_STATS[attackerType]!.attack + DAMAGE_BONUSES[index & 0xFF]!;
}

/**
 * Apply damage to a target unit.
 * @returns true if the unit was destroyed
 */
export function applyDamage(
  state: GameState,
  target: Unit,
  damage: number
): boolean {
  target.defense -= damage;

  if (target.defense <= 0) {
    state.destroyUnit(target);

    // Check victory condition (Commander destroyed or all Dailor units destroyed)
    const result = checkVictory(state);
    if (result !== null) {
      state.winner = result.winner;
    }

    return true;
  }

  return false;
}

/**
 * Execute an attack on a target unit.
 * @returns Object with damage dealt and whether target was destroyed
 */
export function attackUnit(
  state: GameState,
  attacker: Unit,
  target: Unit
): { damage: number; destroyed: boolean } {
  if (!canAttack(state, attacker, target)) {
    return { damage: 0, destroyed: false };
  }

  const damage = calculateDamage(attacker.type, state.damageIndex);
  state.damageIndex = (state.damageIndex + 1) & 0xFF;
  const destroyed = applyDamage(state, target, damage);

  // Mark unit as having attacked (each unit can only attack once per phase)
  attacker.hasAttacked = true;

  return { damage, destroyed };
}

/**
 * Execute an attack on a structure (gate/wall).
 * When destroyed, structures become Pavement.
 * @returns true if structure was destroyed
 */
export function attackStructure(
  state: GameState,
  attacker: Unit,
  pos: Coord
): boolean {
  if (!canAttackStructure(state, attacker, pos)) {
    return false;
  }

  const gate = findGateAt(pos);
  if (gate) {
    state.setGateState(gate.index, GateState.Destroyed);
  } else {
    state.destroyWall(pos);
  }
  attacker.hasAttacked = true;
  return true;
}

/**
 * Get all valid attack targets for a unit (enemy units in range).
 */
export function getValidAttackTargets(state: GameState, unit: Unit): Unit[] {
  if (!state.isUnitAlive(unit)) {
    return [];
  }

  return state.units.filter((target) => canAttack(state, unit, target));
}

/**
 * Get all valid structure targets for a unit (gates/walls in range).
 */
export function getValidStructureTargets(
  state: GameState,
  unit: Unit
): Coord[] {
  if (!state.isUnitAlive(unit)) {
    return [];
  }

  const stats = UNIT_STATS[unit.type]!;
  if (!stats.canAttackStructures) {
    return [];
  }

  const targets: Coord[] = [];
  const range = stats.range;

  // Check all positions within range
  for (let dy = -range; dy <= range; dy++) {
    for (let dx = -range; dx <= range; dx++) {
      const pos: Coord = { x: unit.x + dx, y: unit.y + dy };
      if (canAttackStructure(state, unit, pos)) {
        targets.push(pos);
      }
    }
  }

  return targets;
}