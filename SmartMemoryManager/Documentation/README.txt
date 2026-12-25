================================================================================
SMART MEMORY MANAGER - 8086 OPERATING SYSTEM SIMULATOR
================================================================================
Academic Project: Operating Systems & Microprocessors (COA)
Target Environment: Intel 8086 CPU, EMU8086 v4.08, DOS 8086 Real Mode
Source File: SMART_MEMORY.ASM (Refactored & Optimized, 2,526 lines, 80x25 GUI)
Backup Files: Backup/SMART_MEMORY_PRE_REFACTOR.ASM, Backup/SMART_MEMORY_PHASE1.ASM
================================================================================

1. PROJECT OVERVIEW
-------------------
The Smart Memory Manager is a comprehensive, interactive 8086 Assembly Language
simulator that demonstrates how an Operating System manages physical and virtual
memory in real time. It features:
  - 1024 KB variable-partition dynamic memory management
  - Three distinct dynamic allocation algorithms: First Fit, Best Fit, Worst Fit
  - Process deallocation with iterative adjacent free block coalescing
  - Dynamic 80x25 physical memory map visualization
  - External fragmentation detection with interactive request diagnostic
  - Real memory compaction engine that dynamically relocates active processes
  - Virtual memory page replacement simulator (FIFO, LRU, Optimal Belady's Min)
  - Side-by-side comparative benchmark matrix
  - System performance analytics with 40-character ASCII RAM utilization gauge
  - Rule-based expert memory advisor with 4 dynamic heuristic rules
  - Guided demonstration walkthrough mode for faculty presentation
  - Full keyboard navigation, backspace support, and ESC key cancellation

2. SYSTEM ARCHITECTURE & MEMORY MODEL
--------------------------------------
  - Memory Model       : .MODEL SMALL (.STACK 400H)
  - Address Space      : Simulated 1024 KB Physical RAM (Offsets 0000 to 1023)
  - Max Partitions     : 16 concurrent block partitions in table
  - Max Active Procs   : 10 concurrent active processes (P1 through P10)
  - Data Structures    : Parallel 16-bit and 8-bit arrays:
      * BLOCK_START    : Starting address in KB (DW 16 DUP(0))
      * BLOCK_SIZE     : Partition size in KB (DW 16 DUP(0))
      * BLOCK_PID      : Process ID (DB 16 DUP(0))
      * BLOCK_STATUS   : 0 = FREE, 1 = ALLOCATED (DB 16 DUP(0))
  - Invariant Principle: Sum of all BLOCK_SIZE entries ALWAYS equals 1024 KB.
                         USED_MEMORY + FREE_MEMORY = 1024 KB at all times.

3. HOW TO ASSEMBLE AND RUN
--------------------------
Method A: Inside EMU8086 (Recommended)
  1. Open EMU8086.
  2. Click 'Open' and select 'SMART_MEMORY.ASM'.
  3. Click 'Compile' or 'Emulate' (F5).
  4. In the emulator window, click 'Run'.
  5. The interactive 80x25 Cyan/White on Blue dashboard appears immediately.

Method B: Using Automated Python Test Harness
  1. Run: python test_build.py
  2. Verifies automated compilation in EMU8086 batch mode. Output shows 0 errors.

Method C: Running Automated Algorithmic Verification Suite
  1. Run: python run_tests.py
  2. Executes all 18 academic OS test scenarios, reporting PASS/FAIL status.

Method D: Modern Web Dashboard (Optional Companion)
  1. Open 'index.html' in any modern web browser (Edge, Chrome, Firefox).
  2. Zero external dependencies, pure standalone HTML5/CSS3/JavaScript.

4. KEYBOARD SHORTCUTS & NAVIGATION
----------------------------------
  - [01] - [10] : Select Menu Category (type digits and press ENTER)
  - [00]        : Exit program to DOS (requires Y/N confirmation)
  - [ESC]       : Cancel operation / Return safely to Main Menu
  - [BACKSPACE] : Edit typed digits during numeric input prompts
  - [Y / N]     : Respond to confirmation prompts (case-insensitive)
================================================================================

