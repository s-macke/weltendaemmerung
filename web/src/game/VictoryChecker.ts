import { Player, Unit } from '../types';
import { GameState, MAX_ROUNDS } from './GameState';
import { ELDOIN_COMMANDER_TYPE } from '../data/units';

export const VICTORY_MESSAGES = {
  turnLimit: 'Eldoin defended successfully for 15 full rounds!',
  commanderDestroyed: "Dailor destroyed Eldoin's Commander!",
  westEdge: 'A Dailor unit reached the western edge of the map!',
  annihilation: 'Eldoin destroyed all Dailor forces!',
};

export type VictoryCondition = keyof typeof VICTORY_MESSAGES;

export interface VictoryResult {
  winner: Player;
  condition: VictoryCondition;
}

// $23C3 tests one-based cursor X = 1 and action >= $12 after a move.
export function reachesWestEdge(unit: Unit, x: number): boolean {
  return unit.owner === Player.Dailor && x === 0;
}

export function checkVictory(state: GameState): VictoryResult | null {
  const dailor = state.getPlayerUnits(Player.Dailor);
  if (dailor.some(unit => reachesWestEdge(unit, unit.x))) {
    return { winner: Player.Dailor, condition: 'westEdge' };
  }

  if (!state.units.some(unit => unit.type === ELDOIN_COMMANDER_TYPE && state.isUnitAlive(unit))) {
    return { winner: Player.Dailor, condition: 'commanderDestroyed' };
  }

  if (dailor.length === 0) {
    return { winner: Player.Eldoin, condition: 'annihilation' };
  }

  if (state.turnCounter >= MAX_ROUNDS) {
    return { winner: Player.Eldoin, condition: 'turnLimit' };
  }
  return null;
}

/**
 * Get a description of the current victory status.
 */
export function getVictoryStatus(state: GameState): string {
  if (state.winner === Player.Eldoin) {
    return 'Eldoin is victorious!';
  }

  if (state.winner === Player.Dailor) {
    return 'Dailor is victorious!';
  }

  // Show remaining turns
  const remainingTurns = MAX_ROUNDS - state.turnCounter;
  return `${remainingTurns} rounds remaining`;
}

/**
 * Get the win condition description for the winning player.
 */
export function getWinConditionDescription(state: GameState): string | null {
  const result = checkVictory(state);
  return result ? VICTORY_MESSAGES[result.condition] : null;
}

/**
 * Check if the game is over.
 */
export function isGameOver(state: GameState): boolean {
  return state.winner !== null;
}

/**
 * Count remaining units for each player.
 */
export function getUnitCounts(state: GameState): {
  eldoin: number;
  dailor: number;
} {
  let eldoin = 0;
  let dailor = 0;

  for (const unit of state.units) {
    if (state.isUnitAlive(unit)) {
      if (unit.owner === Player.Eldoin) {
        eldoin++;
      } else {
        dailor++;
      }
    }
  }

  return { eldoin, dailor };
}