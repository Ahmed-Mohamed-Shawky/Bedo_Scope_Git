---
tags: [moc, bedoscope, overview, architecture]
aliases: [Home, BEDO-Scope MOC, Master Overview]
---

# BEDO-Scope Master Overview

> [!summary] Project Overview
> **BEDO-Scope** is a custom-designed, PC-based USB Digital Storage Oscilloscope (DSO) and Arbitrary Waveform Generator (AWG). This project is a full hardware and software co-design, integrating an FPGA for high-speed data acquisition, a Cypress EZ-USB FX3 controller for SuperSpeed USB 3.0 streaming, and a high-performance Python host GUI.

![[BEDO-Scope-Digram.svg]]

## Subsystems Map of Content (MOC)

### 1. Hardware & Analog Frontend (AFE)
The physical board design (KiCad) and analog signal conditioning.
- [[10_Hardware_Overview|10. Hardware Overview Master Document]]
- **Components**:
  - [[11_ADC_Subsystem|11. ADC Subsystem (AD9288)]]
  - [[12_DAC_AWG_Subsystem|12. AWG DAC Subsystem (DAC908E)]]
  - [[13_Digital_Amplifier|13. Programmable Gain Amplifier (LMH6518)]]
  - [[14_Analog_Offset_DAC|14. Scope Offset Control (MCP4728 & MCP4725)]]
  - [[17_Sync_Interface|15. Synchronization Interface (FIN1019MTCX)]]

### 2. FPGA & Digital Logic (Prototype 2)
The Xilinx Vivado (2022.1) project that orchestrates the high-speed data sampling, buffering, hardware FSM control, and external clock synchronization.
- [[20_FPGA_Architecture|20. FPGA Architecture Document]]

### 3. USB Bridge & Firmware
The Cypress EZ-USB FX3 firmware handling the bridging between the FPGA and the Host PC via USB 3.0. Features 4 Auto-DMA channels and direct GPIO manipulation for relay/LED toggles and subsystem enables.
- [[30_USB_FX3_Bridge|30. USB FX3 Firmware Bridge Document]]

### 4. Host PC Software
The Python-based PC application utilizing **PySide6** and **pyqtgraph** for high-performance data visualization. Uses Cypress's `.NET` CyUSB driver for fast, custom bulk transfers.
- [[40_Host_Software_Python|40. Host Software Architecture (Python)]]

---

## Architecture Review & Agent Recommendations

Having mapped out the transition from Prototype 1 to Prototype 2, the system architecture looks very promising. Offloading the low-level I2C/SPI control from the FX3 to the FPGA via a dedicated endpoint (`0x04`) is a massive improvement—it decouples the USB framework from hardware delays and centralizes timing control inside the FPGA.

However, moving into the Implementation Phase, I have identified a few **potential conflicts and bottlenecks** that we must carefully address to ensure the system is stable:

> [!WARNING] **1. USB Streaming vs. Python GUI Thread (Bottleneck)**
> The current Python script performs synchronous USB bulk reads (`ep.XferData`) inside a 50ms Qt `QTimer` (`background_task_tick`), which executes in the **Main GUI Thread**. 
> *   **Issue**: If the FPGA streams data at 80 MSPS, pulling data chunks every 50ms inside the GUI thread will almost certainly drop packets and cause the UI to stutter, especially if pyqtgraph takes longer than expected to render. 
> *   **Recommendation**: We must refactor the Python app to use a dedicated asynchronous backend thread (`QThread` or `threading.Thread`) that loops continuously on `XferData`, pushes the data into a thread-safe Queue or ring buffer, and allows `QTimer` to only read from that buffer for plotting.

> [!CAUTION] **2. Hardware Control Frames over EP 0x04 (Data Loss Risk)**
> The Host PC will send 16-bit frames (3 MSB address + 12 LSB data) to Endpoint `0x04`.
> *   **Issue**: I2C and SPI transactions (to the DACs and PGAs) are extremely slow compared to USB transfers. If the Python app sends three gain adjustments back-to-back, the FPGA might still be shifting out the first SPI command when the second arrives.
> *   **Recommendation**: In our Verilog implementation, the `Hardware Control Module` must include a **Command FIFO**. Endpoint `0x04` should write into this FIFO, and the SPI/I2C state machines should pop commands off the FIFO at their own slower speed.

> [!TIP] **3. GPIF FLAG_A and Backpressure (Architecture Note)**
> The shift to a single-flag architecture (`FLAG_A`) for the GPIF interface simplifies the FX3 code, but places more burden on the FPGA.
> *   **Issue**: The FPGA must accurately respond to `FLAG_A` assertions and only write data to the active thread (e.g. `0x81` or `0x82`).
> *   **Recommendation**: We must ensure the FPGA data FIFOs (for ADC1 and ADC2) are deep enough to buffer ADC samples while the FX3 round-robin scheduler is servicing a different endpoint (e.g., pulling data for the AWG on `0x03`).

> [!IMPORTANT] **4. Clock Domain Crossing (CDC) for the Sync Module**
> The new `FIN1019MTCX` Sync interface allows external clocks to drive the FPGA MMCM.
> *   **Issue**: Switching between the internal local oscillator and an external BNC sync clock on the fly can cause severe glitches in the FPGA, crashing the state machines.
> *   **Recommendation**: In Verilog, we must use a `BUFGMUX` (Glitch-Free Clock Multiplexer) primitive to safely transition between the internal and external clock domains when commanded by the Host PC.

---

## Important Reference Documents
- [[BEDO-Scope Specifications]]
- [[BEDOSCOPE.xlsx]]
- [[99_Important_Plugins_used]]
