// Core game state management for Weltendaemmerung

import { Player, Phase, TerrainType, Unit, Coord } from '../types';
import { getCharCodeAt, isOnMap, MAP_WIDTH, terrainForCode } from '../data/map';
import { INITIAL_UNITS } from '../data/initialUnits';
import { UNIT_STATS } from '../data/units';
import { GATE_POSITIONS, findGateAt } from '../data/gates';

// Gate state enum for tracking modifications
export enum GateState {
  Original = 0,    // Gate as placed on original map
  Pavement = 1,    // Converted to pavement by Eldoin (opens gate)
  Meadow = 2,      // Converted to meadow by Dailor
  Destroyed = 3,   // Destroyed by combat (becomes Pavement)
}

export const MAX_ROUNDS = 15;

export class GameState {
  // $4FFF counts completed rounds. The player sees the round in progress.
  turnCounter = 0;
  get currentRound(): number {
    return Math.min(this.turnCounter + 1, MAX_ROUNDS);
  }

  damageIndex = 0; // Low byte of the ROM operand at $1569
  private readonly destroyedWalls = new Set<number>();
  currentPlayer: Player = Player.Eldoin;
  phase: Phase = Phase.Movement;

  // Units
  units: Unit[] = [];
  selectedUnit: Unit | null = null;

  // Gate state tracking (13 positions)
  // Tracks state of each gate position
  gateStates: GateState[] = new Array(GATE_POSITIONS.length).fill(GateState.Original);

  // Victory state
  winner: Player | null = null;

  constructor() {
    this.initializeUnits();
  }

  /**
   * Initialize units from the initial placement data.
   */
  private initializeUnits(): void {
    this.units = INITIAL_UNITS.map((data, index) => {
      const stats = UNIT_STATS[data.type]!;
      return {
        id: index,
        x: data.x,
        y: data.y,
        type: data.type,
        owner: data.owner,
        defense: stats.defense,
        movement: stats.movement,
        maxMovement: stats.movement,
        hasAttacked: false,
      };
    });
  }

  /**
   * Reset game to initial state.
   */
  reset(): void {
    this.turnCounter = 0;
    this.damageIndex = 0;
    this.destroyedWalls.clear();
    this.currentPlayer = Player.Eldoin;
    this.phase = Phase.Movement;
    this.selectedUnit = null;
    this.gateStates = new Array(GATE_POSITIONS.length).fill(GateState.Original);
    this.winner = null;
    this.initializeUnits();
  }

  // Keep terrain beneath units separate. An occupied gate can be toggled
  // and its current terrain will be exposed on departure or death.
  getTerrainCode(pos: Coord): number {
    if (!isOnMap(pos.x, pos.y)) return 0x6D;
    if (this.destroyedWalls.has(pos.y * MAP_WIDTH + pos.x)) return 0x71;

    const gate = findGateAt(pos);
    if (gate) {
      switch (this.getGateState(gate.index)) {
        case GateState.Pavement:
        case GateState.Destroyed:
          return 0x71;
        case GateState.Meadow:
          return 0x69;
      }
    }
    return getCharCodeAt(pos.x, pos.y);
  }

  getTerrainAt(pos: Coord): TerrainType {
    return terrainForCode(this.getTerrainCode(pos));
  }

  destroyWall(pos: Coord): void {
    this.destroyedWalls.add(pos.y * MAP_WIDTH + pos.x);
  }

  /**
   * Get unit at map coordinates.
   * @returns Unit or undefined if no unit at position
   */
  getUnitAt(pos: Coord): Unit | undefined {
    return this.units.find(
      (u) => u.x === pos.x && u.y === pos.y && u.y !== 255
    );
  }

  /**
   * Get all living units owned by a player.
   */
  getPlayerUnits(player: Player): Unit[] {
    return this.units.filter((u) => u.owner === player && u.y !== 255);
  }

  /**
   * Check if a unit is alive (not destroyed).
   */
  isUnitAlive(unit: Unit): boolean {
    return unit.y !== 255;
  }

  /**
   * Mark a unit as destroyed.
   */
  destroyUnit(unit: Unit): void {
    unit.y = 255;
    if (this.selectedUnit === unit) {
      this.selectedUnit = null;
    }
  }

  /**
   * Reset movement points for all units at start of new round.
   */
  resetAllMovementPoints(): void {
    for (const unit of this.units) {
      if (this.isUnitAlive(unit)) {
        unit.movement = unit.maxMovement;
      }
    }
  }

  /**
   * Reset attack flags for all units at start of attack phase.
   * Each unit can attack once per attack phase.
   */
  resetAllAttackFlags(): void {
    for (const unit of this.units) {
      if (this.isUnitAlive(unit)) {
        unit.hasAttacked = false;
      }
    }
  }

  /**
   * Get combined state number (1-6) for turn display.
   * Combined State = (Phase × 2) + Player + 1
   */
  getCombinedState(): number {
    return this.phase * 2 + this.currentPlayer + 1;
  }

  /**
   * Set gate state at a gate index.
   */
  setGateState(gateIndex: number, state: GateState): void {
    if (gateIndex >= 0 && gateIndex < this.gateStates.length) {
      this.gateStates[gateIndex] = state;
    }
  }

  /**
   * Get gate state at a gate index.
   */
  getGateState(gateIndex: number): GateState {
    return this.gateStates[gateIndex] ?? GateState.Original;
  }

  /**
   * Check if gate at index was destroyed (permanently disabled).
   */
  isGateDestroyed(gateIndex: number): boolean {
    return this.gateStates[gateIndex] === GateState.Destroyed;
  }
}
