# Smart Memory Manager

A Computer Organization & Architecture (COA) project demonstrating memory-management concepts through an interactive browser dashboard and a separate 8086 assembly program.

**Live demo:** [smartmemorymanager.netlify.app](https://smartmemorymanager.netlify.app)

## Features

### Browser dashboard

- Simulates a 1024 KB variable-partition memory pool. Allocate processes with First Fit, Best Fit, or Worst Fit; deallocate processes; and merge adjacent free blocks.
- Displays a memory map, allocation statistics, fragmentation diagnostics, and the effect of compaction. It also provides demo and fragmented memory layouts.
- Demonstrates paging with an editable page table and virtual-address translation using a 4 KB page size.
- Runs FIFO, LRU, and Optimal page-replacement simulations on an editable reference string and frame count, with traces and comparisons.
- Shows utilization and operation counts, rule-based memory recommendations, and an activity log.

### 8086 assembly program

`SmartMemoryManager/SMART_MEMORY.ASM` is a DOS real-mode 8086 program. It contains separate implementations for 1024 KB memory allocation, deallocation and coalescing, memory-map display, fragmentation diagnostics, compaction, FIFO/LRU/Optimal page replacement, performance analytics, a rule-based advisor, and a guided demonstration.

**The browser dashboard simulates these concepts separately in JavaScript. It does not execute, call, or share runtime memory state with the 8086 assembly program.** The dashboard's address-translation page table and configurable page-replacement simulator are also browser-side demonstrations.

## Tech used

- HTML5, CSS, and vanilla JavaScript for the standalone dashboard
- Intel 8086 assembly for the DOS real-mode program
- EMU8086 for assembling and running the assembly program

## Run locally

### Browser dashboard

1. Open `SmartMemoryManager/index.html` directly in a modern browser, or serve the folder with any static file server.
2. No package installation or build step is required for the standalone dashboard.

### 8086 assembly program

1. Open `SmartMemoryManager/SMART_MEMORY.ASM` in EMU8086.
2. Compile or emulate the source, then run it in the emulator.

The assembly program targets DOS 8086 real mode and is not run by opening the HTML dashboard.

## Author

Humaira — [github.com/humaira-tasneem](https://github.com/humaira-tasneem)

