# Conway's Game of Life (RISC-V) for RARS
# 128x128 grid, double buffer, hex-key selection of 4 seeds
#
# Usage:
#  - Assemble in RARS
#  - Tools -> Bitmap Display -> Connect to MIPS, Base: 0x10040000 (heap), Width=128, Height=128, Unit Width/Height=1, Display Width/Height=512
#  - Tools -> Digital Lab Sim -> Connect to MIPS (for hex keyboard)
#  - Run the program and press buttons 0-3 on the hex keyboard to select a pattern
#
.data
newline_str: .string "\nGeneration: "
.align 4

# Display configuration
.eqv DISP_BASE   0x10040000  # Bitmap display base (heap)
.eqv COLOR_DEAD  0x00000000  # Black
.eqv COLOR_LIVE  0x0000FF00  # Green
.eqv GRID_SIZE   16384       # 128*128 bytes
.eqv WIDTH       128
.eqv HEIGHT      128

# MMIO for Digital Lab Sim Hex Keyboard
.eqv HEX_KEY_ROW    0xffff0012
.eqv HEX_KEY_COL    0xffff0014

# --- Buffers (2 x 128*128 bytes) ---
grid_cur:      .space 16384        # Current generation
grid_next:     .space 16384        # Next generation

# --- Seeds: store as (count, r,c pairs) ---
# Seed 0: Glider (small moving pattern)
seed0_count:   .word 5
seed0_coords:
    .half 1,2
    .half 2,3
    .half 3,1
    .half 3,2
    .half 3,3

# Seed 1: Blinker (oscillator) - centered
seed1_count:   .word 3
seed1_coords:
    .half 64,63
    .half 64,64
    .half 64,65

# Seed 2: R-pentomino (chaotic)
seed2_count:   .word 5
seed2_coords:
    .half 62,65
    .half 63,63
    .half 63,64
    .half 64,64
    .half 64,65

# Seed 3: Gosper glider gun
seed3_count:   .word 36
seed3_coords:
    .half 53,49
    .half 53,50
    .half 54,49
    .half 54,50

    .half 51,61
    .half 51,62
    .half 52,60
    .half 52,64
    .half 53,59
    .half 53,65
    .half 54,59
    .half 54,63
    .half 54,65
    .half 54,66
    .half 55,59
    .half 55,65
    .half 56,60
    .half 56,64
    .half 57,61
    .half 57,62

    .half 49,73
    .half 50,71
    .half 50,73
    .half 51,69
    .half 51,70
    .half 52,69
    .half 52,70
    .half 53,69
    .half 53,70
    .half 54,71
    .half 54,73
    .half 55,73

    .half 51,83
    .half 51,84
    .half 52,83
    .half 52,84
	

# Messages
msg_prompt:    .string "Select Pattern (0-3) on HEX KEYPAD to Start...\n"

.text
.globl main

main:
    # Initialize pointers
    la  s0, grid_cur       # s0 = base current grid
    la  s1, grid_next      # s1 = base next grid

    # Clear both buffers
    jal ra, clear_grids

    # Print prompt
    li  a7, 4
    la  a0, msg_prompt
    ecall

    # Wait for pattern selection from hex keyboard
wait_for_pattern:
    li  t0, HEX_KEY_ROW
    li  t1, 0x01           # Activate row 1
    sb  t1, 0(t0)
    
    li  t2, HEX_KEY_COL
    lbu t3, 0(t2)          # Read column
    
    beqz t3, wait_for_pattern  # No key pressed, keep waiting
    
    # Debounce delay
    li  a0, 200
    li  a7, 32
    ecall
    
    # Re-read after debounce
    lbu t3, 0(t2)
    beqz t3, wait_for_pattern  # Button released, try again
    
    # Check buttons
    andi t4, t3, 0x10
    bnez t4, load_seed0
    andi t4, t3, 0x20
    bnez t4, load_seed1
    andi t4, t3, 0x40
    bnez t4, load_seed2
    andi t4, t3, 0x80
    bnez t4, load_seed3
    
    j   wait_for_pattern

# --- Seed loaders ---
load_seed0:
    la  t0, seed0_count
    lw  t1, 0(t0)
    la  t2, seed0_coords
    jal ra, seed_loader
    j   start_simulation

load_seed1:
    la  t0, seed1_count
    lw  t1, 0(t0)
    la  t2, seed1_coords
    jal ra, seed_loader
    j   start_simulation

load_seed2:
    la  t0, seed2_count
    lw  t1, 0(t0)
    la  t2, seed2_coords
    jal ra, seed_loader
    j   start_simulation

load_seed3:
    la  t0, seed3_count
    lw  t1, 0(t0)
    la  t2, seed3_coords
    jal ra, seed_loader
    j   start_simulation

# seed_loader
seed_loader:
    addi sp, sp, -4
    sw   ra, 0(sp)
seed_loader_loop:
    beqz t1, seed_loader_done
    lh  t3, 0(t2)
    lh  t4, 2(t2)
    slli t5, t3, 7
    add  t5, t5, t4
    add  t6, s0, t5
    li   t3, 1
    sb   t3, 0(t6)
    addi t2, t2, 4
    addi t1, t1, -1
    j    seed_loader_loop
seed_loader_done:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret

# --- Start simulation ---
start_simulation:
    li   s9, 1            # generation counter
    jal ra, draw_grid

# --- Main simulation loop ---
main_loop:
    # Print generation header
    li   a7, 4
    la   a0, newline_str
    ecall
    li   a7, 1
    mv   a0, s9
    ecall

    li  s2, 0              # current row

row_loop:
    li  t0, HEIGHT
    bge s2, t0, generation_done
    li  s3, 0              # current col
    addi t0, s2, -1
    andi t0, t0, 127
    addi t1, s2, 1
    andi t1, t1, 127

col_loop:
    li  t2, WIDTH
    bge s3, t2, next_row
    addi t2, s3, -1
    andi t2, t2, 127
    addi t3, s3, 1
    andi t3, t3, 127

    slli t4, t0, 7
    add  t4, t4, t2
    add  t4, s0, t4
    lbu  a0, 0(t4)
    slli t4, t0, 7
    add  t4, t4, s3
    add  t4, s0, t4
    lbu  a1, 0(t4)
    slli t4, t0, 7
    add  t4, t4, t3
    add  t4, s0, t4
    lbu  a2, 0(t4)
    slli t4, s2, 7
    add  t4, t4, t2
    add  t4, s0, t4
    lbu  a3, 0(t4)
    slli t4, s2, 7
    add  t4, t4, t3
    add  t4, s0, t4
    lbu  a4, 0(t4)
    slli t4, t1, 7
    add  t4, t4, t2
    add  t4, s0, t4
    lbu  a5, 0(t4)
    slli t4, t1, 7
    add  t4, t4, s3
    add  t4, s0, t4
    lbu  a6, 0(t4)
    slli t4, t1, 7
    add  t4, t4, t3
    add  t4, s0, t4
    lbu  a7, 0(t4)

    add  s5, a0, a1
    add  s5, s5, a2
    add  s5, s5, a3
    add  s5, s5, a4
    add  s5, s5, a5
    add  s5, s5, a6
    add  s5, s5, a7

    slli t4, s2, 7
    add  t4, t4, s3
    add  t4, s0, t4
    lbu  s6, 0(t4)

    li   s7, 0
    beqz s6, check_birth
    li   t4, 2
    beq  s5, t4, set_alive
    li   t4, 3
    beq  s5, t4, set_alive
    j    store_next_state

check_birth:
    li   t4, 3
    bne  s5, t4, store_next_state
set_alive:
    li   s7, 1
store_next_state:
    slli t4, s2, 7
    add  t4, t4, s3
    add  t4, s1, t4
    sb   s7, 0(t4)
    addi s3, s3, 1
    j    col_loop

next_row:
    addi s2, s2, 1
    j    row_loop

generation_done:
    mv   t0, s0
    mv   s0, s1
    mv   s1, t0
    jal  ra, draw_grid
    li   a7, 32
    li   a0, 50
    ecall
    addi s9, s9, 1
    j    main_loop

# --- draw_grid ---
draw_grid:
    addi sp, sp, -8
    sw   ra, 0(sp)
    sw   s8, 4(sp)
    li   s8, 0
    li   t0, DISP_BASE

draw_loop:
    li   t1, GRID_SIZE
    bge  s8, t1, draw_done
    add  t2, s0, s8
    lbu  t3, 0(t2)
    beqz t3, use_dead_color
    li   t4, COLOR_LIVE
    j    write_pixel
use_dead_color:
    li   t4, COLOR_DEAD
write_pixel:
    slli t5, s8, 2
    add  t5, t0, t5
    sw   t4, 0(t5)
    addi s8, s8, 1
    j    draw_loop
draw_done:
    lw   s8, 4(sp)
    lw   ra, 0(sp)
    addi sp, sp, 8
    ret

# --- clear_grids ---
clear_grids:
    addi sp, sp, -4
    sw   ra, 0(sp)
    li   t0, 0
    li   t1, GRID_SIZE
clear_cur_loop:
    bge  t0, t1, clear_next_grid
    add  t2, s0, t0
    sb   zero, 0(t2)
    addi t0, t0, 1
    j    clear_cur_loop
clear_next_grid:
    li   t0, 0
clear_next_loop:
    bge  t0, t1, clear_done
    add  t2, s1, t0
    sb   zero, 0(t2)
    addi t0, t0, 1
    j    clear_next_loop
clear_done:
    lw   ra, 0(sp)
    addi sp, sp, 4
    ret
# End of program
