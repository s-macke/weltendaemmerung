// Core game types for Weltendaemmerung

// Map coordinates
export interface Coord {
  x: number;
  y: number;
}

// Player factions
export enum Player {
  Eldoin = 0,  // Western faction (defender)
  Dailor = 1   // Eastern faction (attacker)
}

// Game phases
export enum Phase {
  Movement = 0,      // Bewegungsphase - full movement points
  Attack = 1,        // Angriffsphase - one attack per unit, movement disabled
  Fortification = 2  // Torphase - toggle active gates
}

// Terrain types
export enum TerrainType {
  Meadow = 0,     // $69-$6A - Easy traversal
  River = 1,      // $6B - Water, varies by unit
  Forest = 2,     // $6C - Slows movement
  End = 3,        // $6D - End phase (corner button)
  Swamp = 4,      // $6E - Difficult terrain
  Gate = 5,       // $6F - Fortification point
  Mountains = 6,  // $70 - Blocking terrain
  Pavement = 7,   // $71 - Fast movement
  Wall = 8        // $72-$73 - Wall and fortress glyphs ($61-$68)
}

// Unit representation
export interface Unit {
  id: number;          // Unique identifier
  x: number;           // Map X position (0-79)
  y: number;           // Map Y position (0-39), 255 = destroyed
  type: number;        // Unit type (0-15)
  owner: Player;       // Eldoin (0) or Dailor (1)
  defense: number;     // Current defense (decreases in combat)
  movement: number;    // Remaining movement this phase
  maxMovement: number; // Max movement (reset each round)
  hasAttacked: boolean; // True if unit has attacked this attack phase
}
