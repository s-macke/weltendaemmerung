// Movement system for Weltendaemmerung
// Handles movement validation and terrain costs

import { TerrainType, Unit, Coord, Phase } from '../types';
import { GameState } from './GameState';
import { reachesWestEdge } from './VictoryChecker';
import { isOnMap } from '../data/map';
import { getTerrainCost, canEnterTerrain } from '../data/terrain';
import { UNIT_STATS } from '../data/units';

/**
 * Represents a reachable position with path information.
 */
export interface ReachablePosition {
  coord: Coord;
  cost: number;
  path: Coord[];  // Path from unit to this tile (for path preview & execution)
}

/**
 * Simple priority queue implementation for Dijkstra's algorithm.
 */
class PriorityQueue<T> {
  private items: { item: T; priority: number }[] = [];

  push(item: T, priority: number): void {
    this.items.push({ item, priority });
    this.items.sort((a, b) => a.priority - b.priority);
  }

  pop(): T | undefined {
    return this.items.shift()?.item;
  }

  isEmpty(): boolean {
    return this.items.length === 0;
  }
}

const DIRECTIONS = [
  { dx: 0, dy: -1 }, { dx: 0, dy: 1 },
  { dx: -1, dy: 0 }, { dx: 1, dy: 0 },
];

function canMove(state: GameState, unit: Unit): boolean {
  return state.winner === null && state.phase === Phase.Movement &&
    unit.owner === state.currentPlayer && state.isUnitAlive(unit) && unit.movement > 0;
}

function canEnter(state: GameState, unit: Unit, target: Coord): boolean {
  return isOnMap(target.x, target.y) && canEnterTerrain(unit.type, state.getTerrainAt(target)) &&
    !state.getUnitAt(target);
}

export function canMoveTo(state: GameState, unit: Unit, target: Coord): boolean {
  return canMove(state, unit) && Math.abs(target.x - unit.x) + Math.abs(target.y - unit.y) === 1 &&
    canEnter(state, unit, target);
}

/**
 * Get the movement cost for a unit to leave a terrain type.
 */
export function getMovementCost(unit: Unit, terrain: TerrainType): number {
  return getTerrainCost(unit.type, terrain);
}

/**
 * Execute a movement from current position to target.
 * @returns true if movement was successful
 */
export function moveUnit(
  state: GameState,
  unit: Unit,
  target: Coord
): boolean {
  if (!canMoveTo(state, unit, target)) {
    return false;
  }

  // $0B01 subtracts from any positive balance and clamps an overdraft to zero.
  const cost = getMovementCost(unit, state.getTerrainAt(unit));
  unit.movement = Math.max(0, unit.movement - cost);
  unit.x = target.x;
  unit.y = target.y;
  if (reachesWestEdge(unit, unit.x)) {
    state.winner = unit.owner;
    state.selectedUnit = null;
  }

  return true;
}

/**
 * Get all valid movement targets for a unit.
 * Returns orthogonally adjacent tiles the unit can move to (4 directions only).
 */
export function getValidMoveTargets(state: GameState, unit: Unit): Coord[] {
  const targets: Coord[] = [];

  for (const { dx, dy } of DIRECTIONS) {
    const target: Coord = { x: unit.x + dx, y: unit.y + dy };
    if (canMoveTo(state, unit, target)) {
      targets.push(target);
    }
  }

  return targets;
}

/**
 * Check if a unit has any valid moves remaining.
 */
export function hasValidMoves(state: GameState, unit: Unit): boolean {
  if (!state.isUnitAlive(unit) || unit.movement <= 0) {
    return false;
  }

  return getValidMoveTargets(state, unit).length > 0;
}

/**
 * Get terrain info string for display.
 */
export function getTerrainName(terrain: TerrainType): string {
  switch (terrain) {
    case TerrainType.Meadow:
      return 'Meadow';
    case TerrainType.River:
      return 'River';
    case TerrainType.Forest:
      return 'Forest';
    case TerrainType.End:
      return 'End phase';
    case TerrainType.Swamp:
      return 'Swamp';
    case TerrainType.Gate:
      return 'Gate';
    case TerrainType.Mountains:
      return 'Mountains';
    case TerrainType.Pavement:
      return 'Pavement';
    case TerrainType.Wall:
      return 'Wall';
  }
}

/**
 * Get unit type info for display.
 */
export function getUnitInfo(unit: Unit): {
  name: string;
  range: number;
  movement: number;
  attack: number;
  defense: number;
} {
  const stats = UNIT_STATS[unit.type]!;
  return {
    name: stats.name,
    range: stats.range,
    movement: unit.movement,
    attack: stats.attack,
    defense: unit.defense,
  };
}

/**
 * Get all positions reachable by a unit within its remaining movement points.
 * Uses Dijkstra's algorithm to find optimal paths to all reachable tiles.
 *
 * @param state Current game state
 * @param unit The unit to check movement for
 * @returns Map of coordinate string keys to ReachablePosition objects
 */
export function getAllReachablePositions(
  state: GameState,
  unit: Unit
): Map<string, ReachablePosition> {
  const result = new Map<string, ReachablePosition>();

  if (!canMove(state, unit)) return result;

  // Priority queue ordered by cost (Dijkstra's algorithm)
  const queue = new PriorityQueue<{ pos: Coord; cost: number; path: Coord[] }>();

  // Start at unit position with cost 0
  queue.push({ pos: { x: unit.x, y: unit.y }, cost: 0, path: [] }, 0);

  // Track best cost to reach each position
  const visited = new Map<string, number>();

  while (!queue.isEmpty()) {
    const current = queue.pop()!;
    const key = `${current.pos.x},${current.pos.y}`;

    // Skip if we've already found a better path to this position
    if (visited.has(key) && visited.get(key)! <= current.cost) {
      continue;
    }

    visited.set(key, current.cost);

    // Add to result (except starting position)
    if (current.cost > 0) {
      result.set(key, {
        coord: current.pos,
        cost: current.cost,
        path: current.path,
      });
    }

    // A final step may use up the balance. Never preview paths beyond a win.
    if (current.cost >= unit.movement || reachesWestEdge(unit, current.pos.x)) continue;
    const cost = getMovementCost(unit, state.getTerrainAt(current.pos));
    const newCost = Math.min(unit.movement, current.cost + cost);

    for (const { dx, dy } of DIRECTIONS) {
      const neighbor = { x: current.pos.x + dx, y: current.pos.y + dy };
      if (visited.has(`${neighbor.x},${neighbor.y}`) || !canEnter(state, unit, neighbor)) continue;
      // Add to queue with new path
      const newPath = [...current.path, neighbor];
      queue.push({ pos: neighbor, cost: newCost, path: newPath }, newCost);
    }
  }

  return result;
}

/**
 * Execute a multi-step movement path for a unit.
 * Moves the unit along the path, deducting movement costs.
 *
 * @param state Current game state
 * @param unit The unit to move
 * @param path Array of coordinates to move through
 * @returns true if movement was successful
 */
export function executeMovementPath(
  state: GameState,
  unit: Unit,
  path: Coord[]
): boolean {
  if (path.length === 0) {
    return false;
  }

  // Execute each step in the path
  for (const target of path) {
    if (!moveUnit(state, unit, target)) {
      // Movement failed - unit stops where it is
      return false;
    }
    if (state.winner !== null) break;
  }

  return true;
}