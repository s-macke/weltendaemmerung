// Weltendaemmerung - Web Port Entry Point
// A Commodore 64 fantasy strategy game for two players

import { C64_COLORS } from './utils/colors';
import { MAP_WIDTH, MAP_HEIGHT } from './data/map';
import { GameState } from './game/GameState';
import { CursorRenderer } from './rendering';
import { TitleScreen, VictoryScreen, GameChrome, StatusBar, initScreens, showScreen } from './screens';
import { Phase, TerrainType } from './types';
import { advanceTurn } from './game/TurnManager';
import { checkVictory } from './game/VictoryChecker';
import { getAllReachablePositions, executeMovementPath, ReachablePosition } from './game/MovementSystem';
import { canSelectAttacker, attackUnit, attackStructure } from './game/CombatSystem';
import { performTorphase, getValidTorphasePositions } from './game/FortificationSystem';

// Tile rendering constants
const TILE_SIZE = 8;
const VIEWPORT_WIDTH = 40;  // tiles
const VIEWPORT_HEIGHT = 19; // tiles
const TILE_OFFSET = 0x5E;   // First tile character code

// Tile images cache
const tileImages: Map<number, HTMLImageElement> = new Map();

// Viewport position
let viewportX = 0;
let viewportY = 0;

// Game state
let gameState = new GameState();

// UI Components
const titleScreen = new TitleScreen();
const victoryScreen = new VictoryScreen();
const gameChrome = new GameChrome();
const statusBar = new StatusBar();
const cursorRenderer = new CursorRenderer();

// Cursor position for status bar
let cursorMapX = 0;
let cursorMapY = 0;

// Game running flag
let gameRunning = false;

// Edge scrolling state
let mouseOverCanvas = false;
let lastMouseX = 0;
let lastMouseY = 0;
const EDGE_SCROLL_ZONE = 16;
let edgeScrollInterval: number | null = null;

// Touch input state
let touchStartX = 0;
let touchStartY = 0;
let touchStartViewportX = 0;
let touchStartViewportY = 0;
let isTouchDragging = false;

// Movement system state - cached reachable positions for selected unit
let cachedReachablePositions: Map<string, ReachablePosition> = new Map();

// Path preview state - tracks which tile the cursor is hovering over
let hoveredPathKey: string | null = null;

// Load a single tile image
async function loadTile(index: number): Promise<HTMLImageElement> {
  return new Promise((resolve, reject) => {
    const img = new Image();
    img.onload = () => resolve(img);
    img.onerror = reject;
    img.src = `./tiles/tile_${index.toString().padStart(2, '0')}.png`;
  });
}

// Load all tile images
async function loadAllTiles(): Promise<void> {
  const promises: Promise<void>[] = [];

  for (let i = 0; i < 38; i++) {
    promises.push(
      loadTile(i).then(img => {
        tileImages.set(i, img);
      })
    );
  }

  await Promise.all(promises);
  console.log(`Loaded ${tileImages.size} tiles`);
}

// Get tile index from character code
function charCodeToTileIndex(charCode: number): number {
  return charCode - TILE_OFFSET;
}

// Render the map viewport
function renderMap(ctx: CanvasRenderingContext2D): void {
  // Fill background with C64 green
  ctx.fillStyle = C64_COLORS.green;
  ctx.fillRect(0, 0, VIEWPORT_WIDTH * TILE_SIZE, VIEWPORT_HEIGHT * TILE_SIZE);

  // Render visible tiles
  for (let y = 0; y < VIEWPORT_HEIGHT; y++) {
    for (let x = 0; x < VIEWPORT_WIDTH; x++) {
      const mapX = viewportX + x;
      const mapY = viewportY + y;

      // Skip out-of-bounds tiles
      if (mapX >= MAP_WIDTH || mapY >= MAP_HEIGHT) continue;

      const code = gameState.getTerrainCode({ x: mapX, y: mapY });
      const tileIndex = charCodeToTileIndex(code);
      const tileImg = tileImages.get(tileIndex);

      if (tileImg) {
        ctx.drawImage(tileImg, x * TILE_SIZE, y * TILE_SIZE);
      }
    }
  }

  // Render living units from game state
  for (const unit of gameState.units) {
    // Skip destroyed units
    if (unit.y === 255) continue;

    const screenX = unit.x - viewportX;
    const screenY = unit.y - viewportY;

    // Skip off-screen units
    if (screenX < 0 || screenX >= VIEWPORT_WIDTH) continue;
    if (screenY < 0 || screenY >= VIEWPORT_HEIGHT) continue;

    // Unit tiles start at index 22 (0x74 - 0x5E)
    const unitTileBase = 22;
    const tileIndex = unitTileBase + unit.type;
    const tileImg = tileImages.get(tileIndex);

    if (tileImg) {
      ctx.drawImage(tileImg, screenX * TILE_SIZE, screenY * TILE_SIZE);
    }
  }
}

function setMapCursor(x: number, y: number): void {
  cursorMapX = x;
  cursorMapY = y;
  cursorRenderer.setCursorPosition(x, y);
  const key = `${x},${y}`;
  hoveredPathKey = cachedReachablePositions.has(key) ? key : null;
}

// Keep the cursor, status and route preview over the same screen cell while scrolling.
function setViewport(x: number, y: number): void {
  const column = cursorMapX - viewportX;
  const row = cursorMapY - viewportY;
  viewportX = Math.max(0, Math.min(MAP_WIDTH - VIEWPORT_WIDTH, x));
  viewportY = Math.max(0, Math.min(MAP_HEIGHT - VIEWPORT_HEIGHT, y));
  setMapCursor(viewportX + column, viewportY + row);
  requestRender();
}

function handleKeyboard(e: KeyboardEvent): void {
  if (!gameRunning) return;

  switch (e.key) {
    case 'ArrowLeft': setViewport(viewportX - 1, viewportY); break;
    case 'ArrowRight': setViewport(viewportX + 1, viewportY); break;
    case 'ArrowUp': setViewport(viewportX, viewportY - 1); break;
    case 'ArrowDown': setViewport(viewportX, viewportY + 1); break;
    default: return;
  }
  e.preventDefault();
}

// Mouse hover, clicks and touch taps share one screen-to-map conversion.
function pointAt(clientX: number, clientY: number): void {
  const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
  const rect = canvas.getBoundingClientRect();
  const column = Math.floor((clientX - rect.left) * VIEWPORT_WIDTH / rect.width);
  const row = Math.floor((clientY - rect.top) * VIEWPORT_HEIGHT / rect.height);
  setMapCursor(
    viewportX + Math.max(0, Math.min(VIEWPORT_WIDTH - 1, column)),
    viewportY + Math.max(0, Math.min(VIEWPORT_HEIGHT - 1, row)),
  );
}

function handleMouseMove(e: MouseEvent): void {
  if (!gameRunning) return;
  lastMouseX = e.clientX;
  lastMouseY = e.clientY;
  pointAt(lastMouseX, lastMouseY);
  requestRender();
}

// Process click at map coordinates - shared by mouse and touch
function processClick(mapX: number, mapY: number): void {
  const target = { x: mapX, y: mapY };
  const clickedUnit = gameState.getUnitAt(target);
  const selected = gameState.selectedUnit;

  // Allow the C64 corner tiles to end a phase. A selected mover can also
  // step onto the square, in which case the unit covers its ENDE glyph.
  const key = `${mapX},${mapY}`;
  const move = selected && gameState.phase === Phase.Movement && !clickedUnit
    ? cachedReachablePositions.get(key) : undefined;
  if (!clickedUnit && !move && gameState.getTerrainAt(target) === TerrainType.End) {
    handleEndTurn();
    return;
  }

  if (gameState.phase === Phase.Fortification) {
    performTorphase(gameState, target);
  } else if (gameState.phase === Phase.Attack && selected) {
    // A second fire attempts the attack, then returns to the idle cursor.
    if (clickedUnit) {
      attackUnit(gameState, selected, clickedUnit);
    } else {
      attackStructure(gameState, selected, target);
    }
    gameState.selectedUnit = null;
  } else if (move && selected) {
    executeMovementPath(gameState, selected, move.path);
  } else {
    const selectable = clickedUnit && clickedUnit.owner === gameState.currentPlayer &&
      (gameState.phase !== Phase.Attack || canSelectAttacker(gameState, clickedUnit));
    gameState.selectedUnit = selectable && clickedUnit !== selected ? clickedUnit : null;
  }

  if (showVictoryIfWon()) return;
  refreshMovementPreview();
  requestRender();
}

function refreshMovementPreview(): void {
  const selected = gameState.selectedUnit;
  cachedReachablePositions = selected && gameState.phase === Phase.Movement
    ? getAllReachablePositions(gameState, selected) : new Map();
  hoveredPathKey = null;
}

// Handle mouse click for unit selection and actions
function handleMouseClick(e: MouseEvent): void {
  if (!gameRunning) return;

  pointAt(e.clientX, e.clientY);
  processClick(cursorMapX, cursorMapY);
}

// Handle right-click to deselect
function handleRightClick(e: MouseEvent): void {
  e.preventDefault();
  if (!gameRunning) return;

  gameState.selectedUnit = null;
  refreshMovementPreview();
  requestRender();
}

// Edge scrolling - scroll viewport when mouse is near edge
function updateEdgeScroll(): void {
  if (!gameRunning || !mouseOverCanvas) return;

  const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
  if (!canvas) return;
  const rect = canvas.getBoundingClientRect();

  const canvasX = lastMouseX - rect.left;
  const canvasY = lastMouseY - rect.top;
  if (canvasX < 0 || canvasX >= rect.width || canvasY < 0 || canvasY >= rect.height) return;

  let x = viewportX;
  let y = viewportY;
  if (canvasX < EDGE_SCROLL_ZONE && x > 0) x--;
  if (canvasX > rect.width - EDGE_SCROLL_ZONE && x < MAP_WIDTH - VIEWPORT_WIDTH) x++;
  if (canvasY < EDGE_SCROLL_ZONE && y > 0) y--;
  if (canvasY > rect.height - EDGE_SCROLL_ZONE && y < MAP_HEIGHT - VIEWPORT_HEIGHT) y++;
  if (x !== viewportX || y !== viewportY) setViewport(x, y);
}

// Touch handlers for mobile support
function handleTouchStart(e: TouchEvent): void {
  if (!gameRunning || e.touches.length !== 1) return;

  const touch = e.touches[0];
  if (!touch) return;
  touchStartX = touch.clientX;
  touchStartY = touch.clientY;
  touchStartViewportX = viewportX;
  touchStartViewportY = viewportY;
  isTouchDragging = false;
}

function handleTouchMove(e: TouchEvent): void {
  if (!gameRunning || e.touches.length !== 1) return;
  e.preventDefault(); // Prevent page scrolling

  const touch = e.touches[0];
  if (!touch) return;
  const deltaX = touchStartX - touch.clientX;
  const deltaY = touchStartY - touch.clientY;

  // If moved more than 10px, treat as drag
  if (Math.abs(deltaX) > 10 || Math.abs(deltaY) > 10) {
    isTouchDragging = true;
  }

  if (isTouchDragging) {
    const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
    if (!canvas) return;
    const rect = canvas.getBoundingClientRect();
    const scaleX = canvas.width / rect.width;
    const scaleY = canvas.height / rect.height;

    // Convert pixel drag to tile scroll
    const tileDeltaX = Math.trunc((deltaX * scaleX) / TILE_SIZE);
    const tileDeltaY = Math.trunc((deltaY * scaleY) / TILE_SIZE);

    setViewport(touchStartViewportX + tileDeltaX, touchStartViewportY + tileDeltaY);
  }
}

function handleTouchEnd(e: TouchEvent): void {
  if (!gameRunning) return;

  // Prevent browser from generating synthetic click event after touch
  e.preventDefault();

  // If was dragging, don't process as tap
  if (isTouchDragging) {
    isTouchDragging = false;
    return;
  }

  pointAt(touchStartX, touchStartY);
  processClick(cursorMapX, cursorMapY);
}

// Handle end turn
function handleEndTurn(): void {
  if (!gameRunning) return;

  advanceTurn(gameState);
  refreshMovementPreview();

  if (showVictoryIfWon()) return;
  gameChrome.update(gameState);
  requestRender();
}

function showVictoryIfWon(): boolean {
  const result = checkVictory(gameState);
  if (!result) return false;
  gameRunning = false;
  victoryScreen.show(result.winner, result.condition);
  return true;
}

// Start a new game
function startGame(): void {
  // Reset game state
  gameState = new GameState();
  viewportX = 0;
  viewportY = 0;

  // Clear movement cache
  cachedReachablePositions.clear();
  hoveredPathKey = null;

  // $1C35 starts over Eldoin's commander at map (19,12).
  setMapCursor(19, 12);
  gameChrome.update(gameState);

  // Show game screen
  showScreen('game');
  gameRunning = true;

  // Initial render
  requestRender();
}

// Combine rapid cursor and scroll updates into one draw per animation frame.
let renderPending = false;
function requestRender(): void {
  if (renderPending) return;
  renderPending = true;
  requestAnimationFrame(() => {
    renderPending = false;
    if (gameRunning) render();
  });
}

function render(): void {
  const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
  if (!canvas) return;

  const ctx = canvas.getContext('2d');
  if (!ctx) return;

  // Disable image smoothing for crisp pixels
  ctx.imageSmoothingEnabled = false;

  // Update pulse animation
  cursorRenderer.updatePulse(performance.now());

  // Render map
  renderMap(ctx);

  // Render valid targets BEFORE cursor
  if (gameState.selectedUnit && gameState.isUnitAlive(gameState.selectedUnit)) {
    if (gameState.phase === Phase.Movement) {
      // Movement targets - show ALL reachable positions (green)
      const allReachable = Array.from(cachedReachablePositions.values()).map(r => r.coord);
      cursorRenderer.renderMoveTargets(ctx, allReachable, viewportX, viewportY);

      // Path preview if hovering over a reachable tile
      if (hoveredPathKey) {
        const hoveredReachable = cachedReachablePositions.get(hoveredPathKey);
        if (hoveredReachable) {
          cursorRenderer.renderPathPreview(ctx, hoveredReachable.path, viewportX, viewportY);
        }
      }
    }

    // Attack range in attack phase (red)
    if (gameState.phase === Phase.Attack) {
      cursorRenderer.renderAttackRange(ctx, gameState, viewportX, viewportY);
    }
  }

  // Fortification targets in torphase (purple)
  if (gameState.phase === Phase.Fortification) {
    const torphaseTargets = getValidTorphasePositions(gameState);
    cursorRenderer.renderTorphaseTargets(ctx, torphaseTargets, viewportX, viewportY);
  }

  // Render cursor
  cursorRenderer.render(ctx, gameState, viewportX, viewportY);

  // Update UI
  statusBar.update(gameState, cursorMapX, cursorMapY);
}

// Initialize the game
async function init(): Promise<void> {
  console.log('Weltendaemmerung - Web Port');
  console.log(`Map size: ${MAP_WIDTH}x${MAP_HEIGHT}`);

  // Get root element for screen injection
  const root = document.getElementById('app-root') || document.body;

  // Make start and test input available only after the tiles are ready.
  await loadAllTiles();

  // Initialize UI components (inject templates)
  titleScreen.init(root);
  gameChrome.init(root);
  victoryScreen.init(root);
  statusBar.init();

  // Initialize screen state
  initScreens();

  // Set up callbacks
  titleScreen.onStart(() => startGame());
  victoryScreen.onPlayAgain(() => {
    showScreen('title');
  });
  gameChrome.onEndTurn(() => handleEndTurn());

  // Setup input handlers
  document.addEventListener('keydown', handleKeyboard);

  const canvas = document.getElementById('game-canvas') as HTMLCanvasElement;
  if (canvas) {
    // Mouse events
    canvas.addEventListener('mousemove', handleMouseMove);
    canvas.addEventListener('click', handleMouseClick);
    canvas.addEventListener('contextmenu', handleRightClick);

    // Edge scrolling
    canvas.addEventListener('mouseenter', (e) => {
      // The title can disappear under a stationary mouse. This event may
      // arrive without a mousemove, so start scrolling from the actual pointer.
      lastMouseX = e.clientX;
      lastMouseY = e.clientY;
      mouseOverCanvas = true;
      edgeScrollInterval = window.setInterval(updateEdgeScroll, 100);
    });
    canvas.addEventListener('mouseleave', () => {
      mouseOverCanvas = false;
      if (edgeScrollInterval) {
        clearInterval(edgeScrollInterval);
        edgeScrollInterval = null;
      }
    });

    // Touch events for mobile
    canvas.addEventListener('touchstart', handleTouchStart, { passive: false });
    canvas.addEventListener('touchmove', handleTouchMove, { passive: false });
    canvas.addEventListener('touchend', handleTouchEnd, { passive: false });
  }

  console.log('Ready! Click START GAME to begin.');
}

// Start the game
init().catch(console.error);
