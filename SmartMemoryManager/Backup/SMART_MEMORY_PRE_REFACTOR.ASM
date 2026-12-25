; =============================================================================
; SMART MEMORY MANAGER - 8086 ASSEMBLY LANGUAGE IMPLEMENTATION
; Academic Project: Operating Systems & Microprocessor Simulation
; Target Environment: EMU8086 Microprocessor Emulator / DOS 8086 Mode
; Memory Architecture: 1024 KB Variable-Partition Dynamic Allocation
; Page Replacement Algorithms: FIFO, LRU, Optimal (Beladys Min)
; Interface: DOS Text-Mode GUI (80x25, Cyan/White on Blue Theme)
; =============================================================================

.MODEL SMALL
.STACK 400H

; =============================================================================
; DATA SEGMENT
; =============================================================================
.DATA

    ; -------------------------------------------------------------------------
    ; GLOBAL MEMORY MANAGEMENT STATE
    ; -------------------------------------------------------------------------
    TOTAL_MEMORY        DW 1024         ; Total simulated physical RAM in KB
    USED_MEMORY         DW 0            ; Currently allocated memory in KB
    FREE_MEMORY         DW 1024         ; Available free memory in KB
    NUM_PROCESSES       DW 0            ; Number of active allocated processes
    NUM_BLOCKS          DW 1            ; Number of blocks in memory table
    UTILIZATION_PCT     DW 0            ; Dynamic memory utilization percentage

    MAX_BLOCKS          EQU 16          ; Maximum memory blocks supported
    MAX_PROCESSES       EQU 10          ; Maximum concurrent processes

    ; -------------------------------------------------------------------------
    ; MEMORY BLOCK DATA STRUCTURES (Parallel Arrays)
    ; -------------------------------------------------------------------------
    BLOCK_START         DW 16 DUP(0)    ; Starting address of block (0..1023 KB)
    BLOCK_SIZE          DW 16 DUP(0)    ; Size of block in KB
    BLOCK_PID           DB 16 DUP(0)    ; Process ID (1..10, 0 = FREE)
    BLOCK_STATUS        DB 16 DUP(0)    ; 0 = FREE, 1 = ALLOCATED

    ; -------------------------------------------------------------------------
    ; TEMPORARY COMPACTION & ANALYSIS BUFFERS
    ; -------------------------------------------------------------------------
    TEMP_PID            DB 16 DUP(0)    ; Temporary process ID storage
    TEMP_SIZE           DW 16 DUP(0)    ; Temporary block size storage
    LARGEST_FREE        DW 1024         ; Size of largest available free block
    SMALLEST_FREE       DW 1024         ; Size of smallest available free block
    FREE_BLOCK_COUNT    DW 1            ; Number of distinct free blocks
    LARGEST_FREE_BEFORE DW 0            ; Compaction metric: largest before
    LARGEST_FREE_AFTER  DW 0            ; Compaction metric: largest after

    ; -------------------------------------------------------------------------
    ; INTERACTIVE ALLOCATION WORK VARIABLES
    ; -------------------------------------------------------------------------
    REQ_PID             DB 0            ; Requested Process ID (1..10)
    REQ_SIZE            DW 0            ; Requested memory size in KB
    REQ_ALGO            DB 1            ; 1 = First Fit, 2 = Best Fit, 3 = Worst Fit
    CHOSEN_BLOCK        DW 0            ; Selected block index for allocation
    ALLOC_START_ADDR    DW 0            ; Allocated starting address

    ; -------------------------------------------------------------------------
    ; VIRTUAL MEMORY & PAGE REPLACEMENT VARIABLES
    ; -------------------------------------------------------------------------
    MAX_REFS            EQU 20          ; Standard page reference string length
    PAGE_REF_LEN        DW 20           ; Active reference string length
    PAGE_REFS           DB 7, 0, 1, 2, 0, 3, 0, 4, 2, 3, 0, 3, 2, 1, 2, 0, 1, 7, 0, 1

    NUM_FRAMES          DW 3            ; Available physical page frames (3..5)
    MAX_FRAMES          EQU 5           ; Maximum supported frame capacity
    FRAMES              DB 5 DUP(0FFH)  ; Current frame contents (0FFH = empty)
    FRAME_LOAD_TIME     DB 5 DUP(0)     ; FIFO arrival timestamp
    FRAME_LAST_USED     DB 5 DUP(0)     ; LRU last accessed step
    FIFO_PTR            DW 0            ; FIFO circular replacement pointer

    HITS                DW 0            ; Total page hits in current run
    FAULTS              DW 0            ; Total page faults in current run
    HIT_RATIO           DW 0            ; Hit ratio percentage (0..100%)
    FAULT_RATIO         DW 0            ; Fault ratio percentage (0..100%)

    ; Comparative Benchmark Storage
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

    BENCHMARK_RUN       DB 0            ; Flag: 1 if comparative benchmark executed

    ; -------------------------------------------------------------------------
    ; INPUT & UI NAVIGATION VARIABLES
    ; -------------------------------------------------------------------------
    INPUT_VAL           DW 0            ; Parsed numerical input
    INPUT_CHAR          DB 0            ; Last read character
    CANCEL_FLAG         DB 0            ; Flag set if ESC / Cancel requested
    MENU_CHOICE         DB 0            ; Selected submenu option

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MAIN DASHBOARD & BANNER
    ; -------------------------------------------------------------------------
    STR_BORDER_TOP      DB '+==============================================================================+', 13, 10, '$'
    STR_BORDER_DIV      DB '+------------------------------------------------------------------------------+', 13, 10, '$'
    STR_BORDER_BOT      DB '+==============================================================================+', 13, 10, '$'

    STR_MAIN_TITLE      DB '|                 SMART MEMORY MANAGER - 8086 OS SIMULATOR                     |', 13, 10, '$'
    STR_SUB_TITLE       DB '|          Interactive Memory Management & Page Replacement Laboratory         |', 13, 10, '$'

    STR_DASH_HDR        DB '| [LIVE MEMORY DASHBOARD]                                                      |', 13, 10, '$'
    STR_STAT_LINE1_A    DB '|  TOTAL RAM: 1024 KB  |  USED: $', '$'
    STR_STAT_LINE1_B    DB ' KB  |  FREE: $', '$'
    STR_STAT_LINE1_C    DB ' KB  |  UTIL: $', '$'
    STR_STAT_LINE1_D    DB '%       |', 13, 10, '$'

    STR_STAT_LINE2_A    DB '|  ACTIVE PROCESSES: $', '$'
    STR_STAT_LINE2_B    DB ' / 10   |  FREE BLOCKS: $', '$'
    STR_STAT_LINE2_C    DB '   |  MAX CONTIGUOUS: $', '$'
    STR_STAT_LINE2_D    DB ' KB   |', 13, 10, '$'

    STR_MAP_HDR         DB '| [VISUAL MEMORY ALLOCATION MAP]                                               |', 13, 10, '$'
    STR_MAP_PREFIX      DB '|  MAP: $', '$'
    STR_MAP_SUFFIX      DB 13, 10, '$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MAIN MENU CATEGORIES
    ; -------------------------------------------------------------------------
    STR_CAT_HDR         DB '| [SYSTEM CATEGORIES & CONTROL MODULES]                                        |', 13, 10, '$'
    STR_OPT_01          DB '|   [01] Memory Initialization & Allocation Reset                              |', 13, 10, '$'
    STR_OPT_02          DB '|   [02] Memory Allocation Manager (First Fit / Best Fit / Worst Fit)          |', 13, 10, '$'
    STR_OPT_03          DB '|   [03] Process Deallocation & Dynamic Free Block Coalescing                  |', 13, 10, '$'
    STR_OPT_04          DB '|   [04] Memory Map & Allocation Table Visualization                           |', 13, 10, '$'
    STR_OPT_05          DB '|   [05] External & Internal Fragmentation Diagnostic Analyzer                 |', 13, 10, '$'
    STR_OPT_06          DB '|   [06] Memory Compaction Engine & Process Relocation                         |', 13, 10, '$'
    STR_OPT_07          DB '|   [07] Virtual Memory Page Replacement Simulator (FIFO / LRU / OPT)          |', 13, 10, '$'
    STR_OPT_08          DB '|   [08] System Performance Analytics & Graphical Utilization Bar              |', 13, 10, '$'
    STR_OPT_09          DB '|   [09] Smart Memory Advisor, Operating System Theory & Help Center           |', 13, 10, '$'
    STR_OPT_00          DB '|   [00] Exit Simulation Program                                               |', 13, 10, '$'

    STR_MAIN_FOOTER     DB '| Enter Choice [01-09 or 00, or ESC]: $', '$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: PROMPTS & GENERAL FEEDBACK
    ; -------------------------------------------------------------------------
    STR_PRESS_KEY       DB 13, 10, ' Press any key to continue... (or ESC to return)$'
    STR_PRESS_KEY_ONLY  DB 13, 10, ' Press any key to return to menu...$'
    STR_CONFIRM_EXIT    DB 13, 10, ' Are you sure you want to exit Smart Memory Manager? (Y/N): $'
    STR_GOODBYE         DB 13, 10, ' Thank you for using Smart Memory Manager! Goodbye.', 13, 10, '$'
    STR_INVALID_CHOICE  DB 13, 10, ' [!] Invalid selection! Please enter a valid menu option.$'
    STR_OP_CANCELLED    DB 13, 10, ' [*] Operation cancelled by user.$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 01 (INITIALIZATION)
    ; -------------------------------------------------------------------------
    STR_INIT_TITLE      DB '|                 CATEGORY 01: MEMORY SYSTEM INITIALIZATION                   |', 13, 10, '$'
    STR_INIT_WARN       DB 13, 10, ' [!] WARNING: Active process allocations exist in memory!'
                        DB 13, 10, '     Initializing memory will erase all current processes and reset tables.'
                        DB 13, 10, '     Do you confirm memory reset? (Y/N): $'
    STR_INIT_CONFIRM    DB 13, 10, ' Confirm complete reset of 1024 KB Simulated RAM? (Y/N): $'
    STR_INIT_SUCCESS    DB 13, 10, ' [OK] Memory successfully initialized!'
                        DB 13, 10, '      Total Memory  : 1024 KB'
                        DB 13, 10, '      Free Memory   : 1024 KB (Single contiguous block)'
                        DB 13, 10, '      Used Memory   : 0 KB'
                        DB 13, 10, '      Process Count : 0 active processes'
                        DB 13, 10, '      All allocation tables and statistics cleared.', 13, 10, '$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 02 (ALLOCATION)
    ; -------------------------------------------------------------------------
    STR_ALLOC_TITLE     DB '|                   CATEGORY 02: MEMORY ALLOCATION MANAGER                    |', 13, 10, '$'
    STR_ALLOC_MENU_HDR  DB '| Select Memory Placement Strategy:                                            |', 13, 10, '$'
    STR_ALLOC_OPT1      DB '|   [1] First Fit Allocation   (Fastest; selects first suitable block)         |', 13, 10, '$'
    STR_ALLOC_OPT2      DB '|   [2] Best Fit Allocation    (Smallest fit; minimizes leftover fragment)     |', 13, 10, '$'
    STR_ALLOC_OPT3      DB '|   [3] Worst Fit Allocation   (Largest fit; leaves largest leftover space)    |', 13, 10, '$'
    STR_ALLOC_OPT4      DB '|   [4] Allocation Strategy Comparison & Theoretical Guide                     |', 13, 10, '$'
    STR_ALLOC_OPT0      DB '|   [0] Return to Main Menu (or press ESC)                                     |', 13, 10, '$'
    STR_ALLOC_PROMPT    DB '| Enter Allocation Strategy [1-4, 0]: $', '$'

    STR_PROMPT_PID      DB 13, 10, ' Enter Process ID (Integer 1 to 10, 0 to Cancel): $'
    STR_PROMPT_SIZE     DB ' Enter Memory Size in KB (1 to 1024, 0 to Cancel): $'

    STR_ERR_PID_RANGE   DB 13, 10, ' [!] ERROR: Process ID must be between 1 and 10!$'
    STR_ERR_PID_EX_A    DB 13, 10, ' [!] ERROR: Process P$'
    STR_ERR_PID_EX_B    DB ' is already active in memory! Duplicate PID rejected.$'
    STR_ERR_SIZE_RANGE  DB 13, 10, ' [!] ERROR: Memory size must be between 1 and 1024 KB!$'
    STR_ERR_MAX_PROC    DB 13, 10, ' [!] ERROR: Maximum process limit (10) reached! Deallocate first.$'
    STR_ERR_TABLE_FULL  DB 13, 10, ' [!] ERROR: Memory block partition table full (max 16 blocks)!$'
    STR_ERR_NO_MEM      DB 13, 10, ' [!] ERROR: Allocation failed! Insufficient total free memory.$'
    STR_ERR_FRAG_A      DB 13, 10, ' [!] ALLOCATION FAILED DUE TO EXTERNAL FRAGMENTATION!'
                        DB 13, 10, '     Total free memory ($'
    STR_ERR_FRAG_B      DB ' KB) is sufficient for request, but no'
                        DB 13, 10, '     single contiguous free block is large enough ($'
    STR_ERR_FRAG_C      DB ' KB largest).'
                        DB 13, 10, '     [Recommendation] Perform Memory Compaction (Category 06).$'

    STR_RECEIPT_HDR     DB 13, 10, ' +---------------- ALLOCATION SUCCESSFUL ----------------+'
                        DB 13, 10, ' | Process ID              : P$'
    STR_REC_SIZE        DB 13, 10, ' | Memory Size Allocated   : $'
    STR_REC_START       DB ' KB'
                        DB 13, 10, ' | Physical Start Address  : $'
    STR_REC_END         DB ' KB'
                        DB 13, 10, ' | Physical End Address    : $'
    STR_REC_ALGO        DB ' KB'
                        DB 13, 10, ' | Placement Algorithm     : $'
    STR_REC_FREE        DB 13, 10, ' | Remaining Free Memory   : $'
    STR_REC_FOOTER      DB ' KB'
                        DB 13, 10, ' +-------------------------------------------------------+', 13, 10, '$'

    STR_ALGO_FF_NAME    DB 'First Fit$'
    STR_ALGO_BF_NAME    DB 'Best Fit$'
    STR_ALGO_WF_NAME    DB 'Worst Fit$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 03 (DEALLOCATION)
    ; -------------------------------------------------------------------------
    STR_DEALLOC_TITLE   DB '|                 CATEGORY 03: PROCESS DEALLOCATION & COALESCING              |', 13, 10, '$'
    STR_DEALLOC_PROMPT  DB 13, 10, ' Enter Process ID to Deallocate (1 to 10, 0 to Cancel): $'
    STR_DEALLOC_NOT_A   DB 13, 10, ' [!] ERROR: Process P$'
    STR_DEALLOC_NOT_B   DB ' is not allocated in memory!$'
    STR_DEALLOC_SUCC_A  DB 13, 10, ' [OK] Process P$'
    STR_DEALLOC_SUCC_B  DB ' successfully deallocated!'
                        DB 13, 10, '      Freed Space       : $'
    STR_DEALLOC_ADDR    DB ' KB at starting address $'
    STR_DEALLOC_MERGE   DB ' KB.'
                        DB 13, 10, ' [OK] Dynamic Coalescing : Adjacent free blocks merged into contiguous space.'
                        DB 13, 10, '      Total Free Memory : $'
    STR_KB_NEWLINE      DB ' KB.', 13, 10, '$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 04 (MEMORY MAP)
    ; -------------------------------------------------------------------------
    STR_MAP_TITLE       DB '|                   CATEGORY 04: MEMORY MAP & PARTITION TABLE                 |', 13, 10, '$'
    STR_MAP_TABLE_HDR   DB ' +-------+----------+--------+---------+-----------+----------------+'
                        DB 13, 10, ' | BLOCK | START KB | END KB | SIZE KB |  PROCESS  |     STATUS     |'
                        DB 13, 10, ' +-------+----------+--------+---------+-----------+----------------+', 13, 10, '$'
    STR_MAP_TABLE_DIV   DB ' +-------+----------+--------+---------+-----------+----------------+', 13, 10, '$'
    STR_MAP_ROW_PRE     DB ' |   $'
    STR_MAP_COL_SEP     DB '  |   $'
    STR_MAP_COL_SEP2    DB '   |  $'
    STR_MAP_COL_SEP4    DB '    |   $'
    STR_MAP_USED_STR    DB 'ALLOCATED   |$', 13, 10, '$'
    STR_MAP_FREE_STR    DB 'FREE (AVAIL)|$', 13, 10, '$'
    STR_P_PREFIX        DB 'P$'
    STR_FREE_NAME       DB 'FREE$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 05 (FRAGMENTATION)
    ; -------------------------------------------------------------------------
    STR_FRAG_TITLE      DB '|                 CATEGORY 05: FRAGMENTATION DIAGNOSTIC ANALYZER              |', 13, 10, '$'
    STR_FRAG_REPORT_HDR DB 13, 10, ' [MEMORY FRAGMENTATION STATUS REPORT]'
                        DB 13, 10, ' ------------------------------------------------------------------------------$'
    STR_FRAG_TOTAL_RAM  DB 13, 10, '  * Total Memory Capacity        : 1024 KB$'
    STR_FRAG_USED_RAM   DB 13, 10, '  * Current Allocated Memory     : $'
    STR_FRAG_FREE_RAM   DB ' KB'
                        DB 13, 10, '  * Total Free Memory Available  : $'
    STR_FRAG_NUM_FREE   DB ' KB'
                        DB 13, 10, '  * Total Number of Free Blocks  : $'
    STR_FRAG_LARGEST    DB 13, 10, '  * Largest Contiguous Free Block: $'
    STR_FRAG_SMALLEST   DB ' KB'
                        DB 13, 10, '  * Smallest Free Block Size     : $'
    STR_FRAG_KB_END     DB ' KB$'

    STR_EXT_FRAG_NONE   DB 13, 10, 13, 10, ' [OK] EXTERNAL FRAGMENTATION: NONE'
                        DB 13, 10, '      All free memory is currently unified in one contiguous block.$'
    STR_EXT_FRAG_WARN   DB 13, 10, 13, 10, ' [!] EXTERNAL FRAGMENTATION: DETECTED!'
                        DB 13, 10, '      Free memory is divided across multiple separate fragments.'
                        DB 13, 10, '      Allocations smaller than total free memory may fail if they exceed'
                        DB 13, 10, '      the largest contiguous partition size.$'

    STR_FRAG_TEST_PROMPT DB 13, 10, 13, 10, ' Test Allocation Request Against Fragmentation (Enter KB, 0 to skip): $'
    STR_FRAG_TEST_FIT   DB 13, 10, ' [RESULT] Request of $'
    STR_FRAG_TEST_F2A   DB ' KB FITS directly in available free block ($'
    STR_FRAG_TEST_F2B   DB ' KB available).$'
    STR_FRAG_TEST_EXT   DB 13, 10, ' [DEMONSTRATION] EXTERNAL FRAGMENTATION OCCURS!'
                        DB 13, 10, '  -> Requested Size : $'
    STR_FRAG_TEST_EXT2  DB ' KB'
                        DB 13, 10, '  -> Total Free RAM : $'
    STR_FRAG_TEST_EXT3  DB ' KB (Total memory is sufficient!)'
                        DB 13, 10, '  -> Largest Block  : $'
    STR_FRAG_TEST_EXT4  DB ' KB (No single contiguous block is large enough!)'
                        DB 13, 10, '  -> Action Needed  : Run Compaction (Category 06) to merge free blocks.$'
    STR_FRAG_TEST_NO    DB 13, 10, ' [RESULT] Request exceeds total free memory in system.$'

    STR_INT_FRAG_NOTE   DB 13, 10, 13, 10, ' [THEORETICAL NOTE: INTERNAL FRAGMENTATION]'
                        DB 13, 10, '  In this variable-partition simulator, exact block splitting is used,'
                        DB 13, 10, '  resulting in 0 KB internal fragmentation. Internal fragmentation occurs'
                        DB 13, 10, '  only in fixed-size partitioning or page-based paging architectures.$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 06 (COMPACTION)
    ; -------------------------------------------------------------------------
    STR_COMPACT_TITLE   DB '|                 CATEGORY 06: MEMORY COMPACTION & RELOCATION                 |', 13, 10, '$'
    STR_COMPACT_EXEC    DB 13, 10, ' [*] Executing memory compaction algorithm...'
                        DB 13, 10, '     Relocating all active processes to start of physical memory (0000 KB)...'
                        DB 13, 10, '     Coalescing all distributed free fragments into one unified free block...$'
    STR_COMPACT_NO_OP   DB 13, 10, ' [OK] Memory is already fully compacted! Free space is 100% contiguous.$'
    STR_COMPACT_DONE    DB 13, 10, 13, 10, ' [OK] COMPACTION COMPLETED SUCCESSFULLY!'
                        DB 13, 10, ' ------------------------------------------------------------------------------'
                        DB 13, 10, '  * Largest Free Block Before Compaction : $'
    STR_COMP_AFT        DB ' KB'
                        DB 13, 10, '  * Largest Free Block After Compaction  : $'
    STR_COMP_GAIN       DB ' KB'
                        DB 13, 10, '  * Contiguous Usable Memory Gain        : +$'
    STR_COMP_END        DB ' KB'
                        DB 13, 10, '  * External fragmentation has been eliminated (Free Blocks: 1).$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 07 (PAGE REPLACEMENT)
    ; -------------------------------------------------------------------------
    STR_PAGING_TITLE    DB '|              CATEGORY 07: VIRTUAL MEMORY PAGE REPLACEMENT SIMULATOR          |', 13, 10, '$'
    STR_PAGE_MENU_HDR   DB '| Select Virtual Memory Simulation Engine:                                     |', 13, 10, '$'
    STR_PAGE_OPT1       DB '|   [1] FIFO (First-In, First-Out) Page Replacement Algorithm                  |', 13, 10, '$'
    STR_PAGE_OPT2       DB '|   [2] LRU  (Least Recently Used) Page Replacement Algorithm                  |', 13, 10, '$'
    STR_PAGE_OPT3       DB '|   [3] Optimal (OPT / Belady Min) Theoretical Benchmark Algorithm             |', 13, 10, '$'
    STR_PAGE_OPT4       DB '|   [4] Comparative Benchmark (Run FIFO vs LRU vs Optimal Side-by-Side)        |', 13, 10, '$'
    STR_PAGE_OPT5       DB '|   [5] View / Configure Page Reference String and Frame Capacity              |', 13, 10, '$'
    STR_PAGE_OPT0       DB '|   [0] Return to Main Menu (or press ESC)                                     |', 13, 10, '$'
    STR_PAGE_PROMPT     DB '| Enter Page Simulation Option [1-5, 0]: $', '$'

    STR_PAGE_TITLE_FIFO DB ' FIFO (First-In, First-Out) Page Replacement Algorithm', 13, 10, '$'
    STR_PAGE_TITLE_LRU  DB ' LRU  (Least Recently Used) Page Replacement Algorithm', 13, 10, '$'
    STR_PAGE_TITLE_OPT  DB ' Optimal (OPT / Beladys Min) Theoretical Benchmark Algorithm', 13, 10, '$'

    STR_PAGE_REF_INFO   DB 13, 10, ' Current Reference String : 7 0 1 2 0 3 0 4 2 3 0 3 2 1 2 0 1 7 0 1'
                        DB 13, 10, ' Allocated Physical Frames: $'
    STR_PAGE_TRACE_HDR  DB 13, 10, 13, 10, ' STEP | REF | FRAME 1 | FRAME 2 | FRAME 3 | STATUS'
                        DB 13, 10, ' -----+-----+---------+---------+---------+----------------$'
    STR_PAGE_HIT_LBL    DB 'HIT     $'
    STR_PAGE_FAULT_LBL  DB 'FAULT   $'
    STR_PAGE_SUMMARY    DB 13, 10, ' ------------------------------------------------------------------------------'
                        DB 13, 10, ' SIMULATION SUMMARY:'
                        DB 13, 10, '  * Total Page References : 20'
                        DB 13, 10, '  * Total Page Hits       : $'
    STR_PAGE_FAULTS_STR DB 13, 10, '  * Total Page Faults     : $'
    STR_PAGE_HR_STR     DB 13, 10, '  * Page Hit Ratio        : $'
    STR_PAGE_FR_STR     DB '% '
                        DB 13, 10, '  * Page Fault Ratio      : $'
    STR_PCT_END         DB '%$'

    ; Benchmark table
    STR_BENCH_TITLE     DB 13, 10, ' [PAGE REPLACEMENT COMPARATIVE PERFORMANCE BENCHMARK]'
                        DB 13, 10, ' Reference String: 7 0 1 2 0 3 0 4 2 3 0 3 2 1 2 0 1 7 0 1  (Frames: 3)'
                        DB 13, 10, ' +-----------+------------+--------+----------+-----------+------------+'
                        DB 13, 10, ' | ALGORITHM | REFERENCES |  HITS  |  FAULTS  | HIT RATIO | FAULT RATIO|'
                        DB 13, 10, ' +-----------+------------+--------+----------+-----------+------------+$'
    STR_BENCH_DIV       DB 13, 10, ' +-----------+------------+--------+----------+-----------+------------+$'
    STR_BENCH_FIFO      DB 13, 10, ' | FIFO      |     20     |   $'
    STR_BENCH_LRU       DB 13, 10, ' | LRU       |     20     |   $'
    STR_BENCH_OPT       DB 13, 10, ' | OPTIMAL   |     20     |   $'
    STR_BENCH_SEP1      DB '    |    $'
    STR_BENCH_SEP2      DB '    |    $'
    STR_BENCH_SEP3      DB '%   |    $'
    STR_BENCH_SEP4      DB '%   |$'

    STR_BENCH_ANALYSIS  DB 13, 10, 13, 10, ' [BENCHMARK ANALYTICAL FINDINGS]'
                        DB 13, 10, '  1. OPTIMAL algorithm achieves highest hit ratio, establishing the theoretical'
                        DB 13, 10, '     upper limit (requires offline knowledge of future page requests).'
                        DB 13, 10, '  2. LRU approximates Optimal by exploiting temporal locality of reference'
                        DB 13, 10, '     and typically matches or outperforms FIFO without Belady Anomaly.'
                        DB 13, 10, '  3. FIFO is simple to implement but susceptible to suboptimal replacements.$'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 08 (PERFORMANCE ANALYTICS)
    ; -------------------------------------------------------------------------
    STR_ANALYTICS_TITLE DB '|                 CATEGORY 08: SYSTEM PERFORMANCE ANALYTICS                   |', 13, 10, '$'
    STR_AN_MEM_HDR      DB 13, 10, ' [PHYSICAL MEMORY DISTRIBUTION & CONSUMPTION]'
                        DB 13, 10, ' ------------------------------------------------------------------------------$'
    STR_AN_RAM_BAR_PRE  DB 13, 10, '  RAM UTILIZATION BAR [0% - 100%]:'
                        DB 13, 10, '  [$', '$'
    STR_AN_RAM_BAR_POST DB '] $'
    STR_AN_PCT_SIGN     DB '% Allocated', 13, 10, '$'

    STR_AN_EFFICIENCY   DB 13, 10, '  * Memory Allocation Efficiency: $'
    STR_AN_FRAG_INDEX   DB 13, 10, '  * Partition Fragmentation Count: $'
    STR_AN_AVG_BLOCK    DB 13, 10, '  * Average Process Size         : $'

    ; -------------------------------------------------------------------------
    ; DISPLAY STRINGS: MODULE 09 (SMART ADVISOR & HELP)
    ; -------------------------------------------------------------------------
    STR_ADVISOR_TITLE   DB '|            CATEGORY 09: SMART MEMORY ADVISOR, THEORY & HELP CENTER          |', 13, 10, '$'
    STR_ADV_MENU_HDR    DB '| Select Knowledge & Advisory Service:                                         |', 13, 10, '$'
    STR_ADV_OPT1        DB '|   [1] Live Rule-Based Memory Diagnostic Advisor                              |', 13, 10, '$'
    STR_ADV_OPT2        DB '|   [2] User Navigation Guide, Keyboard Shortcuts & Help                       |', 13, 10, '$'
    STR_ADV_OPT3        DB '|   [3] Operating System Memory Management Algorithms & Formulas               |', 13, 10, '$'
    STR_ADV_OPT0        DB '|   [0] Return to Main Menu (or press ESC)                                     |', 13, 10, '$'
    STR_ADV_PROMPT      DB '| Enter Advisor Option [1-3, 0]: $', '$'

    STR_RULE_HDR        DB 13, 10, ' [LIVE RULE-BASED MEMORY DIAGNOSTIC EVALUATION]'
                        DB 13, 10, ' ------------------------------------------------------------------------------$'
    STR_RULE_1_HIGH_A   DB 13, 10, ' [RULE 1 - HIGH UTILIZATION ALERT]'
                        DB 13, 10, '  STATUS: CRITICAL! Memory utilization is >= 80% ($'
    STR_RULE_1_HIGH_B   DB '%).'
                        DB 13, 10, '  ADVICE: System memory pressure is severe. Recommend deallocating dormant'
                        DB 13, 10, '          processes before allocating new memory tasks.$'

    STR_RULE_1_NORM_A   DB 13, 10, ' [RULE 1 - UTILIZATION CHECK]'
                        DB 13, 10, '  STATUS: HEALTHY. Current utilization is $'
    STR_RULE_1_NORM_B   DB '%'
                        DB 13, 10, '  ADVICE: Sufficient buffer space exists for routine process workloads.$'

    STR_RULE_1_EMPTY    DB 13, 10, ' [RULE 1 - SYSTEM STATE]'
                        DB 13, 10, '  STATUS: IDLE. Memory is currently empty (1024 KB free, 0% used).'
                        DB 13, 10, '  ADVICE: Ready for new process allocations.$'

    STR_RULE_2_FRAG_A   DB 13, 10, 13, 10, ' [RULE 2 - FRAGMENTATION ADVISORY]'
                        DB 13, 10, '  STATUS: EXTERNAL FRAGMENTATION DETECTED!'
                        DB 13, 10, '          Free RAM is fractured into $'
    STR_RULE_2_FRAG_B   DB ' separate blocks.'
                        DB 13, 10, '  ADVICE: Total free memory is $'
    STR_RULE_2_FRAG_C   DB ' KB, but largest contiguous block is only'
                        DB 13, 10, '          $'
    STR_RULE_2_FRAG_D   DB ' KB. Run Compaction (Option 06) to consolidate free space!$'

    STR_RULE_2_CLEAN    DB 13, 10, 13, 10, ' [RULE 2 - CONTIGUITY CHECK]'
                        DB 13, 10, '  STATUS: OPTIMAL CONTIGUITY. Free memory is completely unified (1 block).'
                        DB 13, 10, '  ADVICE: No compaction required at this time.$'

    STR_RULE_3_LOW_A    DB 13, 10, 13, 10, ' [RULE 3 - LOW FREE MEMORY WARNING]'
                        DB 13, 10, '  STATUS: LOW FREE MEMORY (< 150 KB available: $'
    STR_RULE_3_LOW_B    DB ' KB remaining).'
                        DB 13, 10, '  ADVICE: Subsequent process allocations may fail due to capacity limits.$'

    STR_RULE_4_P_A      DB 13, 10, 13, 10, ' [RULE 4 - VIRTUAL MEMORY REPLACEMENT INSIGHT]'
                        DB 13, 10, '  STATUS: Virtual memory benchmark has been evaluated.'
                        DB 13, 10, '  ADVICE: Optimal achieved $'
    STR_RULE_4_P_B      DB '% hit ratio vs LRU ($'
    STR_RULE_4_P_C      DB '%) and FIFO ($'
    STR_RULE_4_P_D      DB '%). Increasing physical frame allocation reduces page fault rate.$'

    STR_RULE_4_NOPAGE   DB 13, 10, 13, 10, ' [RULE 4 - VIRTUAL MEMORY RECOMMENDATION]'
                        DB 13, 10, '  ADVICE: Run Category 07 (Option 4) to benchmark page replacement algorithms'
                        DB 13, 10, '          and measure temporal locality efficiency for your workload.$'

    ; Help strings
    STR_HELP_TEXT       DB 13, 10, ' [SMART MEMORY MANAGER - USER INSTRUCTIONS & NAVIGATION GUIDE]'
                        DB 13, 10, ' ------------------------------------------------------------------------------'
                        DB 13, 10, '  1. NAVIGATION: Enter category numbers (01-09) from Main Menu and press ENTER.'
                        DB 13, 10, '     Single digit entry (1-9) is also accepted for swift workflow.'
                        DB 13, 10, '  2. ESCAPE KEY: Press ESC (Escape) or enter 0 at any prompt to cancel'
                        DB 13, 10, '     the current operation and return safely to the parent menu.'
                        DB 13, 10, '  3. NUMERIC INPUT: Numbers are typed using digits 0-9. Backspace is supported'
                        DB 13, 10, '     to correct typing mistakes.'
                        DB 13, 10, '  4. CONFIRMATION: Critical operations (Reset, Exit) prompt for explicit (Y/N)'
                        DB 13, 10, '     confirmation to prevent accidental data loss.'
                        DB 13, 10, '  5. LIVE UPDATES: The Memory Dashboard at the top updates automatically'
                        DB 13, 10, '     after every allocation, deallocation, compaction and reset.$'

    ; Theory strings
    STR_THEORY_TEXT     DB 13, 10, ' [OPERATING SYSTEMS MEMORY MANAGEMENT THEORY & FORMULAS]'
                        DB 13, 10, ' ------------------------------------------------------------------------------'
                        DB 13, 10, '  * FIRST FIT : Scans memory from start; allocates first block with size >= req.'
                        DB 13, 10, '                Complexity: O(N) search; fast, minimal overhead.'
                        DB 13, 10, '  * BEST FIT  : Scans entire table; allocates smallest block with size >= req.'
                        DB 13, 10, '                Minimizes leftover fragment; creates tiny external fragments.'
                        DB 13, 10, '  * WORST FIT : Allocates largest available block; produces large leftover'
                        DB 13, 10, '                remnants but quickly degrades large contiguous spaces.'
                        DB 13, 10, '  * COMPACTION: Shifts active partitions to eliminate external fragmentation.'
                        DB 13, 10, '  * HIT RATIO : (Total Page Hits * 100) / Total Page References (%)'
                        DB 13, 10, '  * FAULT RATIO: (Total Page Faults * 100) / Total Page References (%)$'

; =============================================================================
; CODE SEGMENT
; =============================================================================
.CODE

; -----------------------------------------------------------------------------
; MAIN PROGRAM ENTRY POINT
; -----------------------------------------------------------------------------
MAIN PROC
    MOV AX, @DATA
    MOV DS, AX
    MOV ES, AX

    ; Initialize Memory to 1024 KB single free partition
    CALL INIT_MEMORY_TABLE

MAIN_DASHBOARD_LOOP:
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    CALL DRAW_VISUAL_MAP_BAR
    CALL DRAW_MAIN_MENU_OPTIONS

    ; Prompt for user category choice (01-09, 00, or ESC)
    CALL PROMPT_MAIN_CHOICE

    ; Check ESC key (ASCII 27)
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
    JNE INVALID_MAIN_CHOICE
    CALL MODULE_SMART_ADVISOR
    JMP MAIN_DASHBOARD_LOOP

INVALID_MAIN_CHOICE:
    LEA DX, STR_INVALID_CHOICE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP MAIN_DASHBOARD_LOOP

MAIN ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: INIT_MEMORY_TABLE
; Sets 1024 KB total memory, 1 block free at start 0, size 1024, pid 0, status 0
; -----------------------------------------------------------------------------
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

    ; Block 0 setup
    MOV BLOCK_START[0], 0
    MOV BLOCK_SIZE[0], 1024
    MOV BLOCK_PID[0], 0
    MOV BLOCK_STATUS[0], 0

    ; Clear remaining block slots
    MOV CX, 15
    MOV BX, 1
CLEAR_SLOTS_LOOP:
    MOV DI, BX
    SHL DI, 1
    MOV BLOCK_START[DI], 0
    MOV BLOCK_SIZE[DI], 0
    MOV BLOCK_PID[BX], 0
    MOV BLOCK_STATUS[BX], 0
    INC BX
    LOOP CLEAR_SLOTS_LOOP

    POP DI
    POP CX
    POP BX
    POP AX
    RET
INIT_MEMORY_TABLE ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: UPDATE_MEMORY_STATISTICS
; Recalculates USED, FREE, UTILIZATION, LARGEST_FREE, SMALLEST_FREE, FREE_COUNT
; -----------------------------------------------------------------------------
UPDATE_MEMORY_STATISTICS PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV USED_MEMORY, 0
    MOV FREE_MEMORY, 0
    MOV NUM_PROCESSES, 0
    MOV FREE_BLOCK_COUNT, 0
    MOV LARGEST_FREE, 0
    MOV SMALLEST_FREE, 1024

    MOV CX, NUM_BLOCKS
    CMP CX, 0
    JE STATS_DONE

    MOV BX, 0
STATS_LOOP:
    MOV SI, BX
    SHL SI, 1               ; Word index for START and SIZE
    MOV DI, BX              ; Byte index for PID and STATUS

    CMP BLOCK_STATUS[DI], 1
    JE STAT_IS_ALLOCATED

    ; Block is FREE
    INC FREE_BLOCK_COUNT
    MOV AX, BLOCK_SIZE[SI]
    ADD FREE_MEMORY, AX

    ; Check largest free
    CMP AX, LARGEST_FREE
    JBE CHECK_SMALLEST
    MOV LARGEST_FREE, AX

CHECK_SMALLEST:
    CMP AX, SMALLEST_FREE
    JAE STAT_NEXT_BLOCK
    MOV SMALLEST_FREE, AX
    JMP STAT_NEXT_BLOCK

STAT_IS_ALLOCATED:
    INC NUM_PROCESSES
    MOV AX, BLOCK_SIZE[SI]
    ADD USED_MEMORY, AX

STAT_NEXT_BLOCK:
    INC BX
    LOOP STATS_LOOP

    ; If no free blocks exist, reset smallest free to 0
    CMP FREE_BLOCK_COUNT, 0
    JNE CALC_UTILIZATION
    MOV SMALLEST_FREE, 0

CALC_UTILIZATION:
    ; UTILIZATION_PCT = (USED_MEMORY * 100) / 1024
    MOV AX, USED_MEMORY
    MOV BX, 100
    MUL BX                  ; DX:AX = USED_MEMORY * 100
    MOV BX, 1024
    DIV BX                  ; AX = Quotient (0..100)
    MOV UTILIZATION_PCT, AX

STATS_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
UPDATE_MEMORY_STATISTICS ENDP

; =============================================================================
; GUI & DISPLAY PROCEDURES
; =============================================================================

; -----------------------------------------------------------------------------
; PROCEDURE: CLEAR_SCREEN_BLUE
; Fills screen with 80x25 text mode, attribute 1Fh (Bright White on Blue)
; -----------------------------------------------------------------------------
CLEAR_SCREEN_BLUE PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    ; Set video mode 03h (80x25 16-color text)
    MOV AX, 0003H
    INT 10H

    ; Scroll entire active screen with Blue background (1Fh)
    MOV AX, 0600H
    MOV BH, 1FH             ; White on Blue
    MOV CX, 0000H           ; Row 0, Col 0
    MOV DX, 184FH           ; Row 24, Col 79
    INT 10H

    ; Set cursor to row 0, col 0
    MOV AH, 02H
    MOV BH, 00H
    MOV DX, 0000H
    INT 10H

    POP DX
    POP CX
    POP BX
    POP AX
    RET
CLEAR_SCREEN_BLUE ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: DRAW_HDR_BANNER
; -----------------------------------------------------------------------------
DRAW_HDR_BANNER PROC NEAR
    PUSH DX
    LEA DX, STR_BORDER_TOP
    CALL PRINT_STRING
    LEA DX, STR_MAIN_TITLE
    CALL PRINT_STRING
    LEA DX, STR_SUB_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING
    POP DX
    RET
DRAW_HDR_BANNER ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: DRAW_DASHBOARD_STATS
; Prints live RAM statistics table in header
; -----------------------------------------------------------------------------
DRAW_DASHBOARD_STATS PROC NEAR
    PUSH AX
    PUSH DX

    CALL UPDATE_MEMORY_STATISTICS

    LEA DX, STR_DASH_HDR
    CALL PRINT_STRING

    ; Line 1: Total, Used, Free, Utilization
    LEA DX, STR_STAT_LINE1_A
    CALL PRINT_STRING
    MOV AX, USED_MEMORY
    CALL PRINT_NUM_PAD4
    LEA DX, STR_STAT_LINE1_B
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM_PAD4
    LEA DX, STR_STAT_LINE1_C
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM_PAD2
    LEA DX, STR_STAT_LINE1_D
    CALL PRINT_STRING

    ; Line 2: Processes, Free Blocks, Max Contiguous
    LEA DX, STR_STAT_LINE2_A
    CALL PRINT_STRING
    MOV AX, NUM_PROCESSES
    CALL PRINT_NUM_PAD2
    LEA DX, STR_STAT_LINE2_B
    CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM_PAD2
    LEA DX, STR_STAT_LINE2_C
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM_PAD4
    LEA DX, STR_STAT_LINE2_D
    CALL PRINT_STRING

    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    POP DX
    POP AX
    RET
DRAW_DASHBOARD_STATS ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: DRAW_VISUAL_MAP_BAR
; Draws dynamic block representation bar: e.g. [P1:100K][FREE:200K][P2:300K]
; -----------------------------------------------------------------------------
DRAW_VISUAL_MAP_BAR PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    LEA DX, STR_MAP_HDR
    CALL PRINT_STRING

    LEA DX, STR_MAP_PREFIX
    CALL PRINT_STRING

    MOV CX, NUM_BLOCKS
    CMP CX, 0
    JE MAP_BAR_END

    MOV BX, 0
MAP_BAR_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    MOV DL, '['
    CALL PRINT_CHAR

    CMP BLOCK_STATUS[DI], 1
    JE MAP_BAR_ALLOC

    ; Free block
    MOV DL, 'F'
    CALL PRINT_CHAR
    MOV DL, 'R'
    CALL PRINT_CHAR
    MOV DL, 'E'
    CALL PRINT_CHAR
    MOV DL, 'E'
    CALL PRINT_CHAR
    JMP MAP_BAR_SIZE

MAP_BAR_ALLOC:
    MOV DL, 'P'
    CALL PRINT_CHAR
    MOV AL, BLOCK_PID[DI]
    XOR AH, AH
    CALL PRINT_NUM

MAP_BAR_SIZE:
    MOV DL, ':'
    CALL PRINT_CHAR
    MOV AX, BLOCK_SIZE[SI]
    CALL PRINT_NUM
    MOV DL, 'K'
    CALL PRINT_CHAR
    MOV DL, ']'
    CALL PRINT_CHAR

    INC BX
    CMP BX, CX
    JAE MAP_BAR_END

    MOV DL, ' '
    CALL PRINT_CHAR
    JMP MAP_BAR_LOOP

MAP_BAR_END:
    LEA DX, STR_MAP_SUFFIX
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
DRAW_VISUAL_MAP_BAR ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: DRAW_MAIN_MENU_OPTIONS
; -----------------------------------------------------------------------------
DRAW_MAIN_MENU_OPTIONS PROC NEAR
    PUSH DX
    LEA DX, STR_CAT_HDR
    CALL PRINT_STRING
    LEA DX, STR_OPT_01
    CALL PRINT_STRING
    LEA DX, STR_OPT_02
    CALL PRINT_STRING
    LEA DX, STR_OPT_03
    CALL PRINT_STRING
    LEA DX, STR_OPT_04
    CALL PRINT_STRING
    LEA DX, STR_OPT_05
    CALL PRINT_STRING
    LEA DX, STR_OPT_06
    CALL PRINT_STRING
    LEA DX, STR_OPT_07
    CALL PRINT_STRING
    LEA DX, STR_OPT_08
    CALL PRINT_STRING
    LEA DX, STR_OPT_09
    CALL PRINT_STRING
    LEA DX, STR_OPT_00
    CALL PRINT_STRING
    LEA DX, STR_BORDER_BOT
    CALL PRINT_STRING
    POP DX
    RET
DRAW_MAIN_MENU_OPTIONS ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PROMPT_MAIN_CHOICE
; Reads 1 or 2 character choice (e.g. '1' or '01', '0' or '00', or ESC)
; Output: MENU_CHOICE (0..9), CANCEL_FLAG (1 if ESC pressed)
; -----------------------------------------------------------------------------
PROMPT_MAIN_CHOICE PROC NEAR
    PUSH AX
    PUSH BX
    PUSH DX

    LEA DX, STR_MAIN_FOOTER
    CALL PRINT_STRING

    MOV CANCEL_FLAG, 0
    MOV MENU_CHOICE, 0FFH

    ; Read first character
    MOV AH, 08H             ; No echo input first to inspect character
    INT 21H

    ; Check ESC (27)
    CMP AL, 27
    JNE CHECK_FIRST_CHAR
    MOV CANCEL_FLAG, 1
    JMP PROMPT_CHOICE_DONE

CHECK_FIRST_CHAR:
    ; If '0', could be '0' or '01'-'09' or '00'
    CMP AL, '0'
    JNE CHECK_SINGLE_DIGIT

    ; Echo '0'
    MOV DL, '0'
    CALL PRINT_CHAR

    ; Read second character
    MOV AH, 08H
    INT 21H

    CMP AL, 27
    JNE CHECK_SECOND_CHAR
    MOV CANCEL_FLAG, 1
    JMP PROMPT_CHOICE_DONE

CHECK_SECOND_CHAR:
    CMP AL, 13              ; Enter pressed right after '0'
    JE ENTER_AFTER_ZERO

    ; Echo second char
    MOV DL, AL
    CALL PRINT_CHAR

    CMP AL, '0'
    JB INVALID_INPUT_CHAR
    CMP AL, '9'
    JA INVALID_INPUT_CHAR

    SUB AL, '0'
    MOV MENU_CHOICE, AL
    JMP PROMPT_CHOICE_DONE

ENTER_AFTER_ZERO:
    MOV MENU_CHOICE, 0
    JMP PROMPT_CHOICE_DONE

CHECK_SINGLE_DIGIT:
    CMP AL, '1'
    JB INVALID_INPUT_CHAR
    CMP AL, '9'
    JA INVALID_INPUT_CHAR

    ; Valid digit 1-9 entered directly
    MOV DL, AL
    CALL PRINT_CHAR

    SUB AL, '0'
    MOV MENU_CHOICE, AL
    JMP PROMPT_CHOICE_DONE

INVALID_INPUT_CHAR:
    MOV MENU_CHOICE, 0FFH

PROMPT_CHOICE_DONE:
    POP DX
    POP BX
    POP AX
    RET
PROMPT_MAIN_CHOICE ENDP

; =============================================================================
; REUSABLE UTILITY & INPUT PROCEDURES
; =============================================================================

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_STRING
; Prints $-terminated string pointed by DX via INT 21H, AH=09H
; -----------------------------------------------------------------------------
PRINT_STRING PROC NEAR
    PUSH AX
    MOV AH, 09H
    INT 21H
    POP AX
    RET
PRINT_STRING ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_CHAR
; Prints character in DL via INT 21H, AH=02H
; -----------------------------------------------------------------------------
PRINT_CHAR PROC NEAR
    PUSH AX
    MOV AH, 02H
    INT 21H
    POP AX
    RET
PRINT_CHAR ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_NEWLINE
; -----------------------------------------------------------------------------
PRINT_NEWLINE PROC NEAR
    PUSH DX
    MOV DL, 13
    CALL PRINT_CHAR
    MOV DL, 10
    CALL PRINT_CHAR
    POP DX
    RET
PRINT_NEWLINE ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_NUM
; Prints 16-bit unsigned integer in AX in decimal
; -----------------------------------------------------------------------------
PRINT_NUM PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    CMP AX, 0
    JNE PN_CONVERT
    MOV DL, '0'
    CALL PRINT_CHAR
    JMP PN_DONE

PN_CONVERT:
    XOR CX, CX              ; Counter for digits
    MOV BX, 10

PN_DIV_LOOP:
    XOR DX, DX
    DIV BX                  ; AX = quotient, DX = remainder
    PUSH DX                 ; Push digit (0..9)
    INC CX
    CMP AX, 0
    JNE PN_DIV_LOOP

PN_PRINT_LOOP:
    POP DX
    ADD DL, '0'
    CALL PRINT_CHAR
    LOOP PN_PRINT_LOOP

PN_DONE:
    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_NUM ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_NUM_PAD4
; Prints 16-bit number in AX padded to 4 characters (e.g. " 100", "1024")
; -----------------------------------------------------------------------------
PRINT_NUM_PAD4 PROC NEAR
    PUSH AX
    PUSH BX
    PUSH DX

    CMP AX, 10
    JAE PN4_CHECK100
    MOV DL, ' '
    CALL PRINT_CHAR
    CALL PRINT_CHAR
    CALL PRINT_CHAR
    JMP PN4_PRINT

PN4_CHECK100:
    CMP AX, 100
    JAE PN4_CHECK1000
    MOV DL, ' '
    CALL PRINT_CHAR
    CALL PRINT_CHAR
    JMP PN4_PRINT

PN4_CHECK1000:
    CMP AX, 1000
    JAE PN4_PRINT
    MOV DL, ' '
    CALL PRINT_CHAR

PN4_PRINT:
    CALL PRINT_NUM

    POP DX
    POP BX
    POP AX
    RET
PRINT_NUM_PAD4 ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_NUM_PAD2
; Prints 16-bit number in AX padded to 2 characters (e.g. " 5", "10")
; -----------------------------------------------------------------------------
PRINT_NUM_PAD2 PROC NEAR
    PUSH AX
    PUSH DX

    CMP AX, 10
    JAE PN2_PRINT
    MOV DL, ' '
    CALL PRINT_CHAR

PN2_PRINT:
    CALL PRINT_NUM

    POP DX
    POP AX
    RET
PRINT_NUM_PAD2 ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: WAIT_KEY_ONLY
; -----------------------------------------------------------------------------
WAIT_KEY_ONLY PROC NEAR
    PUSH AX
    PUSH DX
    LEA DX, STR_PRESS_KEY_ONLY
    CALL PRINT_STRING
    MOV AH, 08H
    INT 21H
    POP DX
    POP AX
    RET
WAIT_KEY_ONLY ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: WAIT_KEY_OR_ESC
; Waits for key. Returns AL = ASCII code. CANCEL_FLAG = 1 if ESC pressed.
; -----------------------------------------------------------------------------
WAIT_KEY_OR_ESC PROC NEAR
    PUSH DX
    LEA DX, STR_PRESS_KEY
    CALL PRINT_STRING
    MOV AH, 08H
    INT 21H
    CMP AL, 27
    JNE WK_NOT_ESC
    MOV CANCEL_FLAG, 1
    JMP WK_DONE
WK_NOT_ESC:
    MOV CANCEL_FLAG, 0
WK_DONE:
    POP DX
    RET
WAIT_KEY_OR_ESC ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: READ_NUMBER
; Interactively reads an integer from user. Supports Backspace & ESC.
; Output: AX = numerical value, CANCEL_FLAG = 1 if ESC pressed or 0 entered.
; -----------------------------------------------------------------------------
READ_NUMBER PROC NEAR
    PUSH BX
    PUSH CX
    PUSH DX

    MOV INPUT_VAL, 0
    MOV CANCEL_FLAG, 0
    XOR CX, CX              ; Digit count

RN_KEY_LOOP:
    MOV AH, 08H             ; Read without auto-echo so we handle backspace/ESC
    INT 21H

    ; Check ESC (27)
    CMP AL, 27
    JNE RN_CHECK_ENTER
    MOV CANCEL_FLAG, 1
    JMP RN_FINISH

RN_CHECK_ENTER:
    CMP AL, 13              ; Enter key
    JNE RN_CHECK_BACKSPACE
    CMP CX, 0
    JE RN_KEY_LOOP          ; Ignore empty enter
    JMP RN_FINISH

RN_CHECK_BACKSPACE:
    CMP AL, 8
    JNE RN_CHECK_DIGIT
    CMP CX, 0
    JE RN_KEY_LOOP          ; Nothing to backspace

    ; Erase digit from screen
    MOV DL, 8
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, 8
    CALL PRINT_CHAR

    ; Divide current value by 10
    MOV AX, INPUT_VAL
    XOR DX, DX
    MOV BX, 10
    DIV BX
    MOV INPUT_VAL, AX
    DEC CX
    JMP RN_KEY_LOOP

RN_CHECK_DIGIT:
    CMP AL, '0'
    JB RN_KEY_LOOP
    CMP AL, '9'
    JA RN_KEY_LOOP

    ; Limit to 4 digits (max 1024)
    CMP CX, 4
    JAE RN_KEY_LOOP

    ; Echo valid digit
    MOV DL, AL
    CALL PRINT_CHAR

    SUB AL, '0'
    XOR AH, AH
    PUSH AX                 ; Save digit

    ; INPUT_VAL = INPUT_VAL * 10 + digit
    MOV AX, INPUT_VAL
    MOV BX, 10
    MUL BX
    POP BX                  ; Retrieve digit
    ADD AX, BX
    MOV INPUT_VAL, AX
    INC CX
    JMP RN_KEY_LOOP

RN_FINISH:
    CALL PRINT_NEWLINE
    MOV AX, INPUT_VAL
    CMP AX, 0
    JNE RN_EXIT
    MOV CANCEL_FLAG, 1      ; Entering 0 also acts as cancel

RN_EXIT:
    POP DX
    POP CX
    POP BX
    RET
READ_NUMBER ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: CONFIRM_YES_NO
; Prompts user (Y/N). Returns AL = 'Y' or 'N' (or CANCEL_FLAG = 1 if ESC/N)
; -----------------------------------------------------------------------------
CONFIRM_YES_NO PROC NEAR
    PUSH DX

CYN_LOOP:
    MOV AH, 08H
    INT 21H

    CMP AL, 27              ; ESC
    JE CYN_NO

    CMP AL, 'y'
    JE CYN_YES
    CMP AL, 'Y'
    JE CYN_YES

    CMP AL, 'n'
    JE CYN_NO
    CMP AL, 'N'
    JE CYN_NO

    JMP CYN_LOOP

CYN_YES:
    MOV DL, 'Y'
    CALL PRINT_CHAR
    CALL PRINT_NEWLINE
    MOV AL, 'Y'
    MOV CANCEL_FLAG, 0
    JMP CYN_DONE

CYN_NO:
    MOV DL, 'N'
    CALL PRINT_CHAR
    CALL PRINT_NEWLINE
    MOV AL, 'N'
    MOV CANCEL_FLAG, 1

CYN_DONE:
    POP DX
    RET
CONFIRM_YES_NO ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: CONFIRM_EXIT_PROC
; -----------------------------------------------------------------------------
CONFIRM_EXIT_PROC PROC NEAR
    PUSH AX
    PUSH DX

    LEA DX, STR_CONFIRM_EXIT
    CALL PRINT_STRING

    CALL CONFIRM_YES_NO
    CMP AL, 'Y'
    JNE CEP_CANCEL

    ; User confirmed exit
    LEA DX, STR_GOODBYE
    CALL PRINT_STRING
    MOV AX, 4C00H
    INT 21H

CEP_CANCEL:
    POP DX
    POP AX
    RET
CONFIRM_EXIT_PROC ENDP

; =============================================================================
; MODULE 01: MEMORY INITIALIZATION
; =============================================================================
MODULE_INITIALIZE PROC NEAR
    PUSH AX
    PUSH DX

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_INIT_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    ; Check if active processes exist
    CMP NUM_PROCESSES, 0
    JE MI_NO_WARN

    ; Warning prompt
    LEA DX, STR_INIT_WARN
    CALL PRINT_STRING
    CALL CONFIRM_YES_NO
    CMP AL, 'Y'
    JNE MI_CANCELLED
    JMP MI_DO_RESET

MI_NO_WARN:
    LEA DX, STR_INIT_CONFIRM
    CALL PRINT_STRING
    CALL CONFIRM_YES_NO
    CMP AL, 'Y'
    JNE MI_CANCELLED

MI_DO_RESET:
    CALL INIT_MEMORY_TABLE
    LEA DX, STR_INIT_SUCCESS
    CALL PRINT_STRING
    JMP MI_WAIT

MI_CANCELLED:
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING

MI_WAIT:
    CALL WAIT_KEY_ONLY

    POP DX
    POP AX
    RET
MODULE_INITIALIZE ENDP

; =============================================================================
; MODULE 02: MEMORY ALLOCATION MANAGER
; =============================================================================
MODULE_ALLOCATION PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

ALLOC_SUBMENU_LOOP:
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_ALLOC_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING
    LEA DX, STR_ALLOC_MENU_HDR
    CALL PRINT_STRING
    LEA DX, STR_ALLOC_OPT1
    CALL PRINT_STRING
    LEA DX, STR_ALLOC_OPT2
    CALL PRINT_STRING
    LEA DX, STR_ALLOC_OPT3
    CALL PRINT_STRING
    LEA DX, STR_ALLOC_OPT4
    CALL PRINT_STRING
    LEA DX, STR_ALLOC_OPT0
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    LEA DX, STR_ALLOC_PROMPT
    CALL PRINT_STRING

    ; Read allocation algorithm option
    MOV AH, 08H
    INT 21H

    CMP AL, 27              ; ESC
    JE ALLOC_EXIT_SUBMENU
    CMP AL, '0'
    JE ALLOC_EXIT_SUBMENU

    CMP AL, '4'
    JNE CHECK_ALLOC_ALGO
    ; Show Theory Guide
    CALL SHOW_ALLOCATION_GUIDE
    JMP ALLOC_SUBMENU_LOOP

CHECK_ALLOC_ALGO:
    CMP AL, '1'
    JB ALLOC_INVALID_CHOICE
    CMP AL, '3'
    JA ALLOC_INVALID_CHOICE

    ; Echo selection
    MOV DL, AL
    CALL PRINT_CHAR
    CALL PRINT_NEWLINE

    SUB AL, '0'
    MOV REQ_ALGO, AL        ; 1 = First Fit, 2 = Best Fit, 3 = Worst Fit

    ; Perform interactive allocation
    CALL EXECUTE_ALLOCATION_FLOW
    JMP ALLOC_SUBMENU_LOOP

ALLOC_INVALID_CHOICE:
    LEA DX, STR_INVALID_CHOICE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP ALLOC_SUBMENU_LOOP

ALLOC_EXIT_SUBMENU:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_ALLOCATION ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: EXECUTE_ALLOCATION_FLOW
; Prompts for PID & Size, validates, executes algorithm, updates structures
; -----------------------------------------------------------------------------
EXECUTE_ALLOCATION_FLOW PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    ; Check maximum process capacity
    CMP NUM_PROCESSES, MAX_PROCESSES
    JB EAF_CHECK_TABLE_CAP
    LEA DX, STR_ERR_MAX_PROC
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_CHECK_TABLE_CAP:
    ; Need room for split: if NUM_BLOCKS >= MAX_BLOCKS, reject
    CMP NUM_BLOCKS, MAX_BLOCKS
    JB EAF_PROMPT_PID
    LEA DX, STR_ERR_TABLE_FULL
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_PROMPT_PID:
    LEA DX, STR_PROMPT_PID
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JNE EAF_CHECK_PID_VAL
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_CHECK_PID_VAL:
    CMP AX, 1
    JB EAF_PID_ERR
    CMP AX, 10
    JA EAF_PID_ERR
    MOV REQ_PID, AL

    ; Validate duplicate PID
    MOV CX, NUM_BLOCKS
    MOV BX, 0
EAF_DUP_LOOP:
    CMP BLOCK_STATUS[BX], 1
    JNE EAF_DUP_NEXT
    MOV AL, BLOCK_PID[BX]
    CMP AL, REQ_PID
    JNE EAF_DUP_NEXT
    ; Duplicate PID detected!
    LEA DX, STR_ERR_PID_EX_A
    CALL PRINT_STRING
    MOV AL, REQ_PID
    XOR AH, AH
    CALL PRINT_NUM
    LEA DX, STR_ERR_PID_EX_B
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_DUP_NEXT:
    INC BX
    LOOP EAF_DUP_LOOP
    JMP EAF_PROMPT_SIZE

EAF_PID_ERR:
    LEA DX, STR_ERR_PID_RANGE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_PROMPT_SIZE:
    LEA DX, STR_PROMPT_SIZE
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JNE EAF_CHECK_SIZE_VAL
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_CHECK_SIZE_VAL:
    CMP AX, 1
    JB EAF_SIZE_ERR
    CMP AX, 1024
    JA EAF_SIZE_ERR
    MOV REQ_SIZE, AX

    ; Check if total free memory is less than request
    CMP AX, FREE_MEMORY
    JBE EAF_RUN_ALGO
    LEA DX, STR_ERR_NO_MEM
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_SIZE_ERR:
    LEA DX, STR_ERR_SIZE_RANGE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_RUN_ALGO:
    ; Execute placement algorithm
    CMP REQ_ALGO, 1
    JNE EAF_CHECK_BF
    CALL ALGO_FIRST_FIT
    JMP EAF_CHECK_RESULT

EAF_CHECK_BF:
    CMP REQ_ALGO, 2
    JNE EAF_RUN_WF
    CALL ALGO_BEST_FIT
    JMP EAF_CHECK_RESULT

EAF_RUN_WF:
    CALL ALGO_WORST_FIT

EAF_CHECK_RESULT:
    CMP CHOSEN_BLOCK, 0FFFFH
    JNE EAF_APPLY_ALLOC

    ; Chosen block is 0FFFFH => External Fragmentation Failure!
    LEA DX, STR_ERR_FRAG_A
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_ERR_FRAG_B
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_ERR_FRAG_C
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP EAF_DONE

EAF_APPLY_ALLOC:
    ; Apply block splitting and allocation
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

; -----------------------------------------------------------------------------
; PROCEDURE: ALGO_FIRST_FIT
; Searches from block 0; selects first free block where size >= REQ_SIZE
; Output: CHOSEN_BLOCK (0..NUM_BLOCKS-1) or 0FFFFH if no fit
; -----------------------------------------------------------------------------
ALGO_FIRST_FIT PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH SI
    PUSH DI

    MOV CHOSEN_BLOCK, 0FFFFH
    MOV CX, NUM_BLOCKS
    MOV BX, 0

FF_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 0     ; Must be FREE
    JNE FF_NEXT

    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JB FF_NEXT

    ; Found first fit!
    MOV CHOSEN_BLOCK, BX
    JMP FF_DONE

FF_NEXT:
    INC BX
    LOOP FF_LOOP

FF_DONE:
    POP DI
    POP SI
    POP CX
    POP BX
    POP AX
    RET
ALGO_FIRST_FIT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: ALGO_BEST_FIT
; Searches all free blocks; selects suitable block minimizing (size - REQ_SIZE)
; Output: CHOSEN_BLOCK or 0FFFFH
; -----------------------------------------------------------------------------
ALGO_BEST_FIT PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV CHOSEN_BLOCK, 0FFFFH
    MOV DX, 0FFFFH          ; Best difference (minimized)
    MOV CX, NUM_BLOCKS
    MOV BX, 0

BF_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 0
    JNE BF_NEXT

    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JB BF_NEXT

    ; Calculate difference = size - REQ_SIZE
    SUB AX, REQ_SIZE
    CMP AX, DX
    JAE BF_NEXT

    ; Found smaller difference!
    MOV DX, AX
    MOV CHOSEN_BLOCK, BX

    ; If exact match (diff = 0), optimal found
    CMP DX, 0
    JE BF_DONE

BF_NEXT:
    INC BX
    LOOP BF_LOOP

BF_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ALGO_BEST_FIT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: ALGO_WORST_FIT
; Searches all free blocks; selects suitable block maximizing size
; Output: CHOSEN_BLOCK or 0FFFFH
; -----------------------------------------------------------------------------
ALGO_WORST_FIT PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV CHOSEN_BLOCK, 0FFFFH
    MOV DX, 0               ; Worst size (maximized)
    MOV CX, NUM_BLOCKS
    MOV BX, 0

WF_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 0
    JNE WF_NEXT

    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JB WF_NEXT

    CMP AX, DX
    JBE WF_NEXT

    ; Found larger block!
    MOV DX, AX
    MOV CHOSEN_BLOCK, BX

WF_NEXT:
    INC BX
    LOOP WF_LOOP

WF_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
ALGO_WORST_FIT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: APPLY_BLOCK_ALLOCATION
; Splits chosen block if size > REQ_SIZE; assigns PID & status; updates stats
; -----------------------------------------------------------------------------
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
    MOV DI, BX

    MOV AX, BLOCK_START[SI]
    MOV ALLOC_START_ADDR, AX

    MOV AX, BLOCK_SIZE[SI]
    CMP AX, REQ_SIZE
    JE ABA_EXACT_MATCH

    ; Block is larger than requested: SPLIT REQUIRED
    ; Shift blocks from NUM_BLOCKS-1 down to BX+1 to the right by 1
    MOV CX, NUM_BLOCKS
    SUB CX, BX
    DEC CX                  ; Number of elements to shift

    CMP CX, 0
    JE ABA_INSERT_NEW_BLOCK

    ; Shift backwards to prevent overwriting
    PUSH CX
    MOV DX, NUM_BLOCKS
    DEC DX                  ; Index of last block
ABA_SHIFT_LOOP:
    MOV SI, DX
    SHL SI, 1
    MOV DI, DX

    ; Copy DX to DX+1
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
    JNZ ABA_SHIFT_LOOP
    POP CX

ABA_INSERT_NEW_BLOCK:
    ; Block BX becomes the allocated block of requested size
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    MOV DX, BLOCK_SIZE[SI]  ; Original block size
    MOV AX, REQ_SIZE
    MOV BLOCK_SIZE[SI], AX
    MOV AL, REQ_PID
    MOV BLOCK_PID[DI], AL
    MOV BLOCK_STATUS[DI], 1

    ; Block BX+1 becomes the remaining free block
    MOV AX, BLOCK_START[SI]
    ADD AX, REQ_SIZE
    MOV BLOCK_START[SI+2], AX

    MOV AX, DX
    SUB AX, REQ_SIZE
    MOV BLOCK_SIZE[SI+2], AX
    MOV BLOCK_PID[DI+1], 0
    MOV BLOCK_STATUS[DI+1], 0

    INC NUM_BLOCKS
    JMP ABA_UPDATE_STATS

ABA_EXACT_MATCH:
    MOV AL, REQ_PID
    MOV BLOCK_PID[DI], AL
    MOV BLOCK_STATUS[DI], 1

ABA_UPDATE_STATS:
    CALL UPDATE_MEMORY_STATISTICS

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
APPLY_BLOCK_ALLOCATION ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_ALLOCATION_RECEIPT
; -----------------------------------------------------------------------------
PRINT_ALLOCATION_RECEIPT PROC NEAR
    PUSH AX
    PUSH DX

    LEA DX, STR_RECEIPT_HDR
    CALL PRINT_STRING
    MOV AL, REQ_PID
    XOR AH, AH
    CALL PRINT_NUM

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
    JNE PAR_CHECK_BF
    LEA DX, STR_ALGO_FF_NAME
    CALL PRINT_STRING
    JMP PAR_PRINT_FREE

PAR_CHECK_BF:
    CMP REQ_ALGO, 2
    JNE PAR_PRINT_WF
    LEA DX, STR_ALGO_BF_NAME
    CALL PRINT_STRING
    JMP PAR_PRINT_FREE

PAR_PRINT_WF:
    LEA DX, STR_ALGO_WF_NAME
    CALL PRINT_STRING

PAR_PRINT_FREE:
    LEA DX, STR_REC_FREE
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_REC_FOOTER
    CALL PRINT_STRING

    POP DX
    POP AX
    RET
PRINT_ALLOCATION_RECEIPT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: SHOW_ALLOCATION_GUIDE
; -----------------------------------------------------------------------------
SHOW_ALLOCATION_GUIDE PROC NEAR
    PUSH DX
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_THEORY_TEXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    POP DX
    RET
SHOW_ALLOCATION_GUIDE ENDP

; =============================================================================
; MODULE 03: PROCESS DEALLOCATION & COALESCING
; =============================================================================
MODULE_DEALLOCATION PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_DEALLOC_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    ; Prompt PID to deallocate
    LEA DX, STR_DEALLOC_PROMPT
    CALL PRINT_STRING
    CALL READ_NUMBER

    CMP CANCEL_FLAG, 1
    JNE MD_CHECK_PID_VAL
    LEA DX, STR_OP_CANCELLED
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP MD_EXIT

MD_CHECK_PID_VAL:
    CMP AX, 1
    JB MD_INVALID_PID
    CMP AX, 10
    JA MD_INVALID_PID

    MOV REQ_PID, AL

    ; Search process table for PID
    MOV CX, NUM_BLOCKS
    MOV BX, 0

MD_SEARCH_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 1
    JNE MD_SEARCH_NEXT

    MOV AL, BLOCK_PID[DI]
    CMP AL, REQ_PID
    JE MD_PROCESS_FOUND

MD_SEARCH_NEXT:
    INC BX
    LOOP MD_SEARCH_LOOP

    ; Process not found
    LEA DX, STR_DEALLOC_NOT_A
    CALL PRINT_STRING
    MOV AL, REQ_PID
    XOR AH, AH
    CALL PRINT_NUM
    LEA DX, STR_DEALLOC_NOT_B
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP MD_EXIT

MD_INVALID_PID:
    LEA DX, STR_ERR_PID_RANGE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP MD_EXIT

MD_PROCESS_FOUND:
    ; Deallocate block at BX
    MOV BLOCK_STATUS[DI], 0
    MOV BLOCK_PID[DI], 0

    ; Print deallocation confirmation
    LEA DX, STR_DEALLOC_SUCC_A
    CALL PRINT_STRING
    MOV AL, REQ_PID
    XOR AH, AH
    CALL PRINT_NUM
    LEA DX, STR_DEALLOC_SUCC_B
    CALL PRINT_STRING
    MOV AX, BLOCK_SIZE[SI]
    CALL PRINT_NUM
    LEA DX, STR_DEALLOC_ADDR
    CALL PRINT_STRING
    MOV AX, BLOCK_START[SI]
    CALL PRINT_NUM_PAD4

    ; Execute Adjacent Coalescing (Merging)
    CALL COALESCE_ADJACENT_BLOCKS

    CALL UPDATE_MEMORY_STATISTICS

    LEA DX, STR_DEALLOC_MERGE
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_KB_NEWLINE
    CALL PRINT_STRING

    CALL WAIT_KEY_ONLY

MD_EXIT:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_DEALLOCATION ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: COALESCE_ADJACENT_BLOCKS
; Iteratively merges consecutive FREE blocks in the partition table
; -----------------------------------------------------------------------------
COALESCE_ADJACENT_BLOCKS PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV BX, 0
COAL_LOOP:
    MOV AX, NUM_BLOCKS
    DEC AX
    CMP BX, AX
    JAE COAL_DONE           ; Done when BX >= NUM_BLOCKS - 1

    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    ; Check if current block AND next block are both FREE
    CMP BLOCK_STATUS[DI], 0
    JNE COAL_ADVANCE
    CMP BLOCK_STATUS[DI+1], 0
    JNE COAL_ADVANCE

    ; Merge block BX+1 into block BX
    MOV AX, BLOCK_SIZE[SI+2]
    ADD BLOCK_SIZE[SI], AX

    ; Shift all remaining blocks from BX+2 to NUM_BLOCKS-1 left by 1 position
    MOV CX, NUM_BLOCKS
    SUB CX, BX
    SUB CX, 2               ; Elements to shift left

    CMP CX, 0
    JE COAL_DECREMENT_BLOCKS

    PUSH BX
    MOV DX, BX
    INC DX                  ; Destination index (BX+1)
COAL_SHIFT_LEFT:
    MOV SI, DX
    SHL SI, 1
    MOV DI, DX

    ; Copy DX+1 into DX
    MOV AX, BLOCK_START[SI+2]
    MOV BLOCK_START[SI], AX
    MOV AX, BLOCK_SIZE[SI+2]
    MOV BLOCK_SIZE[SI], AX
    MOV AL, BLOCK_PID[DI+1]
    MOV BLOCK_PID[DI], AL
    MOV AL, BLOCK_STATUS[DI+1]
    MOV BLOCK_STATUS[DI], AL

    INC DX
    LOOP COAL_SHIFT_LEFT
    POP BX

COAL_DECREMENT_BLOCKS:
    DEC NUM_BLOCKS
    ; Do not advance BX; check if newly enlarged block BX can merge with next!
    JMP COAL_LOOP

COAL_ADVANCE:
    INC BX
    JMP COAL_LOOP

COAL_DONE:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
COALESCE_ADJACENT_BLOCKS ENDP

; =============================================================================
; MODULE 04: MEMORY MAP & ALLOCATION TABLE
; =============================================================================
MODULE_MEMORY_MAP PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_MAP_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    LEA DX, STR_MAP_TABLE_HDR
    CALL PRINT_STRING

    MOV CX, NUM_BLOCKS
    MOV BX, 0

MM_ROW_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    ; Block Number (1-based)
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

    ; Process Name / PID
    LEA DX, STR_MAP_COL_SEP2
    CALL PRINT_STRING
    CMP BLOCK_STATUS[DI], 1
    JE MM_PRINT_PID

    ; FREE
    LEA DX, STR_FREE_NAME
    CALL PRINT_STRING
    MOV DL, ' '
    CALL PRINT_CHAR
    JMP MM_PRINT_STATUS

MM_PRINT_PID:
    LEA DX, STR_P_PREFIX
    CALL PRINT_STRING
    MOV AL, BLOCK_PID[DI]
    XOR AH, AH
    CALL PRINT_NUM
    CMP AL, 10
    JAE MM_PRINT_STATUS
    MOV DL, ' '
    CALL PRINT_CHAR
    CALL PRINT_CHAR

MM_PRINT_STATUS:
    ; Status string
    LEA DX, STR_MAP_COL_SEP4
    CALL PRINT_STRING
    CMP BLOCK_STATUS[DI], 1
    JE MM_STATUS_ALLOC

    LEA DX, STR_MAP_FREE_STR
    CALL PRINT_STRING
    JMP MM_ROW_NEXT

MM_STATUS_ALLOC:
    LEA DX, STR_MAP_USED_STR
    CALL PRINT_STRING

MM_ROW_NEXT:
    INC BX
    DEC CX
    JZ MM_TABLE_FOOTER
    JMP MM_ROW_LOOP

MM_TABLE_FOOTER:
    LEA DX, STR_MAP_TABLE_DIV
    CALL PRINT_STRING

    CALL WAIT_KEY_ONLY

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_MEMORY_MAP ENDP

; =============================================================================
; MODULE 05: FRAGMENTATION DIAGNOSTIC ANALYZER
; =============================================================================
MODULE_FRAGMENTATION PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_FRAG_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    CALL UPDATE_MEMORY_STATISTICS

    LEA DX, STR_FRAG_REPORT_HDR
    CALL PRINT_STRING
    LEA DX, STR_FRAG_TOTAL_RAM
    CALL PRINT_STRING

    LEA DX, STR_FRAG_USED_RAM
    CALL PRINT_STRING
    MOV AX, USED_MEMORY
    CALL PRINT_NUM

    LEA DX, STR_FRAG_FREE_RAM
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM

    LEA DX, STR_FRAG_NUM_FREE
    CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM

    LEA DX, STR_FRAG_LARGEST
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM

    LEA DX, STR_FRAG_SMALLEST
    CALL PRINT_STRING
    MOV AX, SMALLEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_FRAG_KB_END
    CALL PRINT_STRING

    ; External Fragmentation Status
    CMP FREE_BLOCK_COUNT, 1
    JA MF_SHOW_EXT_WARN

    LEA DX, STR_EXT_FRAG_NONE
    CALL PRINT_STRING
    JMP MF_TEST_REQUEST

MF_SHOW_EXT_WARN:
    LEA DX, STR_EXT_FRAG_WARN
    CALL PRINT_STRING

MF_TEST_REQUEST:
    ; Interactive Fragmentation Test
    LEA DX, STR_FRAG_TEST_PROMPT
    CALL PRINT_STRING
    CALL READ_NUMBER
    CMP CANCEL_FLAG, 1
    JE MF_SHOW_INT_NOTE

    MOV BX, AX              ; Test request size
    CMP BX, 0
    JE MF_SHOW_INT_NOTE

    ; Case 1: Fits in largest free block
    CMP BX, LARGEST_FREE
    JA MF_CHECK_TOTAL_FREE

    LEA DX, STR_FRAG_TEST_FIT
    CALL PRINT_STRING
    MOV AX, BX
    CALL PRINT_NUM
    LEA DX, STR_FRAG_TEST_F2A
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_FRAG_TEST_F2B
    CALL PRINT_STRING
    JMP MF_SHOW_INT_NOTE

MF_CHECK_TOTAL_FREE:
    ; Case 2: Greater than largest block, but <= total free memory
    CMP BX, FREE_MEMORY
    JA MF_CHECK_OVERFLOW

    ; EXTERNAL FRAGMENTATION OCCURS!
    LEA DX, STR_FRAG_TEST_EXT
    CALL PRINT_STRING
    MOV AX, BX
    CALL PRINT_NUM
    LEA DX, STR_FRAG_TEST_EXT2
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_FRAG_TEST_EXT3
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_FRAG_TEST_EXT4
    CALL PRINT_STRING
    JMP MF_SHOW_INT_NOTE

MF_CHECK_OVERFLOW:
    LEA DX, STR_FRAG_TEST_NO
    CALL PRINT_STRING

MF_SHOW_INT_NOTE:
    LEA DX, STR_INT_FRAG_NOTE
    CALL PRINT_STRING

    CALL WAIT_KEY_ONLY

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_FRAGMENTATION ENDP

; =============================================================================
; MODULE 06: MEMORY COMPACTION & RELOCATION
; =============================================================================
MODULE_COMPACTION PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_COMPACT_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    CALL UPDATE_MEMORY_STATISTICS

    ; If memory is empty or free blocks <= 1 and free block is already at the end
    CMP FREE_BLOCK_COUNT, 1
    JA MC_EXEC_COMPACT

    ; Check if the single free block is already at the end
    CMP NUM_BLOCKS, 1
    JE MC_ALREADY_COMPACT
    MOV BX, NUM_BLOCKS
    DEC BX
    MOV DI, BX
    CMP BLOCK_STATUS[DI], 0
    JE MC_ALREADY_COMPACT

MC_EXEC_COMPACT:
    MOV AX, LARGEST_FREE
    MOV LARGEST_FREE_BEFORE, AX

    LEA DX, STR_COMPACT_EXEC
    CALL PRINT_STRING

    ; 1. Copy all allocated processes into temporary arrays
    MOV CX, NUM_BLOCKS
    MOV BX, 0               ; Source block index
    MOV DX, 0               ; Allocated process count (p)

MC_EXTRACT_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    CMP BLOCK_STATUS[DI], 1
    JNE MC_EXTRACT_NEXT

    ; Save PID and SIZE in TEMP arrays
    MOV DI, DX
    MOV AL, BLOCK_PID[BX]
    MOV TEMP_PID[DI], AL

    MOV SI, DX
    SHL SI, 1
    PUSH BX
    SHL BX, 1
    MOV AX, BLOCK_SIZE[BX]
    MOV TEMP_SIZE[SI], AX
    POP BX

    INC DX                  ; Increment allocated count

MC_EXTRACT_NEXT:
    INC BX
    LOOP MC_EXTRACT_LOOP

    ; 2. Rebuild partition table starting at address 0
    MOV CX, DX              ; Number of allocated processes
    MOV BX, 0               ; Process index
    MOV AX, 0               ; Current base address

    CMP CX, 0
    JE MC_REBUILD_FREE_ONLY

MC_REBUILD_LOOP:
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    ; Set block BX
    MOV BLOCK_START[SI], AX
    PUSH AX
    MOV AX, TEMP_SIZE[SI]
    MOV BLOCK_SIZE[SI], AX
    MOV AL, TEMP_PID[DI]
    MOV BLOCK_PID[DI], AL
    MOV BLOCK_STATUS[DI], 1
    POP AX

    ADD AX, TEMP_SIZE[SI]   ; Advance address
    INC BX
    LOOP MC_REBUILD_LOOP

MC_REBUILD_FREE_ONLY:
    ; Check if any free space remains (AX < 1024)
    CMP AX, 1024
    JAE MC_FINISH_REBUILD

    ; Add one single contiguous free block at index BX
    MOV SI, BX
    SHL SI, 1
    MOV DI, BX

    MOV BLOCK_START[SI], AX
    MOV DX, 1024
    SUB DX, AX
    MOV BLOCK_SIZE[SI], DX
    MOV BLOCK_PID[DI], 0
    MOV BLOCK_STATUS[DI], 0

    INC BX                  ; Total blocks is now BX
    MOV NUM_BLOCKS, BX
    JMP MC_REPORT_METRICS

MC_FINISH_REBUILD:
    MOV NUM_BLOCKS, BX

MC_REPORT_METRICS:
    CALL UPDATE_MEMORY_STATISTICS
    MOV AX, LARGEST_FREE
    MOV LARGEST_FREE_AFTER, AX

    LEA DX, STR_COMPACT_DONE
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE_BEFORE
    CALL PRINT_NUM
    LEA DX, STR_COMP_AFT
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE_AFTER
    CALL PRINT_NUM
    LEA DX, STR_COMP_GAIN
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE_AFTER
    SUB AX, LARGEST_FREE_BEFORE
    CALL PRINT_NUM
    LEA DX, STR_COMP_END
    CALL PRINT_STRING
    JMP MC_WAIT

MC_ALREADY_COMPACT:
    LEA DX, STR_COMPACT_NO_OP
    CALL PRINT_STRING

MC_WAIT:
    CALL WAIT_KEY_ONLY

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_COMPACTION ENDP

; =============================================================================
; MODULE 07: VIRTUAL MEMORY PAGE REPLACEMENT SIMULATOR
; =============================================================================
MODULE_PAGE_REPLACEMENT PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

PAGE_SUBMENU_LOOP:
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGING_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING
    LEA DX, STR_PAGE_MENU_HDR
    CALL PRINT_STRING
    LEA DX, STR_PAGE_OPT1
    CALL PRINT_STRING
    LEA DX, STR_PAGE_OPT2
    CALL PRINT_STRING
    LEA DX, STR_PAGE_OPT3
    CALL PRINT_STRING
    LEA DX, STR_PAGE_OPT4
    CALL PRINT_STRING
    LEA DX, STR_PAGE_OPT5
    CALL PRINT_STRING
    LEA DX, STR_PAGE_OPT0
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    LEA DX, STR_PAGE_PROMPT
    CALL PRINT_STRING

    MOV AH, 08H
    INT 21H

    CMP AL, 27
    JE PAGE_EXIT_SUBMENU
    CMP AL, '0'
    JE PAGE_EXIT_SUBMENU

    CMP AL, '1'
    JNE PR_CHECK_2
    CALL RUN_PAGE_FIFO
    JMP PAGE_SUBMENU_LOOP

PR_CHECK_2:
    CMP AL, '2'
    JNE PR_CHECK_3
    CALL RUN_PAGE_LRU
    JMP PAGE_SUBMENU_LOOP

PR_CHECK_3:
    CMP AL, '3'
    JNE PR_CHECK_4
    CALL RUN_PAGE_OPTIMAL
    JMP PAGE_SUBMENU_LOOP

PR_CHECK_4:
    CMP AL, '4'
    JNE PR_CHECK_5
    CALL RUN_PAGE_BENCHMARK
    JMP PAGE_SUBMENU_LOOP

PR_CHECK_5:
    CMP AL, '5'
    JNE PR_INVALID_CHOICE
    CALL VIEW_PAGE_CONFIG
    JMP PAGE_SUBMENU_LOOP

PR_INVALID_CHOICE:
    LEA DX, STR_INVALID_CHOICE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP PAGE_SUBMENU_LOOP

PAGE_EXIT_SUBMENU:
    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_PAGE_REPLACEMENT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: INIT_PAGE_FRAMES
; -----------------------------------------------------------------------------
INIT_PAGE_FRAMES PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX

    MOV HITS, 0
    MOV FAULTS, 0
    MOV FIFO_PTR, 0

    MOV CX, 5
    MOV BX, 0
IPF_LOOP:
    MOV FRAMES[BX], 0FFH    ; 0FFH indicates empty frame
    MOV FRAME_LOAD_TIME[BX], 0
    MOV FRAME_LAST_USED[BX], 0
    INC BX
    LOOP IPF_LOOP

    POP CX
    POP BX
    POP AX
    RET
INIT_PAGE_FRAMES ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: RUN_PAGE_FIFO
; -----------------------------------------------------------------------------
RUN_PAGE_FIFO PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGE_TITLE_FIFO
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    CALL INIT_PAGE_FRAMES

    LEA DX, STR_PAGE_REF_INFO
    CALL PRINT_STRING
    MOV AX, NUM_FRAMES
    CALL PRINT_NUM
    LEA DX, STR_PAGE_TRACE_HDR
    CALL PRINT_STRING

    MOV CX, 20              ; 20 references
    MOV BX, 0               ; Reference step index

FIFO_STEP_LOOP:
    PUSH CX
    PUSH BX

    MOV AL, PAGE_REFS[BX]   ; Current page referenced

    ; Check if AL is present in FRAMES (HIT)
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0               ; Hit flag

FIFO_SEARCH_HIT:
    CMP FRAMES[DI], AL
    JNE FIFO_SH_NEXT
    MOV DX, 1               ; HIT!
    JMP FIFO_EVAL_HIT

FIFO_SH_NEXT:
    INC DI
    LOOP FIFO_SEARCH_HIT

FIFO_EVAL_HIT:
    CMP DX, 1
    JNE FIFO_IS_FAULT

    ; HIT OCCURRED
    INC HITS
    CALL PRINT_PAGE_TRACE_ROW_HIT
    JMP FIFO_STEP_NEXT

FIFO_IS_FAULT:
    ; FAULT OCCURRED
    INC FAULTS

    ; Look for empty frame first
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0FFH            ; Found empty frame index

FIFO_FIND_EMPTY:
    CMP FRAMES[DI], 0FFH
    JNE FIFO_FE_NEXT
    MOV DX, DI
    JMP FIFO_PLACE_EMPTY

FIFO_FE_NEXT:
    INC DI
    LOOP FIFO_FIND_EMPTY

    ; No empty frame: Replace victim using FIFO_PTR
    MOV DI, FIFO_PTR
    MOV FRAMES[DI], AL

    ; Advance circular pointer: FIFO_PTR = (FIFO_PTR + 1) % NUM_FRAMES
    INC FIFO_PTR
    MOV AX, FIFO_PTR
    CMP AX, NUM_FRAMES
    JB FIFO_PRINT_FAULT
    MOV FIFO_PTR, 0
    JMP FIFO_PRINT_FAULT

FIFO_PLACE_EMPTY:
    MOV DI, DX
    MOV FRAMES[DI], AL

FIFO_PRINT_FAULT:
    CALL PRINT_PAGE_TRACE_ROW_FAULT

FIFO_STEP_NEXT:
    POP BX
    POP CX
    INC BX
    DEC CX
    JZ FIFO_ALL_STEPS_DONE
    JMP FIFO_STEP_LOOP

FIFO_ALL_STEPS_DONE:
    CALL CALC_AND_PRINT_PAGE_SUMMARY

    ; Save for benchmark
    MOV AX, HITS
    MOV FIFO_HITS, AX
    MOV AX, FAULTS
    MOV FIFO_FAULTS, AX
    MOV AX, HIT_RATIO
    MOV FIFO_HR, AX
    MOV AX, FAULT_RATIO
    MOV FIFO_FR, AX

    CALL WAIT_KEY_ONLY

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
RUN_PAGE_FIFO ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: RUN_PAGE_LRU
; -----------------------------------------------------------------------------
RUN_PAGE_LRU PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGE_TITLE_LRU
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    CALL INIT_PAGE_FRAMES

    LEA DX, STR_PAGE_REF_INFO
    CALL PRINT_STRING
    MOV AX, NUM_FRAMES
    CALL PRINT_NUM
    LEA DX, STR_PAGE_TRACE_HDR
    CALL PRINT_STRING

    MOV CX, 20
    MOV BX, 0

LRU_STEP_LOOP:
    PUSH CX
    PUSH BX

    MOV AL, PAGE_REFS[BX]

    ; Check if AL is present in FRAMES (HIT)
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0

LRU_SEARCH_HIT:
    CMP FRAMES[DI], AL
    JNE LRU_SH_NEXT
    MOV DX, 1
    ; Update last used timestamp to current step BX
    MOV AL, BL
    MOV FRAME_LAST_USED[DI], AL
    JMP LRU_EVAL_HIT

LRU_SH_NEXT:
    INC DI
    LOOP LRU_SEARCH_HIT

LRU_EVAL_HIT:
    CMP DX, 1
    JNE LRU_IS_FAULT

    ; HIT OCCURRED
    INC HITS
    CALL PRINT_PAGE_TRACE_ROW_HIT
    JMP LRU_STEP_NEXT

LRU_IS_FAULT:
    INC FAULTS

    ; Look for empty frame first
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0FFH

LRU_FIND_EMPTY:
    CMP FRAMES[DI], 0FFH
    JNE LRU_FE_NEXT
    MOV DX, DI
    JMP LRU_PLACE_EMPTY

LRU_FE_NEXT:
    INC DI
    LOOP LRU_FIND_EMPTY

    ; No empty frame: Replace LRU victim (frame with min FRAME_LAST_USED)
    PUSH BX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DL, 0FFH            ; Min timestamp found
    MOV DH, 0               ; Victim index

LRU_FIND_MIN:
    MOV AL, FRAME_LAST_USED[DI]
    CMP AL, DL
    JAE LRU_FM_NEXT
    MOV DL, AL
    MOV AX, DI
    MOV DH, AL

LRU_FM_NEXT:
    INC DI
    LOOP LRU_FIND_MIN

    MOV AL, DH
    XOR AH, AH
    MOV DI, AX
    XOR DH, DH
    POP BX

    MOV AL, PAGE_REFS[BX]
    MOV FRAMES[DI], AL
    MOV AL, BL
    MOV FRAME_LAST_USED[DI], AL
    JMP LRU_PRINT_FAULT

LRU_PLACE_EMPTY:
    MOV DI, DX
    MOV FRAMES[DI], AL
    MOV AL, BL
    MOV FRAME_LAST_USED[DI], AL

LRU_PRINT_FAULT:
    CALL PRINT_PAGE_TRACE_ROW_FAULT

LRU_STEP_NEXT:
    POP BX
    POP CX
    INC BX
    DEC CX
    JZ LRU_ALL_STEPS_DONE
    JMP LRU_STEP_LOOP

LRU_ALL_STEPS_DONE:
    CALL CALC_AND_PRINT_PAGE_SUMMARY

    ; Save for benchmark
    MOV AX, HITS
    MOV LRU_HITS, AX
    MOV AX, FAULTS
    MOV LRU_FAULTS, AX
    MOV AX, HIT_RATIO
    MOV LRU_HR, AX
    MOV AX, FAULT_RATIO
    MOV LRU_FR, AX

    CALL WAIT_KEY_ONLY

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
RUN_PAGE_LRU ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: RUN_PAGE_OPTIMAL
; Replaces page whose next reference is farthest in future (or never referenced)
; -----------------------------------------------------------------------------
RUN_PAGE_OPTIMAL PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGE_TITLE_OPT
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    CALL INIT_PAGE_FRAMES

    LEA DX, STR_PAGE_REF_INFO
    CALL PRINT_STRING
    MOV AX, NUM_FRAMES
    CALL PRINT_NUM
    LEA DX, STR_PAGE_TRACE_HDR
    CALL PRINT_STRING

    MOV CX, 20
    MOV BX, 0

OPT_STEP_LOOP:
    PUSH CX
    PUSH BX

    MOV AL, PAGE_REFS[BX]

    ; Check if AL is present in FRAMES (HIT)
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0

OPT_SEARCH_HIT:
    CMP FRAMES[DI], AL
    JNE OPT_SH_NEXT
    MOV DX, 1
    JMP OPT_EVAL_HIT

OPT_SH_NEXT:
    INC DI
    LOOP OPT_SEARCH_HIT

OPT_EVAL_HIT:
    CMP DX, 1
    JNE OPT_IS_FAULT

    ; HIT OCCURRED
    INC HITS
    CALL PRINT_PAGE_TRACE_ROW_HIT
    JMP OPT_STEP_NEXT

OPT_IS_FAULT:
    INC FAULTS

    ; Look for empty frame first
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0FFH

OPT_FIND_EMPTY:
    CMP FRAMES[DI], 0FFH
    JNE OPT_FE_NEXT
    MOV DX, DI
    JMP OPT_PLACE_EMPTY

OPT_FE_NEXT:
    INC DI
    LOOP OPT_FIND_EMPTY

    ; No empty frame: Optimal victim selection
    ; For each frame, scan future references (BX+1 to 19) to find next use
    PUSH BX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DH, 0               ; Victim frame index
    MOV DL, 0               ; Maximum future distance found

OPT_SCAN_FRAMES:
    MOV AL, FRAMES[DI]      ; Page in frame DI
    ; Scan future references starting at BX+1
    MOV SI, BX
    INC SI
    MOV AH, 0FFH            ; Distance (0FFH = never used again)

OPT_SCAN_FUTURE:
    CMP SI, 20
    JAE OPT_FRAME_DIST_EVAL
    CMP PAGE_REFS[SI], AL
    JNE OPT_NEXT_FUTURE
    ; Next use found at step SI
    MOV AX, SI
    SUB AX, BX              ; Distance = SI - BX
    MOV AH, AL
    JMP OPT_FRAME_DIST_EVAL

OPT_NEXT_FUTURE:
    INC SI
    JMP OPT_SCAN_FUTURE

OPT_FRAME_DIST_EVAL:
    CMP AH, DL
    JBE OPT_SF_NEXT
    MOV DL, AH              ; New max distance
    MOV AX, DI
    MOV DH, AL              ; Victim index

    ; If never used again (0FFH), optimal victim found immediately
    CMP DL, 0FFH
    JE OPT_VICTIM_SELECTED

OPT_SF_NEXT:
    INC DI
    DEC CX
    JNZ OPT_SCAN_FRAMES

OPT_VICTIM_SELECTED:
    MOV AL, DH
    XOR AH, AH
    MOV DI, AX
    XOR DH, DH
    POP BX

    MOV AL, PAGE_REFS[BX]
    MOV FRAMES[DI], AL
    JMP OPT_PRINT_FAULT

OPT_PLACE_EMPTY:
    MOV DI, DX
    MOV FRAMES[DI], AL

OPT_PRINT_FAULT:
    CALL PRINT_PAGE_TRACE_ROW_FAULT

OPT_STEP_NEXT:
    POP BX
    POP CX
    INC BX
    DEC CX
    JZ OPT_ALL_STEPS_DONE
    JMP OPT_STEP_LOOP

OPT_ALL_STEPS_DONE:
    CALL CALC_AND_PRINT_PAGE_SUMMARY

    ; Save for benchmark
    MOV AX, HITS
    MOV OPT_HITS, AX
    MOV AX, FAULTS
    MOV OPT_FAULTS, AX
    MOV AX, HIT_RATIO
    MOV OPT_HR, AX
    MOV AX, FAULT_RATIO
    MOV OPT_FR, AX

    CALL WAIT_KEY_ONLY

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
RUN_PAGE_OPTIMAL ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_PAGE_TRACE_ROW_HIT
; -----------------------------------------------------------------------------
PRINT_PAGE_TRACE_ROW_HIT PROC NEAR
    PUSH AX
    PUSH DX

    ; Step number
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV AX, BX
    INC AX
    CALL PRINT_NUM_PAD2

    ; Ref page
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, '|'
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV AL, PAGE_REFS[BX]
    XOR AH, AH
    CALL PRINT_NUM
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, '|'
    CALL PRINT_CHAR

    ; Frame contents
    CALL PRINT_CURRENT_FRAMES

    ; Status
    LEA DX, STR_PAGE_HIT_LBL
    CALL PRINT_STRING
    CALL PRINT_NEWLINE

    POP DX
    POP AX
    RET
PRINT_PAGE_TRACE_ROW_HIT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_PAGE_TRACE_ROW_FAULT
; -----------------------------------------------------------------------------
PRINT_PAGE_TRACE_ROW_FAULT PROC NEAR
    PUSH AX
    PUSH DX

    ; Step number
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV AX, BX
    INC AX
    CALL PRINT_NUM_PAD2

    ; Ref page
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, '|'
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV AL, PAGE_REFS[BX]
    XOR AH, AH
    CALL PRINT_NUM
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, '|'
    CALL PRINT_CHAR

    ; Frame contents
    CALL PRINT_CURRENT_FRAMES

    ; Status
    LEA DX, STR_PAGE_FAULT_LBL
    CALL PRINT_STRING
    CALL PRINT_NEWLINE

    POP DX
    POP AX
    RET
PRINT_PAGE_TRACE_ROW_FAULT ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: PRINT_CURRENT_FRAMES
; -----------------------------------------------------------------------------
PRINT_CURRENT_FRAMES PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    MOV CX, 3               ; Display first 3 frames in standard table
    MOV BX, 0

PCF_LOOP:
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV AL, FRAMES[BX]
    CMP AL, 0FFH
    JE PCF_EMPTY

    XOR AH, AH
    CALL PRINT_NUM
    JMP PCF_COL_END

PCF_EMPTY:
    MOV DL, '-'
    CALL PRINT_CHAR

PCF_COL_END:
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, '|'
    CALL PRINT_CHAR
    INC BX
    LOOP PCF_LOOP

    MOV DL, ' '
    CALL PRINT_CHAR

    POP DX
    POP CX
    POP BX
    POP AX
    RET
PRINT_CURRENT_FRAMES ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: CALC_AND_PRINT_PAGE_SUMMARY
; -----------------------------------------------------------------------------
CALC_AND_PRINT_PAGE_SUMMARY PROC NEAR
    PUSH AX
    PUSH BX
    PUSH DX

    ; Hit Ratio = (HITS * 100) / 20
    MOV AX, HITS
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV HIT_RATIO, AX

    ; Fault Ratio = (FAULTS * 100) / 20
    MOV AX, FAULTS
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV FAULT_RATIO, AX

    LEA DX, STR_PAGE_SUMMARY
    CALL PRINT_STRING
    MOV AX, HITS
    CALL PRINT_NUM

    LEA DX, STR_PAGE_FAULTS_STR
    CALL PRINT_STRING
    MOV AX, FAULTS
    CALL PRINT_NUM

    LEA DX, STR_PAGE_HR_STR
    CALL PRINT_STRING
    MOV AX, HIT_RATIO
    CALL PRINT_NUM

    LEA DX, STR_PAGE_FR_STR
    CALL PRINT_STRING
    MOV AX, FAULT_RATIO
    CALL PRINT_NUM
    LEA DX, STR_PCT_END
    CALL PRINT_STRING

    POP DX
    POP BX
    POP AX
    RET
CALC_AND_PRINT_PAGE_SUMMARY ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: RUN_PAGE_BENCHMARK
; Runs FIFO, LRU, Optimal silently, displays side-by-side comparison table
; -----------------------------------------------------------------------------
RUN_PAGE_BENCHMARK PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_BENCH_TITLE
    CALL PRINT_STRING

    ; Execute FIFO
    CALL INIT_PAGE_FRAMES
    CALL BENCH_EXEC_FIFO

    ; Execute LRU
    CALL INIT_PAGE_FRAMES
    CALL BENCH_EXEC_LRU

    ; Execute Optimal
    CALL INIT_PAGE_FRAMES
    CALL BENCH_EXEC_OPTIMAL

    MOV BENCHMARK_RUN, 1

    ; Print FIFO Row
    LEA DX, STR_BENCH_FIFO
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

    ; Print LRU Row
    LEA DX, STR_BENCH_LRU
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

    ; Print Optimal Row
    LEA DX, STR_BENCH_OPT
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

    LEA DX, STR_BENCH_ANALYSIS
    CALL PRINT_STRING

    CALL WAIT_KEY_ONLY

    POP DX
    POP CX
    POP BX
    POP AX
    RET
RUN_PAGE_BENCHMARK ENDP

; -----------------------------------------------------------------------------
; BENCHMARK EXECUTION HELPERS (Silent runners)
; -----------------------------------------------------------------------------
BENCH_EXEC_FIFO PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH DI

    MOV CX, 20
    MOV BX, 0
BFIFO_L:
    MOV AL, PAGE_REFS[BX]
    PUSH CX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0
BFIFO_SH:
    CMP FRAMES[DI], AL
    JNE BFIFO_SHN
    MOV DX, 1
    JMP BFIFO_EH
BFIFO_SHN:
    INC DI
    LOOP BFIFO_SH
BFIFO_EH:
    POP CX
    CMP DX, 1
    JNE BFIFO_FLT
    INC HITS
    JMP BFIFO_NXT
BFIFO_FLT:
    INC FAULTS
    PUSH CX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0FFH
BFIFO_FE:
    CMP FRAMES[DI], 0FFH
    JNE BFIFO_FEN
    MOV DX, DI
    JMP BFIFO_PE
BFIFO_FEN:
    INC DI
    LOOP BFIFO_FE
    MOV DI, FIFO_PTR
    MOV FRAMES[DI], AL
    INC FIFO_PTR
    MOV AX, FIFO_PTR
    CMP AX, NUM_FRAMES
    JB BFIFO_F_DONE
    MOV FIFO_PTR, 0
    JMP BFIFO_F_DONE
BFIFO_PE:
    MOV DI, DX
    MOV FRAMES[DI], AL
BFIFO_F_DONE:
    POP CX
BFIFO_NXT:
    INC BX
    LOOP BFIFO_L

    ; Calculate ratios
    MOV AX, HITS
    MOV FIFO_HITS, AX
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV FIFO_HR, AX

    MOV AX, FAULTS
    MOV FIFO_FAULTS, AX
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV FIFO_FR, AX

    POP DI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
BENCH_EXEC_FIFO ENDP

BENCH_EXEC_LRU PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH DI

    MOV CX, 20
    MOV BX, 0
BLRU_L:
    MOV AL, PAGE_REFS[BX]
    PUSH CX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0
BLRU_SH:
    CMP FRAMES[DI], AL
    JNE BLRU_SHN
    MOV DX, 1
    MOV AL, BL
    MOV FRAME_LAST_USED[DI], AL
    JMP BLRU_EH
BLRU_SHN:
    INC DI
    LOOP BLRU_SH
BLRU_EH:
    POP CX
    CMP DX, 1
    JNE BLRU_FLT
    INC HITS
    JMP BLRU_NXT
BLRU_FLT:
    INC FAULTS
    PUSH CX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0FFH
BLRU_FE:
    CMP FRAMES[DI], 0FFH
    JNE BLRU_FEN
    MOV DX, DI
    JMP BLRU_PE
BLRU_FEN:
    INC DI
    LOOP BLRU_FE

    ; LRU min
    PUSH BX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DL, 0FFH
    MOV DH, 0
BLRU_FM:
    MOV AL, FRAME_LAST_USED[DI]
    CMP AL, DL
    JAE BLRU_FMN
    MOV DL, AL
    MOV AX, DI
    MOV DH, AL
BLRU_FMN:
    INC DI
    LOOP BLRU_FM
    MOV AL, DH
    XOR AH, AH
    MOV DI, AX
    XOR DH, DH
    POP BX
    MOV AL, PAGE_REFS[BX]
    MOV FRAMES[DI], AL
    MOV AL, BL
    MOV FRAME_LAST_USED[DI], AL
    JMP BLRU_F_DONE

BLRU_PE:
    MOV DI, DX
    MOV FRAMES[DI], AL
    MOV AL, BL
    MOV FRAME_LAST_USED[DI], AL
BLRU_F_DONE:
    POP CX
BLRU_NXT:
    INC BX
    LOOP BLRU_L

    MOV AX, HITS
    MOV LRU_HITS, AX
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV LRU_HR, AX

    MOV AX, FAULTS
    MOV LRU_FAULTS, AX
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV LRU_FR, AX

    POP DI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
BENCH_EXEC_LRU ENDP

BENCH_EXEC_OPTIMAL PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX
    PUSH SI
    PUSH DI

    MOV CX, 20
    MOV BX, 0
BOPT_L:
    MOV AL, PAGE_REFS[BX]
    PUSH CX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0
BOPT_SH:
    CMP FRAMES[DI], AL
    JNE BOPT_SHN
    MOV DX, 1
    JMP BOPT_EH
BOPT_SHN:
    INC DI
    LOOP BOPT_SH
BOPT_EH:
    POP CX
    CMP DX, 1
    JNE BOPT_FLT
    INC HITS
    JMP BOPT_NXT
BOPT_FLT:
    INC FAULTS
    PUSH CX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DX, 0FFH
BOPT_FE:
    CMP FRAMES[DI], 0FFH
    JNE BOPT_FEN
    MOV DX, DI
    JMP BOPT_PE
BOPT_FEN:
    INC DI
    LOOP BOPT_FE

    PUSH BX
    MOV CX, NUM_FRAMES
    MOV DI, 0
    MOV DH, 0
    MOV DL, 0
BOPT_SF:
    MOV AL, FRAMES[DI]
    MOV SI, BX
    INC SI
    MOV AH, 0FFH
BOPT_FUT:
    CMP SI, 20
    JAE BOPT_EVAL
    CMP PAGE_REFS[SI], AL
    JNE BOPT_FUTN
    MOV AX, SI
    SUB AX, BX
    MOV AH, AL
    JMP BOPT_EVAL
BOPT_FUTN:
    INC SI
    JMP BOPT_FUT
BOPT_EVAL:
    CMP AH, DL
    JBE BOPT_SFN
    MOV DL, AH
    MOV AX, DI
    MOV DH, AL
    CMP DL, 0FFH
    JE BOPT_VSEL
BOPT_SFN:
    INC DI
    DEC CX
    JNZ BOPT_SF
BOPT_VSEL:
    MOV AL, DH
    XOR AH, AH
    MOV DI, AX
    XOR DH, DH
    POP BX
    MOV AL, PAGE_REFS[BX]
    MOV FRAMES[DI], AL
    JMP BOPT_F_DONE

BOPT_PE:
    MOV DI, DX
    MOV FRAMES[DI], AL
BOPT_F_DONE:
    POP CX
BOPT_NXT:
    INC BX
    LOOP BOPT_L

    MOV AX, HITS
    MOV OPT_HITS, AX
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV OPT_HR, AX

    MOV AX, FAULTS
    MOV OPT_FAULTS, AX
    MOV BX, 100
    MUL BX
    MOV BX, 20
    DIV BX
    MOV OPT_FR, AX

    POP DI
    POP SI
    POP DX
    POP CX
    POP BX
    POP AX
    RET
BENCH_EXEC_OPTIMAL ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: VIEW_PAGE_CONFIG
; -----------------------------------------------------------------------------
VIEW_PAGE_CONFIG PROC NEAR
    PUSH AX
    PUSH DX

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_PAGE_REF_INFO
    CALL PRINT_STRING
    MOV AX, NUM_FRAMES
    CALL PRINT_NUM

    CALL WAIT_KEY_ONLY

    POP DX
    POP AX
    RET
VIEW_PAGE_CONFIG ENDP

; =============================================================================
; MODULE 08: SYSTEM PERFORMANCE ANALYTICS
; =============================================================================
MODULE_PERF_ANALYTICS PROC NEAR
    PUSH AX
    PUSH BX
    PUSH CX
    PUSH DX

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_ANALYTICS_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    CALL UPDATE_MEMORY_STATISTICS

    LEA DX, STR_AN_MEM_HDR
    CALL PRINT_STRING

    ; Graphical RAM Bar (40 characters wide)
    LEA DX, STR_AN_RAM_BAR_PRE
    CALL PRINT_STRING

    ; Filled characters = (UTILIZATION_PCT * 40) / 100
    MOV AX, UTILIZATION_PCT
    MOV BX, 40
    MUL BX
    MOV BX, 100
    DIV BX                  ; AX = filled count
    MOV CX, AX
    MOV DX, 40
    SUB DX, CX              ; DX = empty count

    CMP CX, 0
    JE SPA_EMPTY_BAR

SPA_FILL_BAR:
    PUSH DX
    MOV DL, '='
    CALL PRINT_CHAR
    POP DX
    LOOP SPA_FILL_BAR

SPA_EMPTY_BAR:
    MOV CX, DX
    CMP CX, 0
    JE SPA_BAR_DONE

SPA_UNFILL_BAR:
    MOV DL, '.'
    CALL PRINT_CHAR
    LOOP SPA_UNFILL_BAR

SPA_BAR_DONE:
    LEA DX, STR_AN_RAM_BAR_POST
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM
    LEA DX, STR_AN_PCT_SIGN
    CALL PRINT_STRING

    ; Allocation Efficiency
    LEA DX, STR_AN_EFFICIENCY
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM
    MOV DL, '%'
    CALL PRINT_CHAR

    ; Partition Fragmentation Count
    LEA DX, STR_AN_FRAG_INDEX
    CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM

    ; Average Process Size
    LEA DX, STR_AN_AVG_BLOCK
    CALL PRINT_STRING
    CMP NUM_PROCESSES, 0
    JE SPA_ZERO_AVG
    MOV AX, USED_MEMORY
    XOR DX, DX
    MOV BX, NUM_PROCESSES
    DIV BX
    CALL PRINT_NUM
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, 'K'
    CALL PRINT_CHAR
    MOV DL, 'B'
    CALL PRINT_CHAR
    JMP SPA_FINISH

SPA_ZERO_AVG:
    MOV DL, '0'
    CALL PRINT_CHAR
    MOV DL, ' '
    CALL PRINT_CHAR
    MOV DL, 'K'
    CALL PRINT_CHAR
    MOV DL, 'B'
    CALL PRINT_CHAR

SPA_FINISH:
    CALL PRINT_NEWLINE
    CALL WAIT_KEY_ONLY

    POP DX
    POP CX
    POP BX
    POP AX
    RET
MODULE_PERF_ANALYTICS ENDP

; =============================================================================
; MODULE 09: SMART MEMORY ADVISOR & HELP CENTER
; =============================================================================
MODULE_SMART_ADVISOR PROC NEAR
    PUSH AX
    PUSH DX

ADV_SUBMENU_LOOP:
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_ADVISOR_TITLE
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING
    LEA DX, STR_ADV_MENU_HDR
    CALL PRINT_STRING
    LEA DX, STR_ADV_OPT1
    CALL PRINT_STRING
    LEA DX, STR_ADV_OPT2
    CALL PRINT_STRING
    LEA DX, STR_ADV_OPT3
    CALL PRINT_STRING
    LEA DX, STR_ADV_OPT0
    CALL PRINT_STRING
    LEA DX, STR_BORDER_DIV
    CALL PRINT_STRING

    LEA DX, STR_ADV_PROMPT
    CALL PRINT_STRING

    MOV AH, 08H
    INT 21H

    CMP AL, 27
    JE ADV_EXIT_SUBMENU
    CMP AL, '0'
    JE ADV_EXIT_SUBMENU

    CMP AL, '1'
    JNE ADV_CHECK_2
    CALL EVALUATE_SMART_RULES
    JMP ADV_SUBMENU_LOOP

ADV_CHECK_2:
    CMP AL, '2'
    JNE ADV_CHECK_3
    CALL SHOW_HELP_GUIDE
    JMP ADV_SUBMENU_LOOP

ADV_CHECK_3:
    CMP AL, '3'
    JNE ADV_INVALID_CHOICE
    CALL SHOW_THEORY_GUIDE
    JMP ADV_SUBMENU_LOOP

ADV_INVALID_CHOICE:
    LEA DX, STR_INVALID_CHOICE
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    JMP ADV_SUBMENU_LOOP

ADV_EXIT_SUBMENU:
    POP DX
    POP AX
    RET
MODULE_SMART_ADVISOR ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: EVALUATE_SMART_RULES
; Evaluates live calculated metrics against OS heuristic rule base
; -----------------------------------------------------------------------------
EVALUATE_SMART_RULES PROC NEAR
    PUSH AX
    PUSH DX

    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    CALL DRAW_DASHBOARD_STATS
    LEA DX, STR_RULE_HDR
    CALL PRINT_STRING

    CALL UPDATE_MEMORY_STATISTICS

    ; Rule 1: Memory Utilization
    CMP UTILIZATION_PCT, 80
    JAE ESR_HIGH_UTIL
    CMP UTILIZATION_PCT, 0
    JE ESR_EMPTY_RAM

    LEA DX, STR_RULE_1_NORM_A
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM
    LEA DX, STR_RULE_1_NORM_B
    CALL PRINT_STRING
    JMP ESR_RULE_2

ESR_HIGH_UTIL:
    LEA DX, STR_RULE_1_HIGH_A
    CALL PRINT_STRING
    MOV AX, UTILIZATION_PCT
    CALL PRINT_NUM
    LEA DX, STR_RULE_1_HIGH_B
    CALL PRINT_STRING
    JMP ESR_RULE_2

ESR_EMPTY_RAM:
    LEA DX, STR_RULE_1_EMPTY
    CALL PRINT_STRING

ESR_RULE_2:
    ; Rule 2: Fragmentation Check
    CMP FREE_BLOCK_COUNT, 1
    JA ESR_FRAG_ALERT

    LEA DX, STR_RULE_2_CLEAN
    CALL PRINT_STRING
    JMP ESR_RULE_3

ESR_FRAG_ALERT:
    LEA DX, STR_RULE_2_FRAG_A
    CALL PRINT_STRING
    MOV AX, FREE_BLOCK_COUNT
    CALL PRINT_NUM
    LEA DX, STR_RULE_2_FRAG_B
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_RULE_2_FRAG_C
    CALL PRINT_STRING
    MOV AX, LARGEST_FREE
    CALL PRINT_NUM
    LEA DX, STR_RULE_2_FRAG_D
    CALL PRINT_STRING

ESR_RULE_3:
    ; Rule 3: Low Free Memory (< 150 KB)
    CMP FREE_MEMORY, 150
    JAE ESR_RULE_4
    CMP FREE_MEMORY, 0
    JE ESR_RULE_4

    LEA DX, STR_RULE_3_LOW_A
    CALL PRINT_STRING
    MOV AX, FREE_MEMORY
    CALL PRINT_NUM
    LEA DX, STR_RULE_3_LOW_B
    CALL PRINT_STRING

ESR_RULE_4:
    ; Rule 4: Paging Benchmark evaluation
    CMP BENCHMARK_RUN, 1
    JNE ESR_NO_BENCH

    LEA DX, STR_RULE_4_P_A
    CALL PRINT_STRING
    MOV AX, OPT_HR
    CALL PRINT_NUM
    LEA DX, STR_RULE_4_P_B
    CALL PRINT_STRING
    MOV AX, LRU_HR
    CALL PRINT_NUM
    LEA DX, STR_RULE_4_P_C
    CALL PRINT_STRING
    MOV AX, FIFO_HR
    CALL PRINT_NUM
    LEA DX, STR_RULE_4_P_D
    CALL PRINT_STRING
    JMP ESR_FINISH

ESR_NO_BENCH:
    LEA DX, STR_RULE_4_NOPAGE
    CALL PRINT_STRING

ESR_FINISH:
    CALL WAIT_KEY_ONLY

    POP DX
    POP AX
    RET
EVALUATE_SMART_RULES ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: SHOW_HELP_GUIDE
; -----------------------------------------------------------------------------
SHOW_HELP_GUIDE PROC NEAR
    PUSH DX
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_HELP_TEXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    POP DX
    RET
SHOW_HELP_GUIDE ENDP

; -----------------------------------------------------------------------------
; PROCEDURE: SHOW_THEORY_GUIDE
; -----------------------------------------------------------------------------
SHOW_THEORY_GUIDE PROC NEAR
    PUSH DX
    CALL CLEAR_SCREEN_BLUE
    CALL DRAW_HDR_BANNER
    LEA DX, STR_THEORY_TEXT
    CALL PRINT_STRING
    CALL WAIT_KEY_ONLY
    POP DX
    RET
SHOW_THEORY_GUIDE ENDP

END MAIN
