# BEDO-Scope — Prototype 1 Architecture Analysis

> [!NOTE]
> This document describes the **current state** (Prototype 1 as-built) of the BEDO-Scope system.

---

## 1. What Is BEDO-Scope?

A **PC-based USB Digital Storage Oscilloscope (DSO) and Arbitrary Waveform Generator (AWG)**. It's a full hardware/software co-design project with three major domains:

| Domain | Role | Key Technology |
|--------|------|---------------|
| **Hardware (PCB)** | Analog signal conditioning + data conversion | KiCad, discrete analog ICs |
| **FPGA** | High-speed data routing, buffering, clock generation | Xilinx Spartan-7 (`xc7s25ftgb196`), Vivado 2022.1, Verilog |
| **Firmware (FX3)** | USB 3.0 SuperSpeed bridge between FPGA and PC | Cypress EZ-USB FX3 (`CYUSB3014`), C (ThreadX RTOS) |
| **Host Software** | GUI, plotting, user control | Python 3 (PySide6 + pyqtgraph + CyUSB.dll via pythonnet) |

---

## 2. Prototype 1 Specs (What Was Actually Built & Tested)

| Feature               | P1 Status         | Value                                                                              |
| --------------------- | ----------------- | ---------------------------------------------------------------------------------- |
| Sample Rate           | ✅ Working         | **50 MHz**                                                                         |
| Oscilloscope Channels | ✅ Working         | **2 Channels × 8-bit** (single AD9288)                                             |
| Channel LEDs          | ✅ Working         | 2 LEDs                                                                             |
| Bandwidth             | ✅ Working         | **5 MHz**                                                                          |
| AWG                   | ⚠️ Partial        | Data pipeline works to FPGA, but **no physical DAC on board** — loopback test only |
| Memory Depth          | ✅ Working         | **8 Ks per channel**                                                               |
| Sync                  | ❌ Not implemented | —                                                                                  |

---

## 3. System Architecture — The Full Data Flow

### 3.1 High-Level Block Diagram

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              HOST PC                                        │
│  ┌────────────────────────────────────────────────────────────┐             │
│  │  Python GUI (PySide6 + pyqtgraph)                          │             │
│  │  • CyUSB.dll (.NET) via pythonnet                          │             │
│  │  • Vendor Commands (EP0) → LED, AC/DC coupling             │             │
│  │  • Bulk IN  EP 0x81 → ADC1 data (Ch1+Ch2)                  │             │
│  │  • Bulk IN  EP 0x82 → ADC2 data (Ch3+Ch4) [P2 only]        │             │
│  │  • Bulk OUT EP 0x03 → AWG waveform data                    │             │
│  │  • Bulk OUT EP 0x04 → HW control frames [P2 planned]       │             │
│  └──────────────────────┬─────────────────────────────────────┘             │
│                         │ USB 3.0 SuperSpeed                                │
└─────────────────────────┼───────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼───────────────────────────────────────────────────┐
│    CYPRESS EZ-USB FX3   │    (CYUSB3014)                                    │
│  ┌──────────────────────┴─────────────────────────────────────┐             │
│  │  ARM9 CPU (ThreadX RTOS)                                   │             │
│  │  • 4× Auto-DMA Channels (EP↔GPIF socket, zero-copy)        │             │
│  │  • Vendor Command handler → GPIO toggles (LEDs, relays)    │             │
│  │  • FPGA bitstream download via SPI (Vendor Cmd 0xB2)       │             │
│  │  • Boot sequence: Bootloader → Config FPGA → Slave FIFO    │             │
│  └──────────────────────┬─────────────────────────────────────┘             │
│                         │ GPIF II (16-bit Sync Slave FIFO)                  │
│                         │ PCLK = 100 MHz                                    │
│  GPIO Controls:         │                                                   │
│  • AC/DC Coupling Relays│                                                   │
│  • LED States           │                                                   │
│  • FE_EN, ACQ_EN (power)│                                                   │
└─────────────────────────┼───────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼───────────────────────────────────────────────────┐
│    XILINX SPARTAN-7     │    FPGA                                           │
│  ┌──────────────────────┴─────────────────────────────────────┐             │
│  │  top_module.v                                              │             │
│  │  ├── clk_wiz_0 (MMCM IP)                                   │             │
│  │  │   ├── clk_100mhz → FX3 PCLK + Bridge FSM                │             │
│  │  │   └── clk_50mhz  → ADC clocks + DAC logic               │             │
│  │  │                                                         │             │
│  │  ├── adc_reader                                            │             │
│  │  │   ├── Reads 8-bit parallel from ADC_A (Ch1)             │             │
│  │  │   ├── Reads 8-bit parallel from ADC_B (Ch2)             │             │
│  │  │   ├── Packs into 16-bit → FIFO1 (Ch1|Ch2)               │             │
│  │  │   └── Packs into 16-bit → FIFO2 (loopback in P1)        │             │
│  │  │                                                         │             │
│  │  ├── fifo_generator_0 × 3 (Xilinx IP, async, FWFT, 16b)    │             │
│  │  │   ├── FIFO1: ADC→FX3 (wr@50MHz, rd@100MHz)              │             │
│  │  │   ├── FIFO2: ADC→FX3 (wr@50MHz, rd@100MHz)              │             │
│  │  │   └── DAC FIFO: FX3→DAC (wr@100MHz, rd@50MHz)           │             │
│  │  │                                                         │             │
│  │  ├── fx3_fifo_controller (Bridge FSM)                      │             │
│  │  │   ├── Round-robin arbiter across endpoints              │             │
│  │  │   ├── Drives: faddr, slcs_n, slwr_n, sloe_n, slrd_n     │             │
│  │  │   ├── Reads: FLAG_A (current thread DMA ready)          │             │
│  │  │   ├── Tri-state bus control (OE_N based)                │             │
│  │  │   └── Note: No write_budget → endpoint starvation bug   │             │
│  │  │                                                         │             │
│  │  └── ltc2630_spi_dac                                       │             │
│  │      └── SPI DAC controller (LTC2630 — P1 test DAC)        │             │
│  └────────────────────────────────────────────────────────────┘             │
└─────────────────────────┬───────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼───────────────────────────────────────────────────┐
│    ANALOG FRONTEND      │    (PCB)                                          │
│  ┌──────────────────────┴─────────────────────────────────────┐             │
│  │  Scope Input Path (P1: 2 channels):                        │             │
│  │  BNC → AC/DC Coupling → Resistor Scaling                   │             │
│  │       → [No PGA in P1] → AD9288 (Dual 8-bit, 50 MSPS)      │             │
│  │                                                            │             │
│  │  AWG Output Path (P1: loopback only):                      │             │
│  │  [No physical DAC908 on board]                             │             │
│  │  Data routed internally in FPGA for pipeline validation    │             │
│  └────────────────────────────────────────────────────────────┘             │
└─────────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Clock Architecture (Prototype 1)

| Clock | Frequency | Source | Consumers |
|-------|-----------|--------|-----------|
| `sys_clk_p` | Unknown (board crystal) | PCB oscillator | MMCM input |
| `clk_100mhz` | 100 MHz | MMCM output | FX3 PCLK, Bridge FSM, DAC FIFO write side |
| `clk_50mhz` | 50 MHz | MMCM output | ADC encode clocks (A & B), ADC reader, DAC FIFO read side |

All clock forwarding to external pins uses **ODDR** primitives (clean, glitch-free).

### 3.3 USB Endpoint Map (Prototype 1)

| Endpoint | Direction | FPGA Thread (`faddr`) | What It Carries | P1 Status |
|----------|-----------|----------------------|-----------------|-----------|
| `0x81` | IN (FPGA→PC) | `2'b00` | ADC1: Ch1 (low 8b) + Ch2 (high 8b) packed 16-bit | ✅ Working |
| `0x82` | IN (FPGA→PC) | `2'b01` | ADC2: Loopback of AWG data (no real Ch3/Ch4 hardware) | ⚠️ Loopback only |
| `0x03` | OUT (PC→FPGA) | `2'b10` | AWG waveform data (16-bit, only lower 8 bits used) | ⚠️ Pipeline only, no physical DAC |
| `0x04` | OUT (PC→FPGA) | — | HW Control Commands | ❌ Not implemented in P1 |

---

## 4. Layer-by-Layer Deep Dive

### 4.1 Hardware Layer (PCB — KiCad)

**What exists on the Prototype 1 board:**

| Component | Part | Qty in P1 | Interface | Controller |
|-----------|------|-----------|-----------|------------|
| ADC | AD9288BSTZ-80 | 1 (dual channel) | 8-bit parallel × 2 | FPGA |
| DAC (AWG) | **Not populated** | 0 | — | — |
| PGA | **Not populated** | 0 | — | — |
| Offset DAC (Scope) | **Not populated** | 0 | — | — |
| Offset DAC (AWG) | **Not populated** | 0 | — | — |
| Sync Transceiver | **Not populated** | 0 | — | — |
| AC/DC Relays | Present | Per channel | GPIO | FX3 |
| Gain Muxes | Present | Per channel | GPIO (static) | FPGA (hardcoded) |
| LEDs | Present | 2 | GPIO | FX3 |

> [!IMPORTANT]
> In Prototype 1, the analog frontend is **minimal** — there are no programmable gain amplifiers (LMH6518), no offset DACs (MCP4728/MCP4725), no physical AWG DAC (DAC908), and no sync interface. The gain mux selects are **hardcoded** in `top_module.v` (lines 64–77) to fixed values.

### 4.2 FPGA Layer (Verilog — Vivado)

**Actual source files in P1:**

| File                                                                                                                                                            | Purpose                                                | Lines |
| --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------ | ----- |
| [top_module.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v)                   | Top-level: clocks, tri-state bus, module instantiation | 272   |
| [fx3_fifo_controller.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v) | Bridge FSM: round-robin arbiter for Slave FIFO         | ~700  |
| [adc_reader.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/adc_reader.v)                   | Captures 8-bit ADC data, packs into 16-bit words       | ~130  |
| [ltc2630_spi_dac.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/ltc2630_spi_dac.v)         | SPI controller for LTC2630 test DAC                    | ~100  |
| [adc_simulator.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/adc_simulator.v)             | Test bench: generates fake ADC data                    | ~80   |
| [CLK_Out_Test.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/CLK_Out_Test.v)               | Debug: outputs clock on a pin for probing              | ~50   |

**Xilinx IPs used:**
- `clk_wiz_0` — MMCM clock generator (input crystal → 100 MHz + 50 MHz)
- `fifo_generator_0` — Async FIFO (independent clocks, First-Word-Fall-Through, 16-bit)

**What the FPGA does NOT have in P1:**
- ❌ No SPI controller for LMH6518 PGAs (the `ltc2630_spi_dac` is for a test DAC, not the PGA)
- ❌ No I2C controller for MCP4728 / MCP4725 offset DACs
- ❌ No Hardware Control Module (EP 0x04 decoder)
- ❌ No Synchronization Module
- ❌ No ADC1_EN / ADC2_EN / AWG_EN enable pin handling
- ❌ No write_budget in the Bridge FSM (known starvation bug)
- ❌ No command FIFO for slow-speed control path

### 4.3 FX3 Firmware Layer (C — Eclipse/Cypress SDK)

**Key source files:**

| File                                                                                                                  | Purpose                                                                |
| --------------------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------- |
| [cyfxslfifosync.c](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxslfifosync.c)       | Main firmware: DMA setup, USB events, vendor commands, Slave FIFO init |
| [cyfxslfifosync.h](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxslfifosync.h)       | Constants, endpoint definitions                                        |
| [cyfxconfigfpga.c](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxconfigfpga.c)       | FPGA configuration via SPI (bitstream download)                        |
| [cyfxgpif2config.h](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxgpif2config.h)     | GPIF II state machine descriptors (generated by GPIF II Designer)      |
| [cyfxslfifousbdscr.c](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxslfifousbdscr.c) | USB descriptors (VID/PID, endpoint configs)                            |

**FX3 boot sequence:**
1. USB host detects Bootloader PID (`0x00F3`)
2. Python app flashes `ConfigFpgaSlaveFifoSync.img` to FX3 RAM
3. FX3 re-enumerates as Application PID (`0x00F1`)
4. Python app sends FPGA bitstream (`top_module.bin`) via Vendor Command `0xB2`
5. FX3 configures FPGA over SPI (Slave Serial mode)
6. FX3 switches I/O matrix to Slave FIFO mode
7. 4× Auto DMA channels are created
8. System is ready for data streaming

**FX3 DMA configuration (P1):**
- Buffer size: **1024 bytes** per buffer
- Buffer count: **4 buffers** per channel
- Total buffering: ~4 KB per endpoint
- At 100 MB/s data rate, this fills in **~40 µs** ← very tight

**FX3 GPIF II configuration:**
- 16-bit Synchronous Slave FIFO
- PCLK driven by FPGA at 100 MHz
- FLAG_A = `CTL[4]` mapped to function `0x18` (PARTIAL_FLAG — current thread)
- Two GPIF Designer projects exist: `_v1` and `_v2`

### 4.4 Host Software Layer (Python)

**Single file:** [PY_Test_Script.py](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Python_Scripts/PY_Test_Script.py) (~36 KB, ~900+ lines)

**Stack:**
- `PySide6` — Qt GUI framework
- `pyqtgraph` — Hardware-accelerated plotting
- `pythonnet` (`clr`) — Bridge to Cypress CyUSB.dll (.NET driver)

**Architecture:**
- **Single-threaded GUI** with a `QTimer` at 50 ms interval
- Each tick: synchronous `ep.XferData()` → pull 64-byte chunks × 32 = 2048 bytes per endpoint
- Immediate demux + plot update in the same tick
- **Recovery worker** thread: polls for FX3 bootloader, reflashes firmware, reloads FPGA bitstream

**Vendor commands implemented:**
- `0xA5` — LED state control
- `0x5A` — AC/DC coupling relay control

**What's NOT in the Python app for P1:**
- ❌ No dedicated data-fetching background thread (everything is synchronous in GUI thread)
- ❌ No EP 0x04 hardware control frame support
- ❌ No FX3 subsystem enable commands (GPIO[22], [23], [25])
- ❌ No PGA gain/offset UI controls

### 4.5 Additional Software (Experimental)

| Directory | What | Status |
|-----------|------|--------|
| [SW/Cpp_App/](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Cpp_App) | C++ backend using Mongoose (embedded HTTP server) | Experimental — appears to be a WebSocket bridge for streaming USB data to a web frontend |
| [SW/Web_Frontend/](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Web_Frontend) | Vite.js web frontend | Experimental — likely a browser-based oscilloscope UI |

---

## 5. Known Issues & Architectural Debt (from Documentation)

### Critical FPGA Bugs

| #   | Issue                       | Severity    | Root Cause                                                                          | File                                                                                                                                                            |
| --- | --------------------------- | ----------- | ----------------------------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| 1   | **FSM Endpoint Starvation** | 🔴 Critical | No `write_budget` in `ST_WRITE` — one endpoint monopolizes the bus                  | [fx3_fifo_controller.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v) |
| 2   | **SLWR_N Race Condition**   | 🔴 Critical | `flag_ready` not registered through synchronizer — write-after-full crashes FX3 DMA | [fx3_fifo_controller.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v) |
| 3   | **FLAG_A Stuck**            | 🔴 Critical | Combination of GPIF pipeline latency + no write budget + race condition             | System-wide                                                                                                                                                     |
| 4   | **Continuous Read Lockup**  | 🟡 High     | GPIF thread address switching latency not respected                                 | [fx3_fifo_controller.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v) |

### Software Bottlenecks

| #   | Issue                        | Severity  | Impact                                                |
| --- | ---------------------------- | --------- | ----------------------------------------------------- |
| 5   | **GUI-thread USB reads**     | 🟡 High   | UI stutter, packet drops at high sample rates         |
| 6   | **64-byte chunk size**       | 🟡 High   | 32 system calls per 2 KB — massive overhead           |
| 7   | **FX3 DMA buffer too small** | 🟠 Medium | Only 4 KB buffering per channel at 100 MB/s data rate |

### Missing for P2

| #   | What's Missing                             | Domain       |
| --- | ------------------------------------------ | ------------ |
| 8   | Hardware Control Module (EP 0x04 decoder)  | FPGA         |
| 9   | SPI controller for LMH6518 PGA             | FPGA         |
| 10  | I2C controller for MCP4728/MCP4725         | FPGA         |
| 11  | Synchronization Module (BUFGMUX)           | FPGA         |
| 12  | Command FIFO for control path              | FPGA         |
| 13  | ADC1_EN / ADC2_EN / AWG_EN enable handling | FPGA + FX3   |
| 14  | Second ADC (4-channel support)             | FPGA + HW    |
| 15  | Physical DAC908 AWG output                 | FPGA + HW    |
| 16  | Background USB data thread                 | Python       |
| 17  | EP 0x04 + subsystem enable vendor commands | Python + FX3 |

---

## 6. Summary — How I Understand Prototype 1

**Prototype 1 is a working proof-of-concept** that validated the core data pipeline:

```
Analog Input → AD9288 (2ch, 50 MSPS) → FPGA FIFOs → FX3 Bridge FSM → USB 3.0 → Python GUI → pyqtgraph plot
```

It also validated the reverse path (AWG) at the loopback level:

```
Python → USB EP 0x03 → FX3 DMA → FPGA FIFO → LTC2630 SPI DAC (test DAC, not final DAC908)
```

**What works:** The fundamental data streaming pipeline is proven. ADC data gets from the analog world to the screen. The FX3 boot sequence (bootloader → firmware flash → FPGA config → Slave FIFO mode) is solid.

**What's fragile:** The FPGA Bridge FSM has critical timing bugs (starvation, race conditions, FLAG_A deadlocks). The Python GUI is single-threaded and uses tiny USB transfer sizes. The FX3 DMA buffers are undersized.

**What's completely missing for P2:** All the "smart" hardware control (PGA gain, offset DAC, sync) is not implemented at any layer. The FPGA has no SPI/I2C controllers for the AFE components. The Python app has no UI for these controls. The FX3 firmware has no subsystem enable vendor commands.

---

> I'm now ready to hear about **your Prototype 2 architecture**. Please share your design and I'll help analyze, enhance, or redesign it. I'll ask questions wherever data is missing rather than assume.
