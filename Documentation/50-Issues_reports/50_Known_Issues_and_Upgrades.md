# 50. Known Issues and Planned Upgrades

This document serves as a tracking reference for known architectural bottlenecks, potential bugs, and planned upgrades as the system transitions from Prototype 1 to Prototype 2.

## 1. Python GUI Threading Bottleneck (Software)
*   **Description**: The host Python application currently performs synchronous USB bulk reads (`ep.XferData()`) inside a 50ms `QTimer` (`background_task_tick`), which executes in the Main GUI Thread.
*   **Impact**: At high sample rates, polling every 50ms synchronously causes the UI to stutter, drop USB packets, and potentially timeout the endpoint if the GUI rendering takes too long.
*   **Solution**: Refactor the Python application to use a dedicated asynchronous background thread (`threading.Thread` or `QThread`) for continuous USB data fetching, utilizing a thread-safe Queue or shared memory buffer to pass data to the GUI for plotting.

## 2. FPGA Continuous Read Lockup (FPGA FSM)
*   **Description**: During continuous reading from the Python app, the FPGA randomly stalls/freezes after working normally for some time.
*   **Suspected Cause**: The issue is likely related to the exact timing of the GPIF Address (`A[1:0]`) changing when switching between Endpoints (e.g., `0x81` to `0x82`). If the FPGA doesn't respect the FX3 thread switching latency (watermark/flag update delay), it writes data into the wrong FIFO or into a full FIFO, locking the state machine.
*   **Solution**: Re-evaluate the `fx3_fifo_controller.v` state machine. Ensure the FPGA waits the required number of clock cycles (per the Cypress FX3 datasheet) after changing the Thread Address before asserting `SLWR_N` or checking `FLAG_A`.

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
