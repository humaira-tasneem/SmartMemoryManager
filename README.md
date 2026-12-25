# Smart Memory Manager

An interactive memory management simulator that demonstrates memory allocation, deallocation, paging, page replacement algorithms, fragmentation analysis, and memory optimization through a browser-based dashboard, alongside a separate 8086 assembly implementation.

**Live demo:** [smartmemorymanager.netlify.app](https://smartmemorymanager.netlify.app)

## Features

### Interactive Memory Management Dashboard

- **Memory Allocation:** Simulates a 1024 KB variable-partition memory pool using First Fit, Best Fit, and Worst Fit allocation strategies.
- **Memory Deallocation:** Supports process deallocation and merging of adjacent free memory blocks.
- **Memory Visualization:** Displays a dynamic memory map, allocation statistics, and fragmentation diagnostics.
- **Memory Compaction:** Demonstrates how compaction reduces external fragmentation.
- **Paging Simulation:** Provides an editable page table and virtual-address translation using a 4 KB page size.
- **Page Replacement Algorithms:** Simulates FIFO, LRU, and Optimal algorithms with configurable reference strings and frame counts.
- **Performance Analytics:** Displays memory utilization, operation counts, and algorithm comparisons.
- **Memory Advisor:** Provides rule-based memory recommendations and an activity log.
- **Demo Scenarios:** Includes predefined memory layouts to demonstrate normal and fragmented memory conditions.

### 8086 Assembly Implementation

The project also includes a separate DOS real-mode 8086 assembly program (`SMART_MEMORY.ASM`) featuring:

- Memory allocation and deallocation.
- Adjacent free-block coalescing.
- Memory map visualization.
- Fragmentation diagnostics and compaction.
- FIFO, LRU, and Optimal page replacement.
- Performance analytics.
- Rule-based memory advisor.
- Guided demonstration.

**Note:** The browser dashboard implements its simulations independently using JavaScript. It does not execute or share runtime memory state with the 8086 assembly program. Paging and page-replacement demonstrations are also implemented independently in the browser.

## Technology Stack

| Component | Technology |
|---|---|
| Frontend | HTML5, CSS3, JavaScript |
| Assembly | Intel 8086 Assembly |
| Emulator | EMU8086 |

## Run Locally

### Browser Dashboard

1. Clone the repository:

   ```bash
   git clone https://github.com/humaira-tasneem/SmartMemoryManager.git
   ```

2. Open the `SmartMemoryManager` directory.
3. Open `index.html` in a modern web browser.

No additional package installation or build process is required.

### 8086 Assembly Program

1. Open `SmartMemoryManager/SMART_MEMORY.ASM` in EMU8086.
2. Assemble the source code.
3. Run the program using the emulator.

The assembly program targets DOS real mode and runs separately from the browser dashboard.

## Author

**Humaira**

[GitHub Profile](https://github.com/humaira-tasneem)


