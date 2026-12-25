; =============================================================================
; SMART MEMORY MANAGER - 8086 OPERATING SYSTEM SIMULATOR (REFACTORED & OPTIMIZED)
; Academic Project: Operating Systems & Computer Organization and Architecture
; Target Environment: EMU8086 / DOS 8086 Real Mode (.MODEL SMALL)
; Memory Architecture: 1024 KB Variable-Partition Dynamic Allocation
; Page Replacement Algorithms: FIFO, LRU, Optimal (Belady's Min)
; Interface: Standard 80x25 Text-Mode GUI (Cyan / White on Dark Blue Theme)
; =============================================================================

.MODEL SMALL
.STACK 400H

; =============================================================================
; DATA SEGMENT
; =============================================================================
.DATA

    ; -------------------------------------------------------------------------
    ; GLOBAL MEMORY STATE & CONFIGURATION
    ; -------------------------------------------------------------------------
    TOTAL_MEMORY        DW 1024         ; Total simulated physical RAM (KB)
    USED_MEMORY         DW 0            ; Currently allocated memory (KB)
    FREE_MEMORY         DW 1024         ; Available free memory (KB)
    NUM_PROCESSES       DW 0            ; Active allocated processes (0..10)
    NUM_BLOCKS          DW 1            ; Partitions in block table (1..16)
    UTILIZATION_PCT     DW 0            ; Memory utilization percentage (0..100)

    MAX_BLOCKS          EQU 16          ; Maximum block partitions supported
    MAX_PROCESSES       EQU 10          ; Maximum concurrent active processes

    ; -------------------------------------------------------------------------
    ; PARALLEL MEMORY PARTITION TABLES
    ; -------------------------------------------------------------------------
    BLOCK_START         DW 16 DUP(0)    ; Starting address of partition (KB)
    BLOCK_SIZE          DW 16 DUP(0)    ; Partition size (KB)
    BLOCK_PID           DB 16 DUP(0)    ; Process ID (1..10, 0 = FREE)
    BLOCK_STATUS        DB 16 DUP(0)    ; 0 = FREE, 1 = ALLOCATED (USED)

    ; Compaction staging buffers
    TEMP_PID            DB 16 DUP(0)
    TEMP_SIZE           DW 16 DUP(0)

    ; -------------------------------------------------------------------------
    ; DYNAMIC STATISTICS & ALLOCATION WORK VARIABLES
    ; -------------------------------------------------------------------------
    LARGEST_FREE        DW 1024         ; Size of largest free block (KB)
    SMALLEST_FREE       DW 1024         ; Size of smallest free block (KB)
    FREE_BLOCK_COUNT    DW 1            ; Number of free partition fragments
    LARGEST_FREE_BEFORE DW 1024         ; Largest free before compaction

    REQ_PID             DB 0            ; Target process ID for operation
    REQ_SIZE            DW 0            ; Requested allocation size (KB)
    REQ_ALGO            DB 1            ; 1 = First Fit, 2 = Best Fit, 3 = Worst Fit
    CHOSEN_BLOCK        DW 0FFFFH       ; Selected block index (0FFFFH = none)
    ALLOC_START_ADDR    DW 0            ; Allocated partition base address

    ; -------------------------------------------------------------------------
    ; VIRTUAL MEMORY & PAGE REPLACEMENT STATE
    ; -------------------------------------------------------------------------
    MAX_REFS            EQU 20          ; Total references in evaluation string
    PAGE_REF_LEN        DW 20
    PAGE_REFS           DB 7, 0, 1, 2, 0, 3, 0, 4, 2, 3, 0, 3, 2, 1, 2, 0, 1, 7, 0, 1

    NUM_FRAMES          DW 3            ; Resident physical frames (default 3)
    MAX_FRAMES          EQU 4
    FRAMES              DB 4 DUP(0FFH)  ; 0FFH indicates empty frame
    FRAME_LOAD_TIME     DB 4 DUP(0)     ; Arrival step for FIFO
    FRAME_LAST_USED     DB 4 DUP(0)     ; Last access step for LRU
    FIFO_PTR            DW 0            ; Cyclic pointer for FIFO
    CURRENT_PAGE        DB 0            ; Current requested page in simulation

    HITS                DW 0            ; Page hits count
    FAULTS              DW 0            ; Page faults count
    HIT_RATIO           DW 0            ; (Hits * 100) / Refs (%)
    FAULT_RATIO         DW 0            ; (Faults * 100) / Refs (%)

    ; Benchmark comparative storage
    FIFO_HITS           DW 0
    FIFO_FAULTS         DW 0
    FIFO_HR             DW 0
    FIFO_FR             DW 0

    LRU_HITS            DW 0
    LRU_FAULTS          DW 0
    LRU_HR              DW 0
    LRU_FR              DW 0

    OPT_HITS            DW 0
    OPT_FAULTS          DW 0
    OPT_HR              DW 0
    OPT_FR              DW 0

    BENCHMARK_RUN       DB 0            ; Flag: 1 if benchmark has executed
    PAGE_SILENT         DB 0            ; Flag: 1 to suppress step trace output
    CURRENT_ALGO        DB 1            ; 1 = FIFO, 2 = LRU, 3 = Optimal

    ; -------------------------------------------------------------------------
    ; UI STATE & KEYBOARD VARIABLES
    ; -------------------------------------------------------------------------
    INPUT_VAL           DW 0
    CANCEL_FLAG         DB 0            ; 1 if ESC was pressed
    MENU_CHOICE         DB 0

    ; -------------------------------------------------------------------------
    ; TEXT STRINGS & INTERFACE BANNERS
    ; -------------------------------------------------------------------------
    STR_CRLF            DB 13, 10, '$'
    STR_BORDER_LINE     DB '+=============================================================================+', 13, 10, '$'
    STR_DIVIDER_LINE    DB '|-----------------------------------------------------------------------------|', 13, 10, '$'
    
    STR_TITLE_BANNER    DB '|             SMART MEMORY MANAGER - 8086 OPERATING SYSTEM SIMULATOR          |', 13, 10, '$'
    
    STR_DASH_L1         DB '| TOTAL: 1024 KB  | USED: $'
    STR_DASH_L1_FREE    DB ' KB  | FREE: $'
    STR_DASH_L1_UTIL    DB ' KB  | UTIL: $'
    STR_DASH_L1_PROC    DB '% | PROCS: $'
    STR_DASH_L1_MAX     DB '/10 |', 13, 10, '$'

    STR_DASH_L2         DB '| FREE BLOCKS: $'
    STR_DASH_L2_LRG     DB ' | LARGEST FREE: $'
    STR_DASH_L2_SML     DB ' KB | SMALLEST FREE: $'
    STR_DASH_L2_END     DB ' KB |', 13, 10, '$'

    STR_DASH_BAR_PRE    DB '| RAM MAP: [$'
    STR_DASH_BAR_POST   DB ' ]|', 13, 10, '$'

    ; Main Menu (Balanced 2-Column Layout, 80x25 Compliant)
    STR_MENU_HDR        DB '|                                 MAIN MENU                                   |', 13, 10, '$'
    STR_MENU_COLS       DB '|  01. Initialize Memory Pool          06. Memory Compaction Engine           |', 13, 10
                        DB '|  02. Memory Allocation (FF/BF/WF)    07. Page Replacement Simulator         |', 13, 10
                        DB '|  03. Process Deallocation            08. System Performance Analytics       |', 13, 10
                        DB '|  04. Display Memory Map Table        09. Smart Memory Advisor & Rules       |', 13, 10
                        DB '|  05. Fragmentation Diagnostics       10. Guided Demonstration Walkthrough   |', 13, 10
                        DB '|                                      00. Exit Program                       |', 13, 10, '$'

    STR_MAIN_PROMPT     DB '  Select Option (00-10 or ESC): $'
    STR_FOOTER_HELP     DB '  [ESC] Exit / Back   [ENTER] Confirm selection$'

    STR_PRESS_KEY       DB 13, 10, ' Press any key to continue...$'
    STR_CONFIRM_EXIT    DB 13, 10, ' Are you sure you want to exit to DOS? (Y/N): $'
    STR_GOODBYE         DB 13, 10, ' Thank you for using Smart Memory Manager! Returning to DOS...', 13, 10, '$'
    STR_INVALID_CHOICE  DB 13, 10, ' [ERROR] Invalid selection! Please enter a valid menu option.$'
    STR_OP_CANCELLED    DB 13, 10, ' [INFO] Operation cancelled by user.$'

    ; Module 01: Initialization
    STR_INIT_TITLE      DB '|                        MODULE 01: MEMORY INITIALIZATION                     |', 13, 10, '$'
    STR_INIT_WARN       DB 13, 10, ' [WARNING] Active processes exist! Resetting will clear all allocations.'
                        DB 13, 10, ' Proceed with memory reset to 1024 KB free? (Y/N): $'
    STR_INIT_CONFIRM    DB 13, 10, ' Reset memory pool to initial 1024 KB free state? (Y/N): $'
    STR_INIT_SUCCESS    DB 13, 10, ' [SUCCESS] Memory pool initialized: 1024 KB free contiguous space.$'

    ; Module 02: Allocation
    STR_ALLOC_TITLE     DB '|                         MODULE 02: MEMORY ALLOCATION                        |', 13, 10, '$'
    STR_ALLOC_MENU      DB '  Select Allocation Algorithm:', 13, 10
                        DB '    1. First Fit  (Allocates first suitable partition)', 13, 10
                        DB '    2. Best Fit   (Minimizes leftover fragment size)', 13, 10
                        DB '    3. Worst Fit  (Allocates largest available partition)', 13, 10
                        DB '    4. View Allocation Algorithm Theory Guide', 13, 10
                        DB '    0. Return to Main Menu', 13, 10, 13, 10
                        DB '  Enter Choice (0-4): $'
    
    STR_PROMPT_PID      DB '  Enter Process ID (1 to 10): $'
    STR_PROMPT_SIZE     DB '  Enter Memory Request Size in KB (1 to 1024): $'
    
    STR_ERR_PID_RANGE   DB 13, 10, ' [ERROR] Process ID must be an integer between 1 and 10!$'
    STR_ERR_PID_EXISTS  DB 13, 10, ' [ERROR] Process ID is already allocated in memory!$'
    STR_ERR_SIZE_RANGE  DB 13, 10, ' [ERROR] Memory size must be between 1 and 1024 KB!$'
    STR_ERR_MAX_PROC    DB 13, 10, ' [ERROR] Maximum process capacity (10) reached! Deallocate first.$'
    STR_ERR_TABLE_FULL  DB 13, 10, ' [ERROR] Block table partition capacity (16) reached!$'
    STR_ERR_NO_MEM      DB 13, 10, ' [ERROR] Insufficient memory! Total free memory is smaller than request.$'
    STR_ERR_EXT_FRAG    DB 13, 10, ' [ERROR] External Fragmentation! Total free RAM is sufficient, but no'
                        DB 13, 10, '         single contiguous block is large enough. Run Compaction!$'

    STR_RECEIPT_HDR     DB 13, 10, ' +------------------- ALLOCATION RECEIPT --------------------+'
                        DB 13, 10, ' | STATUS           : SUCCESSFUL ALLOCATION                  |'
                        DB 13, 10, ' | PROCESS ID       : P$'
    STR_REC_SIZE        DB ' | ALLOCATED SIZE   : $'
    STR_REC_START       DB ' KB'
                        DB 13, 10, ' | BASE ADDRESS     : $'
    STR_REC_END         DB ' KB'
                        DB 13, 10, ' | BOUNDARY END     : $'
    STR_REC_ALGO        DB ' KB'
                        DB 13, 10, ' | ALGORITHM USED   : $'
    STR_REC_FREE        DB 13, 10, ' | REMAINING FREE   : $'
    STR_REC_FOOTER      DB ' KB'
                        DB 13, 10, ' +-----------------------------------------------------------+$'

    STR_FF_NAME         DB 'FIRST FIT$'
    STR_BF_NAME         DB 'BEST FIT$'
    STR_WF_NAME         DB 'WORST FIT$'

    ; Module 03: Deallocation
    STR_DEALLOC_TITLE   DB '|                        MODULE 03: PROCESS DEALLOCATION                      |', 13, 10, '$'
    STR_DEALLOC_PROMPT  DB '  Enter Process ID to Deallocate (1-10): $'
    STR_DEALLOC_NOT_FND DB 13, 10, ' [ERROR] Process ID not found or currently not allocated!$'
    STR_DEALLOC_SUCCESS DB 13, 10, ' [SUCCESS] Process successfully deallocated and memory released.'
                        DB 13, 10, '           Adjacent free partitions coalesced into contiguous space.$'

    ; Module 04: Memory Map Table
    STR_MAP_TITLE       DB '|                         MODULE 04: PHYSICAL MEMORY MAP                      |', 13, 10, '$'
    STR_MAP_TABLE_HDR   DB ' +-----+------------+------------+-----------+---------+------------+', 13, 10
                        DB ' | BLK | START ADDR |  END ADDR  | SIZE (KB) | PROCESS |   STATUS   |', 13, 10
                        DB ' +-----+------------+------------+-----------+---------+------------+', 13, 10, '$'
    STR_MAP_DIV         DB ' +-----+------------+------------+-----------+---------+------------+', 13, 10, '$'
    STR_MAP_ROW_PRE     DB ' |  $'
    STR_MAP_COL_SEP     DB '  |    $'
    STR_MAP_USED_TEXT   DB 'USED     |$'
    STR_MAP_FREE_TEXT   DB 'FREE     |$'

    ; Module 05: Fragmentation
    STR_FRAG_TITLE      DB '|                     MODULE 05: FRAGMENTATION DIAGNOSTICS                    |', 13, 10, '$'
    STR_FRAG_REPORT_HDR DB ' --- PHYSICAL MEMORY FRAGMENTATION REPORT ---', 13, 10, '$'
    STR_FRAG_L1         DB '  * Total Simulated RAM     : 1024 KB', 13, 10
                        DB '  * Currently Used Memory   : $'
    STR_FRAG_L2         DB ' KB', 13, 10, '  * Available Free Memory   : $'
    STR_FRAG_L3         DB ' KB', 13, 10, '  * Free Block Count        : $'
    STR_FRAG_L4         DB 13, 10, '  * Largest Free Partition  : $'
    STR_FRAG_L5         DB ' KB', 13, 10, '  * Smallest Free Partition : $'
    STR_FRAG_L6         DB ' KB', 13, 10, 13, 10, '$'

    STR_EXT_FRAG_WARN   DB '  [STATUS] WARNING: Multiple free partitions detected!'
                        DB 13, 10, '           External fragmentation exists. Memory Compaction recommended.', 13, 10, '$'
    STR_EXT_FRAG_OK     DB '  [STATUS] OPTIMAL: Free memory is 100% contiguous. Zero fragmentation.', 13, 10, '$'
    STR_FRAG_PROMPT     DB 13, 10, '  Enter a test request size in KB to diagnose (or 0 to cancel): $'
    STR_FRAG_RES_FIT    DB 13, 10, '  -> [SATISFIABLE] Request fits comfortably into the largest block.$'
    STR_FRAG_RES_EXT    DB 13, 10, '  -> [EXTERNAL FRAGMENTATION] Allocation fails! Total free RAM is'
                        DB 13, 10, '     sufficient, but largest contiguous block is too small! Run Compaction.$'
    STR_FRAG_RES_OOM    DB 13, 10, '  -> [OUT OF MEMORY] Request exceeds total available free memory.$'

    ; Module 06: Compaction
    STR_COMPACT_TITLE   DB '|                     MODULE 06: MEMORY COMPACTION ENGINE                     |', 13, 10, '$'
    STR_COMPACT_RUN     DB ' [ACTION] Executing Memory Compaction & Dynamic Relocation...', 13, 10
                        DB '          Shifting allocated blocks contiguously to base address 0000...', 13, 10, '$'
    STR_COMPACT_NONE    DB ' [INFO] Memory is already compact. No fragmented free partitions to shift.$'
    STR_COMPACT_REPORT  DB 13, 10, ' +------------------- COMPACTION RESULTS --------------------+'
                        DB 13, 10, ' | METRIC                       | BEFORE COMPACT | AFTER COMPACT |'
                        DB 13, 10, ' +------------------------------+----------------+---------------+'
                        DB 13, 10, ' | Largest Free Block (KB)      | $'
    STR_COMP_REP_MID    DB ' KB        | $'
    STR_COMP_REP_END    DB ' KB       |'
                        DB 13, 10, ' | Free Partition Count         | Multiple       | 1 Unified     |'
                        DB 13, 10, ' +---------------------------------------------------------------+'
                        DB 13, 10, ' [SUCCESS] All free fragments consolidated into single contiguous pool!$'

    ; Module 07: Page Replacement
    STR_PAGE_TITLE      DB '|                 MODULE 07: VIRTUAL MEMORY PAGE REPLACEMENT                  |', 13, 10, '$'
    STR_PAGE_SUBMENU    DB '  Page Replacement Simulator Menu:', 13, 10
                        DB '    1. FIFO (First-In, First-Out) Algorithm', 13, 10
                        DB '    2. LRU (Least Recently Used) Algorithm', 13, 10
                        DB "    3. Optimal (Belady's Min Lookahead) Algorithm", 13, 10
                        DB '    4. Run Comparative Benchmark (All 3 Side-by-Side)', 13, 10
                        DB '    5. View Reference String & Configuration', 13, 10
                        DB '    0. Return to Main Menu', 13, 10, 13, 10
                        DB '  Select Option (0-5): $'

    STR_PAGE_HDR_TRACE  DB 13, 10, ' REF STRING: 7, 0, 1, 2, 0, 3, 0, 4, 2, 3, 0, 3, 2, 1, 2, 0, 1, 7, 0, 1'
                        DB 13, 10, ' FRAMES: 3 | TRACE TABLE:'
                        DB 13, 10, ' +------+-----+----------+----------+----------+------------+'
                        DB 13, 10, ' | STEP | REF | FRAME 0  | FRAME 1  | FRAME 2  |  OUTCOME   |'
                        DB 13, 10, ' +------+-----+----------+----------+----------+------------+', 13, 10, '$'
    STR_PAGE_DIV_TRACE  DB ' +------+-----+----------+----------+----------+------------+', 13, 10, '$'
    STR_PAGE_HIT_STR    DB '  HIT   |$'
    STR_PAGE_FAULT_STR  DB ' FAULT  |$'

    STR_PAGE_RES_HDR    DB 13, 10, ' --- SIMULATION SUMMARY RESULTS ---', 13, 10, '$'
    STR_PAGE_RES_HITS   DB '  * Total Page References   : 20', 13, 10
                        DB '  * Total Page Hits         : $'
    STR_PAGE_RES_FAULTS DB 13, 10, '  * Total Page Faults       : $'
    STR_PAGE_RES_HR     DB 13, 10, '  * Hit Ratio               : $'
    STR_PAGE_RES_FR     DB '%', 13, 10, '  * Fault Ratio             : $'
    STR_PCT_LINE        DB '%', 13, 10, '$'

    ; Benchmark Table
    STR_BENCH_TITLE     DB '|                  PAGE REPLACEMENT COMPARATIVE BENCHMARK                     |', 13, 10, '$'
    STR_BENCH_TABLE     DB ' +------------------+-------+--------+-----------+-------------+'
                        DB 13, 10, ' | ALGORITHM        | HITS  | FAULTS | HIT RATIO | FAULT RATIO |'
                        DB 13, 10, ' +------------------+-------+--------+-----------+-------------+', 13, 10, '$'
    STR_BENCH_DIV       DB ' +------------------+-------+--------+-----------+-------------+', 13, 10, '$'
    STR_BENCH_ROW_FIFO  DB ' | FIFO             |  $'
    STR_BENCH_ROW_LRU   DB ' | LRU              |  $'
    STR_BENCH_ROW_OPT   DB ' | Optimal (Belady) |  $'
    STR_BENCH_SEP1      DB '   |   $'
    STR_BENCH_SEP2      DB '   |    $'
    STR_BENCH_SEP3      DB '%  |     $'
    STR_BENCH_SEP4      DB '%   |', 13, 10, '$'

    ; Module 08: Analytics
    STR_ANALYTICS_TITLE DB '|                    MODULE 08: SYSTEM PERFORMANCE ANALYTICS                  |', 13, 10, '$'
    STR_AN_RAM_HDR      DB ' --- PHYSICAL MEMORY UTILIZATION GAUGE ---', 13, 10
                        DB ' [$'
    STR_AN_RAM_END      DB '] $'
    STR_AN_METRICS_HDR  DB '%', 13, 10, 13, 10, ' --- SYSTEM EFFICIENCY METRICS ---', 13, 10, '$'
    STR_AN_EFF          DB '  * Allocation Efficiency Rating : $'
    STR_AN_FRAG_IDX     DB '%', 13, 10, '  * Partition Fragmentation Index: $'
    STR_AN_AVG_BLK      DB ' free partitions', 13, 10, '  * Average Allocated Size       : $'
    STR_AN_AVG_END      DB ' KB per process', 13, 10, '$'

    ; Module 09: Smart Advisor
    STR_ADVISOR_TITLE   DB '|                     MODULE 09: SMART MEMORY ADVISOR & RULES                 |', 13, 10, '$'
    STR_ADV_MENU        DB '  Smart Advisor Menu:', 13, 10
                        DB '    1. Run Live Rule-Based Diagnostic Engine', 13, 10
                        DB '    2. Operating Instructions & Shortcut Keys', 13, 10
                        DB '    3. Operating Systems Theory & Mathematical Formulas', 13, 10
                        DB '    0. Return to Main Menu', 13, 10, 13, 10
                        DB '  Select Option (0-3): $'

    STR_RULES_HDR       DB ' --- HEURISTIC RULE-BASED MEMORY EVALUATION ---', 13, 10, '$'
    STR_RULE1_HIGH      DB '  [RULE 1 - UTILIZATION] WARNING: Memory load exceeds 80%! High pressure.', 13, 10, '$'
    STR_RULE1_OK        DB '  [RULE 1 - UTILIZATION] NORMAL: Utilization is within safe operating range.', 13, 10, '$'
    STR_RULE1_ZERO      DB '  [RULE 1 - UTILIZATION] CLEAN: Memory pool is completely empty (1024 KB free).', 13, 10, '$'
    STR_RULE2_FRAG      DB '  [RULE 2 - FRAGMENTATION] ALERT: Scattered free blocks detected! Compaction advised.', 13, 10, '$'
    STR_RULE2_CLEAN     DB '  [RULE 2 - FRAGMENTATION] OPTIMAL: No external fragmentation detected.', 13, 10, '$'
    STR_RULE3_STRAT     DB '  [RULE 3 - STRATEGY] RECOMMENDATION: Use First Fit for lowest search latency.', 13, 10, '$'
    STR_RULE4_PAGING    DB '  [RULE 4 - VIRTUAL MEMORY] Optimal achieves lowest page faults; LRU approaches it.', 13, 10, '$'

    ; Module 10: Guided Demo
    STR_DEMO_TITLE      DB '|                   MODULE 10: GUIDED DEMONSTRATION WALKTHROUGH               |', 13, 10, '$'
    STR_DEMO_INTRO      DB '  Welcome to the Smart Memory Manager Guided Academic Demonstration!'
                        DB 13, 10, '  This mode executes real memory operations sequentially with live outputs.'
                        DB 13, 10, '  Step 1: Initialize 1024 KB clean pool.', 13, 10, '$'
    STR_DEMO_STEP2      DB 13, 10, '  Step 2: Allocate Process 1 (200 KB) using First Fit...', 13, 10, '$'
    STR_DEMO_STEP3      DB 13, 10, '  Step 3: Allocate Process 2 (100 KB) using Best Fit...', 13, 10, '$'
    STR_DEMO_STEP4      DB 13, 10, '  Step 4: Allocate Process 3 (300 KB) using Worst Fit...', 13, 10, '$'
    STR_DEMO_STEP5      DB 13, 10, '  Step 5: Deallocate Process 2 (creating fragmented free hole)...', 13, 10, '$'
    STR_DEMO_STEP6      DB 13, 10, '  Step 6: Demonstrate External Fragmentation (Request 500 KB fails)...', 13, 10, '$'
    STR_DEMO_STEP7      DB 13, 10, '  Step 7: Perform Memory Compaction to unify free partitions...', 13, 10, '$'
    STR_DEMO_STEP8      DB 13, 10, '  Step 8: Execute Virtual Memory Page Replacement Benchmark...', 13, 10, '$'
    STR_DEMO_DONE       DB 13, 10, '  [DEMO COMPLETE] All core Operating Systems features successfully verified!$'

    ; Theory & Help Text
    STR_HELP_TEXT       DB '  [OPERATING INSTRUCTIONS]'
                        DB 13, 10, '  1. Type 2-digit category number (01-10, 00) and press ENTER.'
                        DB 13, 10, '  2. Press ESC at any input prompt to cancel and return.'
                        DB 13, 10, '  3. Numerical inputs support backspace editing.'
                        DB 13, 10, '  4. Destructive actions (Reset, Exit) require explicit confirmation.$'

    STR_THEORY_TEXT     DB '  [OS MEMORY MANAGEMENT THEORY & FORMULAS]'
                        DB 13, 10, '  * First Fit : O(N) search; picks first partition with size >= request.'
                        DB 13, 10, '  * Best Fit  : Minimizes leftover fragment; leads to small free holes.'
                        DB 13, 10, '  * Worst Fit : Picks largest partition; leaves large usable remnants.'
                        DB 13, 10, '  * Compaction: Shifts active blocks to base 0000; unifies free memory.'
                        DB 13, 10, '  * Hit Ratio : (Total Hits * 100) / Total Page References (%)$'

; =============================================================================
; CODE SEGMENT
; =============================================================================
.CODE

; -----------------------------------------------------------------------------
; MAIN ENTRY POINT
; -----------------------------------------------------------------------------
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX
    MOV ES, AX

    CALL INIT_MEMORY_TABLE

MAIN_DASHBOARD_LOOP:
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    CALL DRAW_MAIN_MENU_OPTIONS

    CALL PROMPT_MAIN_CHOICE

    CMP CANCEL_FLAG, 1
    JNE CHECK_M00
    CALL CONFIRM_EXIT_PROC
    JMP MAIN_DASHBOARD_LOOP

CHECK_M00:
    CMP MENU_CHOICE, 0
    JNE CHECK_M01
    CALL CONFIRM_EXIT_PROC
    JMP MAIN_DASHBOARD_LOOP

CHECK_M01:
    CMP MENU_CHOICE, 1
    JNE CHECK_M02
    CALL MODULE_INITIALIZE
    JMP MAIN_DASHBOARD_LOOP

CHECK_M02:
    CMP MENU_CHOICE, 2
    JNE CHECK_M03
    CALL MODULE_ALLOCATION
    JMP MAIN_DASHBOARD_LOOP

CHECK_M03:
    CMP MENU_CHOICE, 3
    JNE CHECK_M04
    CALL MODULE_DEALLOCATION
    JMP MAIN_DASHBOARD_LOOP

CHECK_M04:
    CMP MENU_CHOICE, 4
    JNE CHECK_M05
    CALL MODULE_MEMORY_MAP
    JMP MAIN_DASHBOARD_LOOP

CHECK_M05:
    CMP MENU_CHOICE, 5
    JNE CHECK_M06
    CALL MODULE_FRAGMENTATION
    JMP MAIN_DASHBOARD_LOOP

CHECK_M06:
    CMP MENU_CHOICE, 6
    JNE CHECK_M07
    CALL MODULE_COMPACTION
    JMP MAIN_DASHBOARD_LOOP

CHECK_M07:
    CMP MENU_CHOICE, 7
    JNE CHECK_M08
    CALL MODULE_PAGE_REPLACEMENT
    JMP MAIN_DASHBOARD_LOOP

CHECK_M08:
    CMP MENU_CHOICE, 8
    JNE CHECK_M09
    CALL MODULE_PERF_ANALYTICS
    JMP MAIN_DASHBOARD_LOOP

CHECK_M09:
    CMP MENU_CHOICE, 9
    JNE CHECK_M10
    CALL MODULE_SMART_ADVISOR
    JMP MAIN_DASHBOARD_LOOP

CHECK_M10:
    CMP MENU_CHOICE, 10
    JNE INVALID_MAIN_CHOICE
    CALL MODULE_GUIDED_DEMO
    JMP MAIN_DASHBOARD_LOOP

INVALID_MAIN_CHOICE:
    LEA DX, STR_INVALID_CHOICE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP MAIN_DASHBOARD_LOOP

MAIN ENDP

; =============================================================================
; GUI & SCREEN RENDERING PROCEDURES
; =============================================================================

CLEAR_SCREEN_BLUE PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV AH, 06H
    MOV AL, 0
    MOV BH, 1FH         ; Bright White text on Dark Blue background
    MOV CX, 0
    MOV DH, 24
    MOV DL, 79
    INT 10H
    MOV AH, 02H
    MOV BH, 0
    MOV DX, 0
    INT 10H
    POP DX
    POP CX
    POP BX
    POP AX
    RET
CLEAR_SCREEN_BLUE ENDP

DRAW_HDR_BANNER PROC NEAR
    LEA DX, STR_BORDER_LINE
    CALL PRINT_STRING
    LEA DX, STR_TITLE_BANNER
    CALL PRINT_STRING
    LEA DX, STR_BORDER_LINE
    CALL PRINT_STRING
    RET
DRAW_HDR_BANNER ENDP

DRAW_MODULE_HEADER PROC NEAR
    ; DX points to module title string
    PUSH DX
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    POP DX
    CALL PRINT_STRING
    LEA DX, STR_DIVIDER_LINE
    CALL PRINT_STRING
    RET
DRAW_MODULE_HEADER ENDP

DRAW_DASHBOARD_STATS PROC NEAR
    CALL UPDATE_MEMORY_STATISTICS

    ; Line 1: Total, Used, Free, Util, Procs
    LEA DX, STR_DASH_L1
    CALL PRINT_STRING
    MOV AX, USED_MEMORY
    CALL PRINT_NUM_PAD4
    LEA DX, STR_DASH_L1_FREE
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM_PAD4
    LEA DX, STR_DASH_L1_UTIL
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM_PAD2
    LEA DX, STR_DASH_L1_PROC
    CALL PRINT_STRING
    MOV AX, NUM_PROCESSES
    CALL PRINT_NUM
    LEA DX, STR_DASH_L1_MAX
    CALL PRINT_STRING

    ; Line 2: Free Blocks, Largest Free, Smallest Free
    LEA DX, STR_DASH_L2
    CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM_PAD2
    LEA DX, STR_DASH_L2_LRG
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM_PAD4
    LEA DX, STR_DASH_L2_SML
    CALL PRINT_STRING
    MOV AX, SMALLEST_FREE
    CALL PRINT_NUM_PAD4
    LEA DX, STR_DASH_L2_END
    CALL PRINT_STRING

    ; Line 3: Visual RAM map bar
    CALL DRAW_VISUAL_MAP_BAR
    LEA DX, STR_BORDER_LINE
    CALL PRINT_STRING
    RET
DRAW_DASHBOARD_STATS ENDP

DRAW_VISUAL_MAP_BAR PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    LEA DX, STR_DASH_BAR_PRE
    CALL PRINT_STRING

    MOV CX, NUM_BLOCKS
    MOV BX, 0
    MOV DX, 0           ; Character counter (max 65 chars)

VMB_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 1
    JE VMB_PRINT_PROC

    ; Print [FREE] block
    MOV AL, '['
    CALL PRINT_CHAR
    MOV AL, 'F'
    CALL PRINT_CHAR
    MOV AL, ']'
    CALL PRINT_CHAR
    ADD DX, 3
    JMP VMB_NEXT

VMB_PRINT_PROC:
    MOV AL, '['
    CALL PRINT_CHAR
    MOV AL, 'P'
    CALL PRINT_CHAR
    MOV AL, BLOCK_PID[DI]
    ADD AL, '0'
    CALL PRINT_CHAR
    MOV AL, ']'
    CALL PRINT_CHAR
    ADD DX, 4

VMB_NEXT:
    INC BX
    CMP DX, 64
    JAE VMB_PAD_DONE
    LOOP VMB_LOOP

VMB_PAD_DONE:
    ; Pad remainder of the 65-char bar with spaces
VMB_PAD_LOOP:
    CMP DX, 65
    JAE VMB_FINISH
    MOV AL, ' '
    CALL PRINT_CHAR
    INC DX
    JMP VMB_PAD_LOOP

VMB_FINISH:
    LEA DX, STR_DASH_BAR_POST
    CALL PRINT_STRING

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DRAW_VISUAL_MAP_BAR ENDP

DRAW_MAIN_MENU_OPTIONS PROC NEAR
    LEA DX, STR_MENU_HDR
    CALL PRINT_STRING
    LEA DX, STR_DIVIDER_LINE
    CALL PRINT_STRING
    LEA DX, STR_MENU_COLS
    CALL PRINT_STRING
    LEA DX, STR_BORDER_LINE
    CALL PRINT_STRING
    RET
DRAW_MAIN_MENU_OPTIONS ENDP

PROMPT_MAIN_CHOICE PROC NEAR
    LEA DX, STR_MAIN_PROMPT
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JE PMC_ESC
    MOV MENU_CHOICE, AL
    RET
PMC_ESC:
    MOV MENU_CHOICE, 0FFH
    RET
PROMPT_MAIN_CHOICE ENDP

; =============================================================================
; REUSABLE UTILITIES & I/O
; =============================================================================

PRINT_STRING PROC NEAR
    MOV AH, 09H
    INT 21H
    RET
PRINT_STRING ENDP

PRINT_CHAR PROC NEAR
    PUSH DX
    MOV DL, AL
    MOV AH, 02H
    INT 21H
    POP DX
    RET
PRINT_CHAR ENDP

PRINT_NEWLINE PROC NEAR
    LEA DX, STR_CRLF
    CALL PRINT_STRING
    RET
PRINT_NEWLINE ENDP

PRINT_NUM PROC NEAR
    ; Prints decimal AX without leading zeros
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    XOR CX, CX
    MOV BX, 10
PN_DIV_LOOP:
    XOR DX, DX
    DIV BX
    PUSH DX
    INC CX
    CMP AX, 0
    JNE PN_DIV_LOOP
PN_PRINT_LOOP:
    POP DX
    ADD DL, '0'
    MOV AL, DL
    CALL PRINT_CHAR
    LOOP PN_PRINT_LOOP
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_NUM ENDP

PRINT_NUM_PAD4 PROC NEAR
    ; Prints decimal AX padded to exactly 4 digits
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    MOV BX, 1000
    XOR DX, DX
    DIV BX
    ADD AL, '0'
    CALL PRINT_CHAR
    MOV AX, DX
    MOV BX, 100
    XOR DX, DX
    DIV BX
    ADD AL, '0'
    CALL PRINT_CHAR
    MOV AX, DX
    MOV BL, 10
    DIV BL
    ADD AL, '0'
    CALL PRINT_CHAR
    MOV AL, AH
    ADD AL, '0'
    CALL PRINT_CHAR
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_NUM_PAD4 ENDP

PRINT_NUM_PAD2 PROC NEAR
    ; Prints decimal AX padded to 2 digits (or 3 digits if AX >= 100)
    PUSH AX
    PUSH BX
    CMP AX, 100
    JB PNP2_NORMAL
    MOV AL, '1'
    CALL PRINT_CHAR
    MOV AL, '0'
    CALL PRINT_CHAR
    MOV AL, '0'
    CALL PRINT_CHAR
    JMP PNP2_DONE
PNP2_NORMAL:
    MOV BL, 10
    DIV BL
    PUSH AX
    ADD AL, '0'
    CALL PRINT_CHAR
    POP AX
    MOV AL, AH
    ADD AL, '0'
    CALL PRINT_CHAR
PNP2_DONE:
    POP BX
    POP AX
    RET
PRINT_NUM_PAD2 ENDP

READ_NUMBER PROC NEAR
    ; Reads unsigned integer into AX. Sets CANCEL_FLAG = 1 if ESC pressed.
    PUSH BX
    PUSH CX
    PUSH DX
    XOR BX, BX
    XOR CX, CX
    MOV CANCEL_FLAG, 0
RN_LOOP:
    MOV AH, 08H
    INT 21H
    CMP AL, 27          ; ESC
    JE RN_ESC
    CMP AL, 13          ; ENTER
    JE RN_DONE
    CMP AL, 8           ; BACKSPACE
    JE RN_BS
    CMP AL, '0'
    JB RN_LOOP
    CMP AL, '9'
    JA RN_LOOP
    ; Echo digit
    PUSH AX
    MOV AH, 02H
    MOV DL, AL
    INT 21H
    POP AX
    SUB AL, '0'
    XOR AH, AH
    PUSH AX
    MOV AX, BX
    MOV DX, 10
    MUL DX
    POP DX
    ADD AX, DX
    MOV BX, AX
    INC CX
    JMP RN_LOOP
RN_BS:
    CMP CX, 0
    JE RN_LOOP
    ; Erase character from display
    MOV AH, 02H
    MOV DL, 8
    INT 21H
    MOV DL, ' '
    INT 21H
    MOV DL, 8
    INT 21H
    MOV AX, BX
    XOR DX, DX
    MOV BX, 10
    DIV BX
    MOV BX, AX
    DEC CX
    JMP RN_LOOP
RN_ESC:
    MOV CANCEL_FLAG, 1
    XOR AX, AX
    JMP RN_EXIT
RN_DONE:
    CALL PRINT_NEWLINE
    MOV AX, BX
RN_EXIT:
    POP DX
    POP CX
    POP BX
    RET
READ_NUMBER ENDP

CONFIRM_YES_NO PROC NEAR
    ; Returns AL = 'Y' or 'N'
    MOV AH, 08H
    INT 21H
    CMP AL, 'y'
    JE CYN_Y
    CMP AL, 'Y'
    JE CYN_Y
    MOV AL, 'N'
    CALL PRINT_CHAR
    CALL PRINT_NEWLINE
    RET
CYN_Y:
    MOV AL, 'Y'
    CALL PRINT_CHAR
    CALL PRINT_NEWLINE
    RET
CONFIRM_YES_NO ENDP

WAIT_KEY_ONLY PROC NEAR
    LEA DX, STR_PRESS_KEY
    CALL PRINT_STRING
    MOV AH, 08H
    INT 21H
    RET
WAIT_KEY_ONLY ENDP

CONFIRM_EXIT_PROC PROC NEAR
    LEA DX, STR_CONFIRM_EXIT
    CALL PRINT_STRING
    CALL CONFIRM_YES_NO
    CMP AL, 'Y'
    JNE CEP_CANCEL
    LEA DX, STR_GOODBYE
    CALL PRINT_STRING
    MOV AX, 4C00H
    INT 21H
CEP_CANCEL:
    RET
CONFIRM_EXIT_PROC ENDP

; =============================================================================
; CORE MEMORY MANAGEMENT LOGIC
; =============================================================================

INIT_MEMORY_TABLE PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DI

    MOV TOTAL_MEMORY, 1024
    MOV USED_MEMORY, 0
    MOV FREE_MEMORY, 1024
    MOV NUM_PROCESSES, 0
    MOV NUM_BLOCKS, 1
    MOV UTILIZATION_PCT, 0
    MOV LARGEST_FREE, 1024
    MOV SMALLEST_FREE, 1024
    MOV FREE_BLOCK_COUNT, 1

    ; Block 0 setup (1024 KB FREE)
    MOV BLOCK_START[0], 0
    MOV BLOCK_SIZE[0], 1024
    MOV BLOCK_PID[0], 0
    MOV BLOCK_STATUS[0], 0

    ; Reset slots 1..15
    MOV CX, 15
    MOV BX, 1
IMT_CLEAR:
    MOV DI, BX
    SHL DI, 1
    MOV BLOCK_START[DI], 0
    MOV BLOCK_SIZE[DI], 0
    MOV BLOCK_PID[BX], 0
    MOV BLOCK_STATUS[BX], 0
    INC BX
    LOOP IMT_CLEAR

    POP DI
    POP CX
    POP BX
    POP AX
    RET
INIT_MEMORY_TABLE ENDP

UPDATE_MEMORY_STATISTICS PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV USED_MEMORY, 0
    MOV FREE_BLOCK_COUNT, 0
    MOV LARGEST_FREE, 0
    MOV SMALLEST_FREE, 0FFFFH

    MOV CX, NUM_BLOCKS
    MOV BX, 0

UMS_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 1
    JNE UMS_FREE_BLOCK

    ; Used block
    MOV AX, BLOCK_SIZE[SI]
    ADD USED_MEMORY, AX
    JMP UMS_NEXT

UMS_FREE_BLOCK:
    INC FREE_BLOCK_COUNT
    MOV AX, BLOCK_SIZE[SI]
    CMP AX, LARGEST_FREE
    JBE UMS_CHECK_MIN
    MOV LARGEST_FREE, AX
UMS_CHECK_MIN:
    CMP AX, SMALLEST_FREE
    JAE UMS_NEXT
    MOV SMALLEST_FREE, AX

UMS_NEXT:
    INC BX
    LOOP UMS_LOOP

    ; Free memory = 1024 - Used
    MOV AX, TOTAL_MEMORY
    SUB AX, USED_MEMORY
    MOV FREE_MEMORY, AX

    CMP FREE_BLOCK_COUNT, 0
    JNE UMS_CALC_UTIL
    MOV SMALLEST_FREE, 0

UMS_CALC_UTIL:
    ; Utilization % = (Used * 100) / 1024
    MOV AX, USED_MEMORY
    MOV BX, 100
    MUL BX
    MOV BX, TOTAL_MEMORY
    DIV BX
    MOV UTILIZATION_PCT, AX

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
UPDATE_MEMORY_STATISTICS ENDP

; =============================================================================
; MODULE 01: INITIALIZE MEMORY
; =============================================================================
MODULE_INITIALIZE PROC NEAR
    LEA DX, STR_INIT_TITLE
    CALL DRAW_MODULE_HEADER

    CMP NUM_PROCESSES, 0
    JE MI_PROMPT_CLEAN
    LEA DX, STR_INIT_WARN
    CALL PRINT_STRING
    JMP MI_READ_CONFIRM
MI_PROMPT_CLEAN:
    LEA DX, STR_INIT_CONFIRM
    CALL PRINT_STRING
MI_READ_CONFIRM:
    CALL CONFIRM_YES_NO
    CMP AL, 'Y'
    JNE MI_CANCELLED

    CALL INIT_MEMORY_TABLE
    LEA DX, STR_INIT_SUCCESS
    CALL PRINT_STRING
    JMP MI_DONE
MI_CANCELLED:
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING
MI_DONE:
    CALL WAIT_KEY_ONLY
    RET
MODULE_INITIALIZE ENDP

; =============================================================================
; MODULE 02: MEMORY ALLOCATION
; =============================================================================
MODULE_ALLOCATION PROC NEAR
ALLOC_SUBMENU:
    LEA DX, STR_ALLOC_TITLE
    CALL DRAW_MODULE_HEADER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_ALLOC_MENU
    CALL PRINT_STRING

    MOV AH, 08H
    INT 21H
    CMP AL, 27
    JE ALLOC_EXIT
    CMP AL, '0'
    JE ALLOC_EXIT
    CMP AL, '4'
    JNE ALLOC_CHECK_NUM
    CALL SHOW_ALLOCATION_GUIDE
    JMP ALLOC_SUBMENU

ALLOC_CHECK_NUM:
    CMP AL, '1'
    JB ALLOC_SUBMENU
    CMP AL, '3'
    JA ALLOC_SUBMENU

    SUB AL, '0'
    MOV REQ_ALGO, AL
    CALL EXECUTE_ALLOCATION_FLOW
    JMP ALLOC_SUBMENU

ALLOC_EXIT:
    RET
MODULE_ALLOCATION ENDP

SHOW_ALLOCATION_GUIDE PROC NEAR
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_THEORY_TEXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
SHOW_ALLOCATION_GUIDE ENDP

EXECUTE_ALLOCATION_FLOW PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; Validate process capacity
    CMP NUM_PROCESSES, MAX_PROCESSES
    JB EAF_CHECK_BLOCKS
    LEA DX, STR_ERR_MAX_PROC
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_CHECK_BLOCKS:
    CMP NUM_BLOCKS, MAX_BLOCKS
    JB EAF_PROMPT_PID
    LEA DX, STR_ERR_TABLE_FULL
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_PROMPT_PID:
    CALL PRINT_NEWLINE
    LEA DX, STR_PROMPT_PID
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JE EAF_CANCELLED

    CMP AX, 1
    JB EAF_PID_ERR
    CMP AX, 10
    JA EAF_PID_ERR
    MOV REQ_PID, AL

    ; Duplicate PID check
    MOV CX, NUM_BLOCKS
    MOV BX, 0
EAF_DUP_CHECK:
    CMP BLOCK_STATUS[BX], 1
    JNE EAF_DUP_NEXT
    MOV AL, BLOCK_PID[BX]
    CMP AL, REQ_PID
    JE EAF_DUP_ERR
EAF_DUP_NEXT:
    INC BX
    LOOP EAF_DUP_CHECK

EAF_PROMPT_SIZE:
    LEA DX, STR_PROMPT_SIZE
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JE EAF_CANCELLED

    CMP AX, 1
    JB EAF_SIZE_ERR
    CMP AX, 1024
    JA EAF_SIZE_ERR
    MOV REQ_SIZE, AX

    ; Execute Algorithm Search
    CMP REQ_ALGO, 1
    JNE EAF_CHECK_BF
    CALL ALGO_FIRST_FIT
    JMP EAF_EVAL_FIT
EAF_CHECK_BF:
    CMP REQ_ALGO, 2
    JNE EAF_RUN_WF
    CALL ALGO_BEST_FIT
    JMP EAF_EVAL_FIT
EAF_RUN_WF:
    CALL ALGO_WORST_FIT

EAF_EVAL_FIT:
    CMP CHOSEN_BLOCK, 0FFFFH
    JNE EAF_PERFORM_ALLOC

    ; Search failed: diagnose why
    MOV AX, REQ_SIZE
    CMP AX, FREE_MEMORY
    JA EAF_ERR_OOM
    LEA DX, STR_ERR_EXT_FRAG
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_ERR_OOM:
    LEA DX, STR_ERR_NO_MEM
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_PID_ERR:
    LEA DX, STR_ERR_PID_RANGE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_DUP_ERR:
    LEA DX, STR_ERR_PID_EXISTS
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_SIZE_ERR:
    LEA DX, STR_ERR_SIZE_RANGE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_CANCELLED:
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_PERFORM_ALLOC:
    CALL APPLY_BLOCK_ALLOCATION
    CALL PRINT_ALLOCATION_RECEIPT
    CALL WAIT_KEY_ONLY

EAF_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
EXECUTE_ALLOCATION_FLOW ENDP

ALGO_FIRST_FIT PROC NEAR
    MOV CHOSEN_BLOCK, 0FFFFH
    MOV CX, NUM_BLOCKS
    MOV BX, 0
AFF_LOOP:
    MOV SI, BX
    SHL SI, 1
    CMP BLOCK_STATUS[BX], 0
    JNE AFF_NEXT
    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JB AFF_NEXT
    MOV CHOSEN_BLOCK, BX
    RET
AFF_NEXT:
    INC BX
    LOOP AFF_LOOP
    RET
ALGO_FIRST_FIT ENDP

ALGO_BEST_FIT PROC NEAR
    MOV CHOSEN_BLOCK, 0FFFFH
    MOV DX, 0FFFFH          ; Minimum waste
    MOV CX, NUM_BLOCKS
    MOV BX, 0
ABF_LOOP:
    MOV SI, BX
    SHL SI, 1
    CMP BLOCK_STATUS[BX], 0
    JNE ABF_NEXT
    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JB ABF_NEXT
    SUB AX, REQ_SIZE
    CMP AX, DX
    JAE ABF_NEXT
    MOV DX, AX
    MOV CHOSEN_BLOCK, BX
ABF_NEXT:
    INC BX
    LOOP ABF_LOOP
    RET
ALGO_BEST_FIT ENDP

ALGO_WORST_FIT PROC NEAR
    MOV CHOSEN_BLOCK, 0FFFFH
    MOV DX, 0               ; Maximum size
    MOV CX, NUM_BLOCKS
    MOV BX, 0
AWF_LOOP:
    MOV SI, BX
    SHL SI, 1
    CMP BLOCK_STATUS[BX], 0
    JNE AWF_NEXT
    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JB AWF_NEXT
    CMP AX, DX
    JBE AWF_NEXT
    MOV DX, AX
    MOV CHOSEN_BLOCK, BX
AWF_NEXT:
    INC BX
    LOOP AWF_LOOP
    RET
ALGO_WORST_FIT ENDP

APPLY_BLOCK_ALLOCATION PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV BX, CHOSEN_BLOCK
    MOV SI, BX
    SHL SI, 1

    MOV AX, BLOCK_START[SI]
    MOV ALLOC_START_ADDR, AX

    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JE ABA_EXACT_MATCH

    ; Block is larger: split required. Shift right from NUM_BLOCKS-1 down to BX+1
    MOV CX, NUM_BLOCKS
    SUB CX, BX
    DEC CX
    CMP CX, 0
    JE ABA_INSERT_SPLIT

    MOV DX, NUM_BLOCKS
    DEC DX
ABA_SHIFT_RIGHT:
    MOV SI, DX
    SHL SI, 1
    MOV DI, DX

    MOV AX, BLOCK_START[SI]
    MOV BLOCK_START[SI+2], AX
    MOV AX, BLOCK_SIZE[SI]
    MOV BLOCK_SIZE[SI+2], AX
    MOV AL, BLOCK_PID[DI]
    MOV BLOCK_PID[DI+1], AL
    MOV AL, BLOCK_STATUS[DI]
    MOV BLOCK_STATUS[DI+1], AL
    DEC DX
    DEC CX
    JNZ ABA_SHIFT_RIGHT

ABA_INSERT_SPLIT:
    MOV SI, BX
    SHL SI, 1
    MOV DX, BLOCK_SIZE[SI]      ; Original free size
    MOV AX, REQ_SIZE
    MOV BLOCK_SIZE[SI], AX      ; Allocated size
    MOV AL, REQ_PID
    MOV BLOCK_PID[BX], AL
    MOV BLOCK_STATUS[BX], 1     ; Status USED

    ; New Free block at BX+1
    MOV AX, ALLOC_START_ADDR
    ADD AX, REQ_SIZE
    MOV BLOCK_START[SI+2], AX
    SUB DX, REQ_SIZE
    MOV BLOCK_SIZE[SI+2], DX
    MOV BLOCK_PID[BX+1], 0
    MOV BLOCK_STATUS[BX+1], 0

    INC NUM_BLOCKS
    JMP ABA_FINISH

ABA_EXACT_MATCH:
    MOV AL, REQ_PID
    MOV BLOCK_PID[BX], AL
    MOV BLOCK_STATUS[BX], 1

ABA_FINISH:
    INC NUM_PROCESSES
    CALL UPDATE_MEMORY_STATISTICS

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
APPLY_BLOCK_ALLOCATION ENDP

PRINT_ALLOCATION_RECEIPT PROC NEAR
    LEA DX, STR_RECEIPT_HDR
    CALL PRINT_STRING
    MOV AL, REQ_PID
    XOR AH, AH
    CALL PRINT_NUM
    CALL PRINT_NEWLINE
    LEA DX, STR_REC_SIZE
    CALL PRINT_STRING
    MOV AX, REQ_SIZE
    CALL PRINT_NUM
    LEA DX, STR_REC_START
    CALL PRINT_STRING
    MOV AX, ALLOC_START_ADDR
    CALL PRINT_NUM_PAD4
    LEA DX, STR_REC_END
    CALL PRINT_STRING
    MOV AX, ALLOC_START_ADDR
    ADD AX, REQ_SIZE
    DEC AX
    CALL PRINT_NUM_PAD4
    LEA DX, STR_REC_ALGO
    CALL PRINT_STRING
    CMP REQ_ALGO, 1
    JNE PAR_CHK2
    LEA DX, STR_FF_NAME
    JMP PAR_PR_ALGO
PAR_CHK2:
    CMP REQ_ALGO, 2
    JNE PAR_PR_WF
    LEA DX, STR_BF_NAME
    JMP PAR_PR_ALGO
PAR_PR_WF:
    LEA DX, STR_WF_NAME
PAR_PR_ALGO:
    CALL PRINT_STRING
    LEA DX, STR_REC_FREE
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_REC_FOOTER
    CALL PRINT_STRING
    CALL PRINT_NEWLINE
    RET
PRINT_ALLOCATION_RECEIPT ENDP

; =============================================================================
; MODULE 03: PROCESS DEALLOCATION & COALESCING
; =============================================================================
MODULE_DEALLOCATION PROC NEAR
    LEA DX, STR_DEALLOC_TITLE
    CALL DRAW_MODULE_HEADER
    CALL DRAW_DASHBOARD_STATS

    LEA DX, STR_DEALLOC_PROMPT
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JE MD_CANCELLED

    CMP AX, 1
    JB MD_ERR
    CMP AX, 10
    JA MD_ERR
    MOV REQ_PID, AL

    ; Search for process
    MOV CX, NUM_BLOCKS
    MOV BX, 0
MD_SEARCH:
    CMP BLOCK_STATUS[BX], 1
    JNE MD_NEXT
    MOV AL, BLOCK_PID[BX]
    CMP AL, REQ_PID
    JE MD_FOUND
MD_NEXT:
    INC BX
    LOOP MD_SEARCH

MD_ERR:
    LEA DX, STR_DEALLOC_NOT_FND
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET

MD_FOUND:
    ; Free the block
    MOV BLOCK_STATUS[BX], 0
    MOV BLOCK_PID[BX], 0
    DEC NUM_PROCESSES

    CALL COALESCE_ADJACENT_BLOCKS
    CALL UPDATE_MEMORY_STATISTICS
    LEA DX, STR_DEALLOC_SUCCESS
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET

MD_CANCELLED:
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
MODULE_DEALLOCATION ENDP

COALESCE_ADJACENT_BLOCKS PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV BX, 0
CAB_LOOP:
    MOV AX, NUM_BLOCKS
    DEC AX
    CMP BX, AX
    JAE CAB_DONE

    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 0
    JNE CAB_ADVANCE
    CMP BLOCK_STATUS[DI+1], 0
    JNE CAB_ADVANCE

    ; Merge BX+1 into BX
    MOV AX, BLOCK_SIZE[SI+2]
    ADD BLOCK_SIZE[SI], AX

    ; Shift blocks left from BX+2 to NUM_BLOCKS-1
    MOV CX, NUM_BLOCKS
    SUB CX, BX
    SUB CX, 2
    CMP CX, 0
    JE CAB_DEC_COUNT

    MOV DX, BX
    INC DX
CAB_SHIFT_LEFT:
    MOV SI, DX
    SHL SI, 1
    MOV DI, DX
    MOV AX, BLOCK_START[SI+2]
    MOV BLOCK_START[SI], AX
    MOV AX, BLOCK_SIZE[SI+2]
    MOV BLOCK_SIZE[SI], AX
    MOV AL, BLOCK_PID[DI+1]
    MOV BLOCK_PID[DI], AL
    MOV AL, BLOCK_STATUS[DI+1]
    MOV BLOCK_STATUS[DI], AL
    INC DX
    DEC CX
    JNZ CAB_SHIFT_LEFT

CAB_DEC_COUNT:
    DEC NUM_BLOCKS
    JMP CAB_LOOP        ; Re-check same index for repeated merges

CAB_ADVANCE:
    INC BX
    JMP CAB_LOOP

CAB_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
COALESCE_ADJACENT_BLOCKS ENDP

; =============================================================================
; MODULE 04: MEMORY MAP TABLE
; =============================================================================
MODULE_MEMORY_MAP PROC NEAR
    LEA DX, STR_MAP_TITLE
    CALL DRAW_MODULE_HEADER
    CALL DRAW_DASHBOARD_STATS

    LEA DX, STR_MAP_TABLE_HDR
    CALL PRINT_STRING

    MOV CX, NUM_BLOCKS
    MOV BX, 0
MMM_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    ; Block Number
    LEA DX, STR_MAP_ROW_PRE
    CALL PRINT_STRING
    MOV AX, BX
    INC AX
    CALL PRINT_NUM_PAD2

    ; Start Address
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    MOV AX, BLOCK_START[SI]
    CALL PRINT_NUM_PAD4

    ; End Address
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    MOV AX, BLOCK_START[SI]
    ADD AX, BLOCK_SIZE[SI]
    DEC AX
    CALL PRINT_NUM_PAD4

    ; Size in KB
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    MOV AX, BLOCK_SIZE[SI]
    CALL PRINT_NUM_PAD4

    ; Process ID
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    CMP BLOCK_STATUS[DI], 1
    JE MMM_PR_PID
    MOV AL, '-'
    CALL PRINT_CHAR
    MOV AL, '-'
    CALL PRINT_CHAR
    JMP MMM_PR_STATUS

MMM_PR_PID:
    MOV AL, 'P'
    CALL PRINT_CHAR
    MOV AL, BLOCK_PID[DI]
    XOR AH, AH
    CALL PRINT_NUM

MMM_PR_STATUS:
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    CMP BLOCK_STATUS[DI], 1
    JE MMM_USED_STAT
    LEA DX, STR_MAP_FREE_TEXT
    JMP MMM_PR_STAT_LINE
MMM_USED_STAT:
    LEA DX, STR_MAP_USED_TEXT
MMM_PR_STAT_LINE:
    CALL PRINT_STRING
    CALL PRINT_NEWLINE

    INC BX
    DEC CX
    JNZ MMM_LOOP

    LEA DX, STR_MAP_DIV
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
MODULE_MEMORY_MAP ENDP

; =============================================================================
; MODULE 05: FRAGMENTATION ANALYSIS
; =============================================================================
MODULE_FRAGMENTATION PROC NEAR
    LEA DX, STR_FRAG_TITLE
    CALL DRAW_MODULE_HEADER
    CALL DRAW_DASHBOARD_STATS

    LEA DX, STR_FRAG_REPORT_HDR
    CALL PRINT_STRING
    LEA DX, STR_FRAG_L1
    CALL PRINT_STRING
    MOV AX, USED_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_FRAG_L2
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_FRAG_L3
    CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM
    LEA DX, STR_FRAG_L4
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_FRAG_L5
    CALL PRINT_STRING
    MOV AX, SMALLEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_FRAG_L6
    CALL PRINT_STRING

    CMP FREE_BLOCK_COUNT, 1
    JA MF_WARN
    LEA DX, STR_EXT_FRAG_OK
    CALL PRINT_STRING
    JMP MF_DIAG_PROMPT
MF_WARN:
    LEA DX, STR_EXT_FRAG_WARN
    CALL PRINT_STRING

MF_DIAG_PROMPT:
    LEA DX, STR_FRAG_PROMPT
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JE MF_EXIT
    CMP AX, 0
    JE MF_EXIT

    CMP AX, LARGEST_FREE
    JBE MF_FIT
    CMP AX, FREE_MEMORY
    JBE MF_EXT
    LEA DX, STR_FRAG_RES_OOM
    CALL PRINT_STRING
    JMP MF_PAUSE
MF_FIT:
    LEA DX, STR_FRAG_RES_FIT
    CALL PRINT_STRING
    JMP MF_PAUSE
MF_EXT:
    LEA DX, STR_FRAG_RES_EXT
    CALL PRINT_STRING
MF_PAUSE:
    CALL PRINT_NEWLINE
    CALL WAIT_KEY_ONLY
MF_EXIT:
    RET
MODULE_FRAGMENTATION ENDP

; =============================================================================
; MODULE 06: MEMORY COMPACTION ENGINE
; =============================================================================
MODULE_COMPACTION PROC NEAR
    LEA DX, STR_COMPACT_TITLE
    CALL DRAW_MODULE_HEADER
    CALL DRAW_DASHBOARD_STATS

    CMP FREE_BLOCK_COUNT, 1
    JA MC_PERFORM
    CMP NUM_BLOCKS, 1
    JE MC_NO_NEED
    MOV BX, NUM_BLOCKS
    DEC BX
    CMP BLOCK_STATUS[BX], 0
    JE MC_NO_NEED

MC_PERFORM:
    MOV AX, LARGEST_FREE
    MOV LARGEST_FREE_BEFORE, AX

    LEA DX, STR_COMPACT_RUN
    CALL PRINT_STRING

    ; 1. Copy allocated blocks to TEMP buffers
    MOV CX, NUM_BLOCKS
    MOV BX, 0
    MOV DX, 0           ; Process count
MC_EXTRACT:
    MOV SI, BX
    SHL SI, 1
    CMP BLOCK_STATUS[BX], 1
    JNE MC_EXT_NEXT
    MOV DI, DX
    MOV AL, BLOCK_PID[BX]
    MOV TEMP_PID[DI], AL
    SHL DI, 1
    MOV AX, BLOCK_SIZE[SI]
    MOV TEMP_SIZE[DI], AX
    INC DX
MC_EXT_NEXT:
    INC BX
    LOOP MC_EXTRACT

    ; 2. Rebuild contiguous partitions from base 0000
    MOV CX, DX
    MOV BX, 0
    MOV AX, 0           ; Current base address
    CMP CX, 0
    JE MC_REBUILD_FREE

MC_REBUILD_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX
    SHL DI, 1

    MOV BLOCK_START[SI], AX
    PUSH AX
    MOV AX, TEMP_SIZE[DI]
    MOV BLOCK_SIZE[SI], AX
    MOV AL, TEMP_PID[BX]
    MOV BLOCK_PID[BX], AL
    MOV BLOCK_STATUS[BX], 1
    POP AX
    ADD AX, TEMP_SIZE[DI]
    INC BX
    LOOP MC_REBUILD_LOOP

MC_REBUILD_FREE:
    ; 3. Unify remaining space into single trailing free block
    MOV NUM_BLOCKS, BX
    CMP AX, TOTAL_MEMORY
    JAE MC_SUMMARY

    MOV SI, BX
    SHL SI, 1
    MOV BLOCK_START[SI], AX
    MOV DX, TOTAL_MEMORY
    SUB DX, AX
    MOV BLOCK_SIZE[SI], DX
    MOV BLOCK_PID[BX], 0
    MOV BLOCK_STATUS[BX], 0
    INC NUM_BLOCKS

MC_SUMMARY:
    CALL UPDATE_MEMORY_STATISTICS
    LEA DX, STR_COMPACT_REPORT
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE_BEFORE
    CALL PRINT_NUM_PAD4
    LEA DX, STR_COMP_REP_MID
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM_PAD4
    LEA DX, STR_COMP_REP_END
    CALL PRINT_STRING
    CALL PRINT_NEWLINE
    CALL WAIT_KEY_ONLY
    RET

MC_NO_NEED:
    LEA DX, STR_COMPACT_NONE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
MODULE_COMPACTION ENDP

; =============================================================================
; MODULE 07: VIRTUAL MEMORY PAGE REPLACEMENT SIMULATOR
; =============================================================================
MODULE_PAGE_REPLACEMENT PROC NEAR
MPR_SUBMENU:
    LEA DX, STR_PAGE_TITLE
    CALL DRAW_MODULE_HEADER
    LEA DX, STR_PAGE_SUBMENU
    CALL PRINT_STRING

    MOV AH, 08H
    INT 21H
    CMP AL, 27
    JE MPR_EXIT
    CMP AL, '0'
    JE MPR_EXIT

    CMP AL, '1'
    JNE MPR_C2
    MOV CURRENT_ALGO, 1
    MOV PAGE_SILENT, 0
    CALL RUN_PAGE_ALGO_DISPLAY
    JMP MPR_SUBMENU

MPR_C2:
    CMP AL, '2'
    JNE MPR_C3
    MOV CURRENT_ALGO, 2
    MOV PAGE_SILENT, 0
    CALL RUN_PAGE_ALGO_DISPLAY
    JMP MPR_SUBMENU

MPR_C3:
    CMP AL, '3'
    JNE MPR_C4
    MOV CURRENT_ALGO, 3
    MOV PAGE_SILENT, 0
    CALL RUN_PAGE_ALGO_DISPLAY
    JMP MPR_SUBMENU

MPR_C4:
    CMP AL, '4'
    JNE MPR_C5
    CALL RUN_PAGE_BENCHMARK
    JMP MPR_SUBMENU

MPR_C5:
    CMP AL, '5'
    JNE MPR_SUBMENU
    CALL VIEW_PAGE_CONFIG
    JMP MPR_SUBMENU

MPR_EXIT:
    RET
MODULE_PAGE_REPLACEMENT ENDP

INIT_PAGE_FRAMES PROC NEAR
    PUSH CX
    PUSH BX
    MOV CX, 4
    MOV BX, 0
IPF_LOOP:
    MOV FRAMES[BX], 0FFH
    MOV FRAME_LOAD_TIME[BX], 0
    MOV FRAME_LAST_USED[BX], 0
    INC BX
    LOOP IPF_LOOP
    MOV FIFO_PTR, 0
    MOV HITS, 0
    MOV FAULTS, 0
    POP BX
    POP CX
    RET
INIT_PAGE_FRAMES ENDP

RUN_PAGE_ALGO_DISPLAY PROC NEAR
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGE_HDR_TRACE
    CALL PRINT_STRING
    CALL INIT_PAGE_FRAMES
    CALL EXEC_PAGE_SIMULATION
    LEA DX, STR_PAGE_DIV_TRACE
    CALL PRINT_STRING
    CALL CALC_AND_PRINT_PAGE_SUMMARY
    CALL WAIT_KEY_ONLY
    RET
RUN_PAGE_ALGO_DISPLAY ENDP

EXEC_PAGE_SIMULATION PROC NEAR
    ; Executes simulation for CURRENT_ALGO (1=FIFO, 2=LRU, 3=Optimal)
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV CX, PAGE_REF_LEN
    MOV SI, 0           ; Step index (0..19)

EPS_STEP_LOOP:
    MOV AL, PAGE_REFS[SI]   ; Requested page
    MOV CURRENT_PAGE, AL
    MOV BL, AL

    ; 1. Check if page is currently resident (HIT)
    MOV DI, 0
EPS_CHECK_HIT:
    CMP DI, NUM_FRAMES
    JAE EPS_FAULT_OCCURRED
    CMP FRAMES[DI], BL
    JE EPS_HIT_OCCURRED
    INC DI
    JMP EPS_CHECK_HIT

EPS_HIT_OCCURRED:
    INC HITS
    ; Update LRU timestamp
    MOV AX, SI
    MOV FRAME_LAST_USED[DI], AL
    CMP PAGE_SILENT, 1
    JE EPS_STEP_NEXT
    CALL PRINT_PAGE_TRACE_ROW_HIT
    JMP EPS_STEP_NEXT

EPS_FAULT_OCCURRED:
    INC FAULTS

    ; 2. Check for empty frame slot
    MOV DI, 0
EPS_FIND_EMPTY:
    CMP DI, NUM_FRAMES
    JAE EPS_REPLACE_FRAME
    CMP FRAMES[DI], 0FFH
    JE EPS_LOAD_EMPTY
    INC DI
    JMP EPS_FIND_EMPTY

EPS_LOAD_EMPTY:
    MOV FRAMES[DI], BL
    MOV AX, SI
    MOV FRAME_LOAD_TIME[DI], AL
    MOV FRAME_LAST_USED[DI], AL
    JMP EPS_PRINT_FAULT

EPS_REPLACE_FRAME:
    ; 3. Execute replacement strategy
    CMP CURRENT_ALGO, 1
    JE EPS_DO_FIFO
    CMP CURRENT_ALGO, 2
    JE EPS_DO_LRU
    JMP EPS_DO_OPT

EPS_DO_FIFO:
    MOV DI, FIFO_PTR
    MOV FRAMES[DI], BL
    INC FIFO_PTR
    MOV AX, FIFO_PTR
    XOR DX, DX
    DIV NUM_FRAMES
    MOV FIFO_PTR, DX
    JMP EPS_PRINT_FAULT

EPS_DO_LRU:
    ; Find frame with minimum FRAME_LAST_USED
    MOV DI, 0
    MOV AL, FRAME_LAST_USED[0]
    MOV BX, 0           ; Victim frame index
    MOV DX, 1
EPS_LRU_FIND:
    CMP DX, NUM_FRAMES
    JAE EPS_LRU_FOUND
    MOV DI, DX
    CMP FRAME_LAST_USED[DI], AL
    JAE EPS_LRU_NEXT
    MOV AL, FRAME_LAST_USED[DI]
    MOV BX, DX
EPS_LRU_NEXT:
    INC DX
    JMP EPS_LRU_FIND
EPS_LRU_FOUND:
    MOV DI, BX
    MOV AL, CURRENT_PAGE
    MOV FRAMES[DI], AL
    MOV AX, SI
    MOV FRAME_LAST_USED[DI], AL
    JMP EPS_PRINT_FAULT

EPS_DO_OPT:
    PUSH CX
    ; Lookahead for furthest future reference
    MOV DX, 0           ; Furthest step
    MOV BX, 0           ; Victim frame
    MOV DI, 0           ; Frame iterator

EPS_OPT_FRAME_LOOP:
    CMP DI, NUM_FRAMES
    JAE EPS_OPT_FOUND
    MOV AL, FRAMES[DI]  ; Page in frame DI

    ; Search future occurrences in PAGE_REFS from SI+1 to PAGE_REF_LEN-1
    PUSH DI
    MOV CX, PAGE_REF_LEN
    SUB CX, SI
    DEC CX
    CMP CX, 0
    JE EPS_OPT_NEVER_USED

    MOV BP, SI
    INC BP              ; Future index
EPS_OPT_SEARCH:
    CMP DS:PAGE_REFS[BP], AL
    JE EPS_OPT_FOUND_FUTURE
    INC BP
    LOOP EPS_OPT_SEARCH

EPS_OPT_NEVER_USED:
    ; Page never referenced again: prime victim!
    POP DI
    MOV BX, DI
    JMP EPS_OPT_FOUND

EPS_OPT_FOUND_FUTURE:
    POP DI
    CMP BP, DX
    JBE EPS_OPT_FRAME_NEXT
    MOV DX, BP
    MOV BX, DI

EPS_OPT_FRAME_NEXT:
    INC DI
    JMP EPS_OPT_FRAME_LOOP

EPS_OPT_FOUND:
    POP CX
    MOV DI, BX
    MOV AL, CURRENT_PAGE
    MOV FRAMES[DI], AL

EPS_PRINT_FAULT:
    CMP PAGE_SILENT, 1
    JE EPS_STEP_NEXT
    CALL PRINT_PAGE_TRACE_ROW_FAULT

EPS_STEP_NEXT:
    INC SI
    DEC CX
    JNZ EPS_STEP_LOOP

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
EXEC_PAGE_SIMULATION ENDP

PRINT_PAGE_TRACE_ROW_HIT PROC NEAR
    ; Row formatting: | STEP | REF | F0 | F1 | F2 | HIT |
    LEA DX, STR_MAP_ROW_PRE
    CALL PRINT_STRING
    MOV AX, SI
    INC AX
    CALL PRINT_NUM_PAD2
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    MOV AL, PAGE_REFS[SI]
    XOR AH, AH
    CALL PRINT_NUM
    CALL PRINT_PAGE_FRAMES_INLINE
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    LEA DX, STR_PAGE_HIT_STR
    CALL PRINT_STRING
    CALL PRINT_NEWLINE
    RET
PRINT_PAGE_TRACE_ROW_HIT ENDP

PRINT_PAGE_TRACE_ROW_FAULT PROC NEAR
    LEA DX, STR_MAP_ROW_PRE
    CALL PRINT_STRING
    MOV AX, SI
    INC AX
    CALL PRINT_NUM_PAD2
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    MOV AL, PAGE_REFS[SI]
    XOR AH, AH
    CALL PRINT_NUM
    CALL PRINT_PAGE_FRAMES_INLINE
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    LEA DX, STR_PAGE_FAULT_STR
    CALL PRINT_STRING
    CALL PRINT_NEWLINE
    RET
PRINT_PAGE_TRACE_ROW_FAULT ENDP

PRINT_PAGE_FRAMES_INLINE PROC NEAR
    PUSH BX
    PUSH CX
    MOV CX, 3
    MOV BX, 0
PPFI_LOOP:
    LEA DX, STR_MAP_COL_SEP
    CALL PRINT_STRING
    CMP FRAMES[BX], 0FFH
    JE PPFI_EMPTY
    MOV AL, FRAMES[BX]
    XOR AH, AH
    CALL PRINT_NUM
    JMP PPFI_NEXT
PPFI_EMPTY:
    MOV AL, '-'
    CALL PRINT_CHAR
PPFI_NEXT:
    INC BX
    LOOP PPFI_LOOP
    POP CX
    POP BX
    RET
PRINT_PAGE_FRAMES_INLINE ENDP

CALC_AND_PRINT_PAGE_SUMMARY PROC NEAR
    ; Hit Ratio % = (Hits * 100) / 20
    MOV AX, HITS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV HIT_RATIO, AX

    ; Fault Ratio % = (Faults * 100) / 20
    MOV AX, FAULTS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV FAULT_RATIO, AX

    LEA DX, STR_PAGE_RES_HDR
    CALL PRINT_STRING
    LEA DX, STR_PAGE_RES_HITS
    CALL PRINT_STRING
    MOV AX, HITS
    CALL PRINT_NUM
    LEA DX, STR_PAGE_RES_FAULTS
    CALL PRINT_STRING
    MOV AX, FAULTS
    CALL PRINT_NUM
    LEA DX, STR_PAGE_RES_HR
    CALL PRINT_STRING
    MOV AX, HIT_RATIO
    CALL PRINT_NUM
    LEA DX, STR_PAGE_RES_FR
    CALL PRINT_STRING
    MOV AX, FAULT_RATIO
    CALL PRINT_NUM
    LEA DX, STR_PCT_LINE
    CALL PRINT_STRING
    RET
CALC_AND_PRINT_PAGE_SUMMARY ENDP

RUN_PAGE_BENCHMARK PROC NEAR
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_BENCH_TITLE
    CALL PRINT_STRING

    MOV PAGE_SILENT, 1

    ; 1. Run FIFO
    MOV CURRENT_ALGO, 1
    CALL INIT_PAGE_FRAMES
    CALL EXEC_PAGE_SIMULATION
    MOV AX, HITS
    MOV FIFO_HITS, AX
    MOV AX, FAULTS
    MOV FIFO_FAULTS, AX
    MOV AX, HITS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV FIFO_HR, AX
    MOV AX, FAULTS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV FIFO_FR, AX

    ; 2. Run LRU
    MOV CURRENT_ALGO, 2
    CALL INIT_PAGE_FRAMES
    CALL EXEC_PAGE_SIMULATION
    MOV AX, HITS
    MOV LRU_HITS, AX
    MOV AX, FAULTS
    MOV LRU_FAULTS, AX
    MOV AX, HITS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV LRU_HR, AX
    MOV AX, FAULTS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV LRU_FR, AX

    ; 3. Run Optimal
    MOV CURRENT_ALGO, 3
    CALL INIT_PAGE_FRAMES
    CALL EXEC_PAGE_SIMULATION
    MOV AX, HITS
    MOV OPT_HITS, AX
    MOV AX, FAULTS
    MOV OPT_FAULTS, AX
    MOV AX, HITS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV OPT_HR, AX
    MOV AX, FAULTS
    MOV BX, 100
    MUL BX
    DIV PAGE_REF_LEN
    MOV OPT_FR, AX

    MOV BENCHMARK_RUN, 1

    ; Print Formatted Comparison Table
    LEA DX, STR_BENCH_TABLE
    CALL PRINT_STRING

    ; FIFO Row
    LEA DX, STR_BENCH_ROW_FIFO
    CALL PRINT_STRING
    MOV AX, FIFO_HITS
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP1
    CALL PRINT_STRING
    MOV AX, FIFO_FAULTS
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP2
    CALL PRINT_STRING
    MOV AX, FIFO_HR
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP3
    CALL PRINT_STRING
    MOV AX, FIFO_FR
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP4
    CALL PRINT_STRING

    ; LRU Row
    LEA DX, STR_BENCH_ROW_LRU
    CALL PRINT_STRING
    MOV AX, LRU_HITS
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP1
    CALL PRINT_STRING
    MOV AX, LRU_FAULTS
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP2
    CALL PRINT_STRING
    MOV AX, LRU_HR
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP3
    CALL PRINT_STRING
    MOV AX, LRU_FR
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP4
    CALL PRINT_STRING

    ; Optimal Row
    LEA DX, STR_BENCH_ROW_OPT
    CALL PRINT_STRING
    MOV AX, OPT_HITS
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP1
    CALL PRINT_STRING
    MOV AX, OPT_FAULTS
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP2
    CALL PRINT_STRING
    MOV AX, OPT_HR
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP3
    CALL PRINT_STRING
    MOV AX, OPT_FR
    CALL PRINT_NUM_PAD2
    LEA DX, STR_BENCH_SEP4
    CALL PRINT_STRING

    LEA DX, STR_BENCH_DIV
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
RUN_PAGE_BENCHMARK ENDP

VIEW_PAGE_CONFIG PROC NEAR
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGE_HDR_TRACE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
VIEW_PAGE_CONFIG ENDP

; =============================================================================
; MODULE 08: PERFORMANCE ANALYTICS
; =============================================================================
MODULE_PERF_ANALYTICS PROC NEAR
    LEA DX, STR_ANALYTICS_TITLE
    CALL DRAW_MODULE_HEADER
    CALL DRAW_DASHBOARD_STATS

    LEA DX, STR_AN_RAM_HDR
    CALL PRINT_STRING

    ; 40-character RAM Bar
    MOV AX, UTILIZATION_PCT
    MOV BX, 40
    MUL BX
    MOV BX, 100
    DIV BX              ; AX = filled characters
    MOV CX, AX
    MOV DX, 40
    SUB DX, CX          ; DX = blank characters

    CMP CX, 0
    JE MPA_EMPTY_BAR
MPA_FILL:
    MOV AL, '='
    CALL PRINT_CHAR
    LOOP MPA_FILL

MPA_EMPTY_BAR:
    MOV CX, DX
    CMP CX, 0
    JE MPA_BAR_DONE
MPA_BLANK:
    MOV AL, '.'
    CALL PRINT_CHAR
    LOOP MPA_BLANK

MPA_BAR_DONE:
    LEA DX, STR_AN_RAM_END
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM
    LEA DX, STR_AN_METRICS_HDR
    CALL PRINT_STRING

    ; Allocation Efficiency
    LEA DX, STR_AN_EFF
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM
  LEA DX, STR_AN_FRAG_IDX
CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM
    LEA DX, STR_AN_AVG_BLK
    CALL PRINT_STRING

    ; Average allocated partition size
    CMP NUM_PROCESSES, 0
    JE MPA_ZERO_PROC
    MOV AX, USED_MEMORY
    XOR DX, DX
    DIV NUM_PROCESSES
    CALL PRINT_NUM
    JMP MPA_FINISH
MPA_ZERO_PROC:
    MOV AL, '0'
    CALL PRINT_CHAR
MPA_FINISH:
    LEA DX, STR_AN_AVG_END
    CALL PRINT_STRING
    CALL PRINT_NEWLINE
    CALL WAIT_KEY_ONLY
    RET
MODULE_PERF_ANALYTICS ENDP

; =============================================================================
; MODULE 09: SMART MEMORY ADVISOR
; =============================================================================
MODULE_SMART_ADVISOR PROC NEAR
ADV_SUBMENU:
    LEA DX, STR_ADVISOR_TITLE
    CALL DRAW_MODULE_HEADER
    LEA DX, STR_ADV_MENU
    CALL PRINT_STRING

    MOV AH, 08H
    INT 21H
    CMP AL, 27
    JE ADV_EXIT
    CMP AL, '0'
    JE ADV_EXIT

    CMP AL, '1'
    JNE ADV_C2
    CALL EVALUATE_SMART_RULES
    JMP ADV_SUBMENU

ADV_C2:
    CMP AL, '2'
    JNE ADV_C3
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_HELP_TEXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP ADV_SUBMENU

ADV_C3:
    CMP AL, '3'
    JNE ADV_SUBMENU
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_THEORY_TEXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP ADV_SUBMENU

ADV_EXIT:
    RET
MODULE_SMART_ADVISOR ENDP

EVALUATE_SMART_RULES PROC NEAR
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_RULES_HDR
    CALL PRINT_STRING

    ; Rule 1: Utilization
    CMP UTILIZATION_PCT, 80
    JAE ESR_HIGH_UTIL
    CMP UTILIZATION_PCT, 0
    JE ESR_ZERO_UTIL
    LEA DX, STR_RULE1_OK
    CALL PRINT_STRING
    JMP ESR_RULE_2
ESR_HIGH_UTIL:
    LEA DX, STR_RULE1_HIGH
    CALL PRINT_STRING
    JMP ESR_RULE_2
ESR_ZERO_UTIL:
    LEA DX, STR_RULE1_ZERO
    CALL PRINT_STRING

ESR_RULE_2:
    ; Rule 2: Fragmentation
    CMP FREE_BLOCK_COUNT, 1
    JA ESR_WARN_FRAG
    LEA DX, STR_RULE2_CLEAN
    CALL PRINT_STRING
    JMP ESR_RULE_3
ESR_WARN_FRAG:
    LEA DX, STR_RULE2_FRAG
    CALL PRINT_STRING

ESR_RULE_3:
    LEA DX, STR_RULE3_STRAT
    CALL PRINT_STRING

ESR_RULE_4:
    LEA DX, STR_RULE4_PAGING
    CALL PRINT_STRING

    CALL WAIT_KEY_ONLY
    RET
EVALUATE_SMART_RULES ENDP

; =============================================================================
; MODULE 10: GUIDED DEMONSTRATION WALKTHROUGH
; =============================================================================
MODULE_GUIDED_DEMO PROC NEAR
    LEA DX, STR_DEMO_TITLE
    CALL DRAW_MODULE_HEADER

    ; Step 1: Initialize
    LEA DX, STR_DEMO_INTRO
    CALL PRINT_STRING
    CALL INIT_MEMORY_TABLE
    CALL WAIT_KEY_ONLY

    ; Step 2: Allocate P1 (200 KB) First Fit
    LEA DX, STR_DEMO_STEP2
    CALL PRINT_STRING
    MOV REQ_PID, 1
    MOV REQ_SIZE, 200
    MOV REQ_ALGO, 1
    CALL ALGO_FIRST_FIT
    CALL APPLY_BLOCK_ALLOCATION
    CALL PRINT_ALLOCATION_RECEIPT
    CALL WAIT_KEY_ONLY

    ; Step 3: Allocate P2 (100 KB) Best Fit
    LEA DX, STR_DEMO_STEP3
    CALL PRINT_STRING
    MOV REQ_PID, 2
    MOV REQ_SIZE, 100
    MOV REQ_ALGO, 2
    CALL ALGO_BEST_FIT
    CALL APPLY_BLOCK_ALLOCATION
    CALL PRINT_ALLOCATION_RECEIPT
    CALL WAIT_KEY_ONLY

    ; Step 4: Allocate P3 (300 KB) Worst Fit
    LEA DX, STR_DEMO_STEP4
    CALL PRINT_STRING
    MOV REQ_PID, 3
    MOV REQ_SIZE, 300
    MOV REQ_ALGO, 3
    CALL ALGO_WORST_FIT
    CALL APPLY_BLOCK_ALLOCATION
    CALL PRINT_ALLOCATION_RECEIPT
    CALL WAIT_KEY_ONLY

    ; Step 5: Deallocate P2 to create fragmentation hole
    LEA DX, STR_DEMO_STEP5
    CALL PRINT_STRING
    ; Deallocate P2 (Block 1)
    MOV BLOCK_STATUS[1], 0
    MOV BLOCK_PID[1], 0
    DEC NUM_PROCESSES
    CALL COALESCE_ADJACENT_BLOCKS
    CALL UPDATE_MEMORY_STATISTICS
    LEA DX, STR_DEALLOC_SUCCESS
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY

    ; Step 6: Demonstrate External Fragmentation (500 KB fails despite 524 KB free)
    LEA DX, STR_DEMO_STEP6
    CALL PRINT_STRING
    LEA DX, STR_FRAG_RES_EXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY

    ; Step 7: Perform Compaction
    LEA DX, STR_DEMO_STEP7
    CALL PRINT_STRING
    CALL MODULE_COMPACTION

    ; Step 8: Virtual Memory Benchmark
    LEA DX, STR_DEMO_STEP8
    CALL PRINT_STRING
    CALL RUN_PAGE_BENCHMARK

    LEA DX, STR_DEMO_DONE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    RET
MODULE_GUIDED_DEMO ENDP

END MAIN
