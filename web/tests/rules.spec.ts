import { test, expect } from '@playwright/test';
import { createHash } from 'node:crypto';
import { readFileSync } from 'node:fs';
import { Phase, Player, TerrainType } from '../src/types';
import { getCharCodeAt, terrainForCode } from '../src/data/map';
import { GATE_POSITIONS } from '../src/data/gates';
import { INITIAL_UNITS } from '../src/data/initialUnits';
import { canEnterTerrain, getTerrainCost, TERRAIN_COST_TABLES } from '../src/data/terrain';
import { UNIT_STATS } from '../src/data/units';
import {
  GameState, advanceTurn, attackStructure, attackUnit, calculateDamage, canAttackStructure,
  canMoveTo, checkVictory, executeMovementPath, getAllReachablePositions, getUnitCounts,
  getValidStructureTargets, isPositionInRange, moveUnit, performTorphase,
} from '../src/game';

function place(state: GameState, type: number, x: number, y: number) {
  const unit = state.units.find(u => u.type === type)!;
  return Object.assign(unit, { x, y });
}

test('placements, owners, stats, costs and gate coordinates agree with the archived PRG', () => {
  const prg = readFileSync(new URL('../../disassembly/archive/weltendaemmerung.bin', import.meta.url));
  const read = (address: number) => prg[address - prg.readUInt16LE(0) + 2]!;
  const bcd = (address: number) => Number(read(address).toString(16));
  const units = [];
  let type = -1;
  for (let a = 0x1057; read(a) !== 0xFF;) {
    if (read(a) >= 0x80) type = read(a++) - 0x80;
    else units.push({ x: read(a++), y: read(a++), type, owner: type < 7 ? Player.Eldoin : Player.Dailor });
  }
  expect(INITIAL_UNITS).toEqual(units);
  expect(getUnitCounts(new GameState())).toEqual({ eldoin: 133, dailor: 159 });
  expect(UNIT_STATS).toHaveLength(16);
  UNIT_STATS.forEach((unit, i) => {
    expect([unit.defense, unit.range, unit.movement, unit.attack])
      .toEqual([0x1017, 0x1027, 0x1037, 0x1047].map(a => bcd(a + i)));
    expect(unit.tileCode).toBe(0x74 + i);
    expect(unit.owner).toBe(i < 7 ? Player.Eldoin : Player.Dailor);
    const { river, forest, swamp } = TERRAIN_COST_TABLES;
    expect([river[i], forest[i], swamp[i]]).toEqual([0x0BC3, 0x0BD3, 0x0BE3].map(a => read(a + i)));
  });
  expect(GATE_POSITIONS).toHaveLength(13);
  for (const { index, pos, territory } of GATE_POSITIONS) {
    expect(pos).toEqual({ x: read(0x0F5D + index) - 1, y: read(0x0F6A + index) - 1 });
    expect(getCharCodeAt(pos.x, pos.y)).toBe(0x6F);
    expect(territory).toBe(pos.x < 59 ? Player.Eldoin : Player.Dailor);
  }
  for (const x of [0, 79]) for (const y of [0, 39]) expect(getCharCodeAt(x, y)).toBe(0x6D);
});

test('all terrain glyphs match the fresh VICE map and obey C64 entry and departure rules', () => {
  // First 3,200 bytes of map.bin from the bootstrap scenario, before unit placement.
  const cells = Uint8Array.from({ length: 3200 }, (_, i) => getCharCodeAt(i % 80, Math.floor(i / 80)));
  expect(createHash('sha256').update(cells).digest('hex'))
    .toBe('991233e14029c7b3e81570b29f36ab987ec924a9f0f379054ae5d5b62ed5f6d2');

  const { river, forest, swamp } = TERRAIN_COST_TABLES;
  for (const { type } of UNIT_STATS) {
    for (let code = 0x61; code <= 0x73; code++) {
      const terrain = terrainForCode(code);
      const allowed = type === 2 || type === 9 || (type === 4
        ? code === 0x6B
        : (code >= 0x69 && code <= 0x6E) || code === 0x71);
      const expectedCost = code === 0x6B ? river[type] : code === 0x6C ? forest[type]
        : code === 0x6E ? swamp[type] : 1;
      expect([canEnterTerrain(type, terrain), getTerrainCost(type, terrain)],
        `type ${type}, terrain $${code.toString(16)}`).toEqual([allowed, expectedCost]);
    }
  }
});

test('six states per round and victory only on the 90th phase advance', () => {
  const state = new GameState();
  for (let step = 0; step < 90; step++) {
    expect(state.getCombinedState()).toBe(step % 6 + 1);
    expect(state.turnCounter).toBe(Math.floor(step / 6));
    expect(state.currentRound).toBe(Math.floor(step / 6) + 1);
    expect(checkVictory(state)).toBeNull();
    advanceTurn(state);
  }
  expect(checkVictory(state)).toEqual({ winner: Player.Eldoin, condition: 'turnLimit' });
  expect(state.winner).toBe(Player.Eldoin);
  advanceTurn(state);
  expect(state.turnCounter).toBe(15);
  state.reset();
  expect(state.turnCounter).toBe(0);
  expect(checkVictory(state)).toBeNull();
});

test('a path stops at the western edge, including a final step costing all remaining points', () => {
  const state = new GameState();
  const axe = place(state, 10, 1, 8);
  expect(moveUnit(state, axe, { x: 0, y: 8 })).toBe(false);
  advanceTurn(state);
  expect(executeMovementPath(state, axe, [{ x: 0, y: 8 }, { x: 0, y: 9 }])).toBe(true);
  expect([axe.x, axe.y]).toEqual([0, 8]);
  expect(state.winner).toBe(Player.Dailor);
  expect(checkVictory(state)?.condition).toBe('westEdge');
  expect(getAllReachablePositions(state, axe).size).toBe(0);

  state.reset();
  const eldo = place(state, 0, 1, 8);
  expect(moveUnit(state, eldo, { x: 0, y: 8 })).toBe(true);
  expect(checkVictory(state)).toBeNull();
  eldo.y = 255;
  advanceTurn(state);
  const last = place(state, 10, 1, 8);
  last.movement = 1;
  expect(moveUnit(state, last, { x: 0, y: 8 })).toBe(true);
  expect(state.winner).toBe(Player.Dailor);
});

test('departure costs and the final overdraft agree between preview and execution', () => {
  const state = new GameState();
  const sword = place(state, 0, 26, 2);
  expect(state.getTerrainAt(sword)).toBe(TerrainType.Meadow);
  const forest = { x: 27, y: 2 };
  expect(state.getTerrainAt(forest)).toBe(TerrainType.Forest);
  expect(moveUnit(state, sword, forest)).toBe(true);
  expect(sword.movement).toBe(9);
  expect(moveUnit(state, sword, { x: 26, y: 2 })).toBe(true);
  expect(sword.movement).toBe(7);
  sword.movement = 2;
  const reachable = getAllReachablePositions(state, sword);
  expect(reachable.get('27,2')?.cost).toBe(1);
  expect(reachable.get('28,2')?.cost).toBe(2);
  expect(reachable.has('29,2')).toBe(false);
  expect(executeMovementPath(state, sword, reachable.get('28,2')!.path)).toBe(true);
  expect(sword.movement).toBe(0);
  expect(moveUnit(state, sword, { x: 29, y: 2 })).toBe(false);
});

test('bounds, occupancy, flight, river entry and phase locks', () => {
  const state = new GameState();
  const eagle = place(state, 2, 0, 0);
  expect(canMoveTo(state, eagle, { x: -1, y: 0 })).toBe(false);
  expect(canMoveTo(state, eagle, { x: 0, y: -1 })).toBe(false);
  expect(canMoveTo(state, eagle, { x: 1, y: 1 })).toBe(false);
  expect(moveUnit(state, eagle, { x: 1, y: 0 })).toBe(true);
  const sword = place(state, 0, 2, 0);
  expect(canMoveTo(state, eagle, sword)).toBe(false);
  place(state, 2, 3, 7);
  expect(canMoveTo(state, eagle, { x: 4, y: 7 })).toBe(true);
  const ship = place(state, 4, 27, 0);
  expect(canMoveTo(state, ship, { x: 28, y: 0 })).toBe(true);
  expect(canMoveTo(state, ship, { x: 27, y: 1 })).toBe(false);
  state.phase = Phase.Attack;
  expect(getAllReachablePositions(state, eagle).size).toBe(0);
  expect(moveUnit(state, eagle, { x: 4, y: 7 })).toBe(false);
});

test('range truncates before comparison for every offset and unit type', () => {
  for (const unit of UNIT_STATS) {
    const attacker = { ...new GameState().units[0]!, type: unit.type, x: 0, y: 0 };
    for (let x = 0; x < 80; x++) {
      for (let y = 0; y < 40; y++) {
        const expected = Math.floor(Math.hypot(x, y)) <= unit.range;
        if (isPositionInRange(attacker, { x, y }) !== expected) {
          throw new Error(`Range ${unit.range} at (${x},${y}) should be ${expected}`);
        }
      }
    }
  }
});

test('diagonal melee consumes one attack and one KERNAL bonus', () => {
  const state = new GameState();
  const sword = place(state, 0, 7, 7);
  const axe = place(state, 10, 8, 8);
  expect(attackUnit(state, sword, axe).damage).toBe(0);
  state.phase = Phase.Attack;
  expect(attackUnit(state, sword, axe)).toEqual({ damage: 7, destroyed: false });
  expect(axe.defense).toBe(9);
  expect(attackUnit(state, sword, axe).damage).toBe(0);
  expect(state.damageIndex).toBe(1);
  advanceTurn(state);
  expect(attackUnit(state, axe, sword).damage).toBe(7);
  expect(state.damageIndex).toBe(2);
  state.reset();
  expect(state.damageIndex).toBe(0);
  const bonuses = Array.from({ length: 256 }, (_, i) => calculateDamage(0, i) - 4);
  expect(bonuses.slice(0, 5)).toEqual([3, 3, 0, 4, 2]);
  expect([0, 1, 2, 3, 4].map(v => bonuses.filter(b => b === v).length)).toEqual([81, 68, 44, 47, 16]);
  expect(calculateDamage(0, 256)).toBe(7);
});

test('commander death and the final Dailor casualty give opposite winners', () => {
  const state = new GameState();
  state.currentPlayer = Player.Dailor;
  state.phase = Phase.Attack;
  const dragon = place(state, 12, 18, 12);
  const commander = state.units.find(u => u.type === 6)!;
  expect(attackUnit(state, dragon, commander).destroyed).toBe(true);
  expect(checkVictory(state)).toEqual({ winner: Player.Dailor, condition: 'commanderDestroyed' });

  state.reset();
  state.phase = Phase.Attack;
  const target = place(state, 8, 19, 11);
  for (const unit of state.getPlayerUnits(Player.Dailor)) {
    if (unit !== target) state.destroyUnit(unit);
  }
  expect(attackUnit(state, state.units.find(u => u.type === 6)!, target).destroyed).toBe(true);
  expect(checkVictory(state)).toEqual({ winner: Player.Eldoin, condition: 'annihilation' });
});

test('occupied gates preserve changes after departure and can close again', () => {
  const state = new GameState();
  const gate = { x: 4, y: 5 };
  const eagle = place(state, 2, 4, 5);
  state.phase = Phase.Fortification;
  expect(performTorphase(state, gate)).toBe(true);
  state.phase = Phase.Movement;
  expect(moveUnit(state, eagle, { x: 3, y: 5 })).toBe(true);
  expect(state.getTerrainCode(gate)).toBe(0x71);
  state.phase = Phase.Fortification;
  expect(performTorphase(state, gate)).toBe(true);
  expect(state.getTerrainCode(gate)).toBe(0x6F);
  const east = { x: 69, y: 6 };
  expect(performTorphase(state, east)).toBe(false);
  state.currentPlayer = Player.Dailor;
  expect(performTorphase(state, east)).toBe(true);
  expect(state.getTerrainCode(east)).toBe(0x69);
});

test('siege respects the two wall action codes, occupancy, gates and permanent damage', () => {
  const state = new GameState();
  state.currentPlayer = Player.Dailor;
  state.phase = Phase.Attack;
  const catapult = place(state, 8, 3, 5);
  const fortress = { x: 4, y: 7 };
  const wall = { x: 10, y: 4 };
  const otherWall = { x: 10, y: 13 };
  const gate = { x: 4, y: 5 };
  const targets = getValidStructureTargets(state, catapult);
  expect(targets).toContainEqual(fortress);
  expect(targets).toContainEqual(wall);
  expect(targets).not.toContainEqual(otherWall);
  expect(attackStructure(state, catapult, otherWall)).toBe(false);
  expect(attackStructure(state, catapult, wall)).toBe(true);
  expect(attackStructure(state, catapult, gate)).toBe(false);
  expect(state.getTerrainCode(wall)).toBe(0x71);
  const dragon = place(state, 12, 3, 7);
  expect(attackStructure(state, dragon, fortress)).toBe(true);
  const ram = place(state, 13, 3, 6);
  expect(canAttackStructure(state, ram, { x: 4, y: 6 })).toBe(false);
  const eagle = place(state, 2, 4, 5);
  expect(canAttackStructure(state, ram, gate)).toBe(false);
  state.destroyUnit(eagle);
  expect(attackStructure(state, ram, gate)).toBe(true);
  expect(state.damageIndex).toBe(0);
  const east = place(state, 8, 68, 6);
  east.hasAttacked = false;
  expect(attackStructure(state, east, { x: 69, y: 6 })).toBe(false);
  state.currentPlayer = Player.Eldoin;
  state.phase = Phase.Fortification;
  expect(performTorphase(state, gate)).toBe(false);
  expect(state.getTerrainAt(gate)).toBe(TerrainType.Pavement);
  state.reset();
  expect(state.getTerrainCode(fortress)).toBe(0x67);
  expect(state.getTerrainCode(wall)).toBe(0x72);
  expect(state.getTerrainCode(gate)).toBe(0x6F);
});
