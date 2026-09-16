# 50. Known Issues and Planned Upgrades

This document serves as a tracking reference for known architectural bottlenecks, potential bugs, and planned upgrades as the system transitions from Prototype 1 to Prototype 2.

## 1. Python GUI Threading Bottleneck (Software) — [RESOLVED]
*   **Status**: **FIXED** (Resolved via `usb_worker_thread` in `PY_Test_Script.py`)
*   **Description**: The host Python application previously performed synchronous USB bulk reads (`ep.XferData()`) inside a 50ms `QTimer` (`background_task_tick`), executing in the Main GUI Thread.
*   **Resolution**: Refactored the Python application to use a dedicated asynchronous worker thread (`usb_worker_thread`) pulling USB chunks continuously into thread-safe `collections.deque` buffers, leaving the main thread to render plots via `QTimer` without blocking.

## 2. FPGA Continuous Read Lockup (FPGA FSM) — [RESOLVED]
*   **Status**: **FIXED** (Resolved in `fx3_fifo_controller.v` & `cyfxgpif2config.h`)
*   **Description**: During continuous reading from the Python app, the FPGA randomly stalled/froze.
*   **Resolution**: Restored the verified `origin/main` Slave FIFO controller logic:
    - Fixed illegal `PKTEND` assertion when FX3 socket buffers are full (`!flag_rdy_sync`).
    - Fixed MMCM reset deadlock (removed experimental unbuffered fabric reset on Spartan-7 clock input).
    - Restored clean 3-step read cycle with 512-word safety budget.
    - Verified full bi-directional streaming (ADC continuous acquisition + DAC write).

## 3. Command Loss on EP 0x04 (FPGA Control)
*   **Description**: The Host PC sends 16-bit command frames over USB (`EP 0x04`) instantly, but the FPGA's I2C/SPI transactions to the DACs and PGAs take much longer.
*   **Impact**: If the Python app sends multiple gain/offset adjustments rapidly, the FPGA could miss incoming commands if it is busy shifting out the previous SPI/I2C command.
*   **Solution**: Implement a small **Command FIFO** inside the Verilog Hardware Control module to queue incoming 16-bit frames from `EP 0x04`, allowing the SPI/I2C state machines to pop commands at their own native speed.

## 4. GPIF FLAG_A Backpressure & Buffer Depths (FPGA)
*   **Description**: Transitioning to a unified `FLAG_A` (Current_Thread_DMA_Ready) design means the FPGA must strictly respect backpressure across all endpoints.
*   **Impact**: If the FX3 scheduler services the AWG Endpoint (`0x03`), the FPGA must buffer incoming ADC samples locally. If the FPGA's internal ADC FIFOs are too shallow, they will overflow, resulting in lost sample data.
*   **Solution**: Size the FPGA internal block RAM FIFOs to be deep enough to buffer ADC data during worst-case FX3 round-robin delays.

## 5. Clock Domain Crossing Glitches (Hardware/FPGA)
*   **Description**: The new `FIN1019MTCX` Sync interface allows switching between an internal oscillator and an external BNC clock.
*   **Impact**: Switching clocks "on the fly" using standard combinational logic can cause partial clock pulses (glitches), which violate setup/hold times and permanently lock up FPGA state machines.
*   **Solution**: Use a Xilinx Glitch-Free Clock Multiplexer primitive (`BUFGMUX`) in the Verilog design to safely transition between the internal and external clock domains.
