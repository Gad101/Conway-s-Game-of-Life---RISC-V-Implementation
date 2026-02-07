# Conway's Game of Life - RISC-V Implementation

## Overview
This is a RISC-V assembly implementation of Conway's Game of Life for the RARS simulator. The simulation runs on a 128x128 grid with visual output through the bitmap display.

## Setup Instructions

### 1. Load the Program
- Open RARS simulator
- Load the `game_of_life.asm` file
- Assemble the code (F3 or Run → Assemble)

### 2. Configure Bitmap Display
Go to **Tools → Bitmap Display** and set:
- Unit Width in Pixels: 4
- Unit Height in Pixels: 4
- Display Width in Pixels: 512
- Display Height in Pixels: 512
- Base address for display: **0x10040000** (heap)

Click **Connect to Program**

### 3. Configure Digital Lab Sim
Go to **Tools → Digital Lab Sim**

Click **Connect to Program**

### 4. Run the Program
- Click the green play button or press F5
- The console will prompt you to select a pattern
- Click one of the first four buttons (0-3) in the Digital Lab Sim
- The simulation will start automatically

## Pattern Selection
Press these buttons on the Digital Lab Sim hex keyboard:

| Button | Pattern | Description |
|--------|---------|-------------|
| 0 | Glider | Small pattern that moves diagonally across the grid |
| 1 | Blinker | Simple oscillator that alternates between horizontal and vertical |
| 2 | R-pentomino | Chaotic pattern that evolves for over 1000 generations |
| 3 | Gosper glider gun | Periodic pattern that continuously produces gliders every 30 generations |

## How It Works
The program uses two memory buffers to store the current and next generation states. Each generation:
1. Reads from the current buffer
2. Applies Game of Life rules to calculate next state
3. Writes results to the next buffer
4. Swaps the buffers
5. Updates the display

### Game Rules
- **Survival**: Live cells with 2 or 3 neighbors stay alive
- **Death**: Live cells with <2 or >3 neighbors die
- **Birth**: Dead cells with exactly 3 neighbors become alive

## Visual Display
- **Black pixels**: Dead cells
- **Green pixels**: Live cells

The simulation runs continuously at approximately 20 generations per second.

## Implementation Details

### Memory Layout
- Two 16KB buffers (128x128 bytes each) for double buffering
- Bitmap display uses 4 bytes per pixel (64KB total)
- Patterns stored as coordinate pairs in data section

### Performance
The main bottleneck is the neighbor counting logic. For each cell, we:
- Calculate wrapped coordinates for 8 neighbors
- Load each neighbor's state
- Sum the values
- Apply rules and store result

Total operations per generation: ~1.3 million (128 × 128 × ~80 instructions)

### Why These Patterns?
**Glider**: Classic pattern, good for testing edge wrapping and diagonal movement

**Blinker**: Simplest oscillator, easy to verify correct rule implementation

**R-pentomino**: Tests long-term stability and complex interactions

**LWSS**: More complex spaceship, verifies proper state transitions

## Bug Fixes

### Critical Bug: Grid Contamination When Loading New Patterns

**The Problem:**
When switching between patterns during runtime, the grid buffers were not being properly reset, causing data from previous simulations to contaminate new patterns.

**Root Causes:**
1. **Missing Grid Clear**: The `clear_grids` function was only called once at program startup, never when loading a new pattern
2. **Buffer Pointer Confusion**: After each generation, `s0` (grid_cur) and `s1` (grid_next) were swapped in the main loop. When loading a new pattern, `seed_loader` always wrote to `s0`, but this register might now be pointing to what was originally `grid_next`, leaving old data in the other buffer
3. **No Pointer Reset**: The grid pointer swap was never reversed, so subsequent pattern loads would write to the wrong buffer

**The Fix:**
Each `load_seedX` function now performs three critical steps before loading:
1. **Reset Pointers**: Restores `s0` and `s1` to their original addresses (`grid_cur` and `grid_next`)
2. **Clear Both Buffers**: Calls `clear_grids` to zero out all data in both buffers
3. **Load Pattern**: Loads the selected pattern into a clean slate

This ensures every pattern starts fresh with properly initialized buffers, regardless of how many times patterns are switched during a session.

## Known Issues
- No pause/resume functionality yet
- Speed is fixed (no user control)
- Patterns are hardcoded (no custom input)

## Files
- `game_of_life.asm` - Main assembly source code
- `README.md` - This file

## Testing Notes
All four patterns were tested and verified:
- Glider moves correctly with wrapping at edges
- Blinker oscillates with period 2
- R-pentomino exhibits expected chaotic behavior
- LWSS travels horizontally as expected

Pattern switching tested extensively to verify grid contamination bug fix.

