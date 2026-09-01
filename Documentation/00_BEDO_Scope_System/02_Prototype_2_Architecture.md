
# BEDO-Scope — Prototype 2 Architecture Analysis

> [!NOTE]
> This document describes the **Next state** (Prototype 2) of the BEDO-Scope system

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

## 2. Prototype 2 Specs VS What was actually built  & tested at Prototype 1

| Feature               | P1 Status         | Value                                                                              | P2 Status         | Value                                |
| --------------------- | ----------------- | ---------------------------------------------------------------------------------- | ----------------- | ------------------------------------ |
| Sample Rate           | ✅ Working         | **50 MHz**                                                                         | ❌ Not implemented | **80 MHz**                           |
| Oscilloscope Channels | ✅ Working         | **2 Channels × 8-bit** (single AD9288)                                             | ❌ Not implemented | **4 Channels × 8-bit** (dual AD9288) |
| Channel LEDs          | ✅ Working         | 2 LEDs                                                                             | ❌ Not implemented | 4 LEDs                               |
| Bandwidth             | ✅ Working         | **5 MHz**                                                                          | ❌ Not implemented | **5 MHz**                            |
| AWG                   | ⚠️ Partial        | Data pipeline works to FPGA, but **no physical DAC on board** — loopback test only | ❌ Not implemented | 1 Channel x 8-bit (single DAC908)    |
| Memory Depth          | ✅ Working         | **8 Ks per channel**                                                               | ❌ Not implemented | **16 Ks per channel**                |
| Sync                  | ❌ Not implemented | —                                                                                  | ❌ Not implemented | Sync In/Out                          |

---

## 3. System Architecture — The Full Data Flow

### 3.1 High-Level Block Diagram

```
┌──────────────────────────────────────────────────────────────────────────────┐
│                              HOST PC                                         │
│  ┌──────────────────────────────────────────────────────────────┐            │
│  │  Python GUI (PySide6 + pyqtgraph)                            │            │
│  │  • CyUSB.dll (.NET) via pythonnet                            │            │
│  │  • Vendor Commands (EP0) → LED, AC/DC coupling, power enable │            │
│  │  • Bulk IN  EP 0x81 → ADC1 data (Ch1+Ch2)                    │            │
│  │  • Bulk IN  EP 0x82 → ADC2 data (Ch3+Ch4)                    │            │
│  │  • Bulk OUT EP 0x03 → AWG waveform data                      │            │
│  │  • Bulk OUT EP 0x04 → HW control frames [working on planning]│            │
│  └──────────────────────┬───────────────────────────────────────┘            │
│                         │ USB 3.0 SuperSpeed                                 │
└─────────────────────────┼────────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼────────────────────────────────────────────────────┐
│    CYPRESS EZ-USB FX3   │    (CYUSB3014)                                     │
│  ┌──────────────────────┴───────────────────────────────────────┐            │
│  │  ARM9 CPU (ThreadX RTOS)                                     │            │
│  │  • 4× Auto-DMA Channels (EP↔GPIF socket, zero-copy)          │            │
│  │  • Vendor Command handler → GPIO toggles (LEDs, relays)      │            │
│  │  • FPGA bitstream download via SPI (Vendor Cmd 0xB2)         │            │
│  │  • Boot sequence: Bootloader → Config FPGA → Slave FIFO      │            │
│  └──────────────────────┬───────────────────────────────────────┘            │
│                         │ GPIF II (16-bit Sync Slave FIFO)                   │
│                         │ PCLK = 100 MHz                                     │
│  GPIO Controls:         │                                                    │
│  • AC/DC Coupling Relays│                                                    │
│  • LED States           │                                                    │
│  • FE_EN, ACQ_EN (power)│                                                    │
│  • ADC1_EN_n, ADC2_EN_n,│                                                    │
│    AWG_EN_n (FPGA)      │                                                    │
└─────────────────────────┼────────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼────────────────────────────────────────────────────┐
│    XILINX SPARTAN-7     │    FPGA                                            │
│  ┌──────────────────────┴───────────────────────────────────────┐            │
│  │  top_module.v                                                │            │
│  │  │                                                           │            │
│  │  ├── clk_wiz_0 (MMCM IP)                                     │            │
│  │  │   ├── clk_FX3_100mhz → FX3 PCLK + Bridge FSM              │            │
│  │  │   ├── clk_ADC_80mhz  → ADC clocks                         │            │
│  │  │   └── clk_AWG_100mhz → DAC write clock                    │            │
│  │  │                                                           │            │
│  │  ├── adc1_reader   (adc_reader.v)                            │            │
│  │  │   ├── Reads 8-bit parallel from ADC1_A (Ch1)              │            │
│  │  │   ├── Reads 8-bit parallel from ADC1_B (Ch2)              │            │
│  │  │   └── Packs into 16-bit → ADC1_FIFO (Ch1|Ch2)             │            │
│  │  ├── adc2_reader   (adc_reader.v)                            │            │
│  │  │   ├── Reads 8-bit parallel from ADC2_A (Ch3)              │            │
│  │  │   ├── Reads 8-bit parallel from ADC2_B (Ch4)              │            │
│  │  │   └── Packs into 16-bit → ADC2_FIFO (Ch3|Ch4)             │            │
│  │  ├── AWG_dac_writer    (dac_writer.v)                        │            │
│  │  │   ├── Reads 16-bit from AWG_FIFO                          │            │
│  │  │   ├── Neglegt FIFO MSB 8-bit                              │            │
│  │  │   └── Writes FIFO LSB 8-bit parallel to DAC (AWG)         │            │
│  │  ├── HW_CMD_control    (HW_control.v)                        │            │
│  │  │   ├── Reads 16-bit from CMD_FIFO                          │            │
│  │  │   ├── PGA_Controller           (LMH6518)                  │            │
│  │  │   │    └── SPI_Controller.v                               │            │
│  │  │   ├── AWG_offset_Controller    (MCP4725)                  │            │
│  │  │   ├── CHx_offset_controller    (MCP4728)                  │            │
│  │  │   │    ├── I2C Controller is shared with                  │            │
│  │  │   │    │    AWG & CHx offset controllers                  │            │
│  │  │   │    └── I2C_Controller                                 │            │
│  │  │   └── Sync_IN_OUT              (FIN1019MTCX)              │            │
│  │  │         ├── Control Sync direction with (SYNC_REn) Pin    │            │
│  │  │         ├── Pass the System Sync clock out  (sync out)    │            │
│  │  │         └── Sync the System with the input clock (sync in)│            │
│  │  │                                                           │            │
│  │  ├── fifo_generator × 4 (Xilinx IP, async, FWFT, 16b,        │            │
│  │  │	  │			        Almost full, Almost empty)            │            │
│  │  │   ├── ADC1_FIFO: ADC→FX3 (wr@80MHz, rd@100MHz)            │            │
│  │  │   ├── ADC2_FIFO: ADC→FX3 (wr@80MHz, rd@100MHz)            │            │
│  │  │   ├── AWG_FIFO:  FX3→DAC (wr@100MHz, rd@100MHz)           │            │
│  │  │   └── CMD_FIFO:  FX3→HW  (wr@100MHz, rd@100MHz)           │            │
│  │  │                                                           │            │
│  │  └── fx3_fifo_controller (Bridge FSM)                        │            │
│  │      ├── endpoint_0x81 "when enabled" (endpoint_IN.v)        │            │
│  │      │   ├── Read 16-bit from ADC1_FIFO                      │            │
│  │      │   └── pass 16-bit to be sent to FX3 FIFO              │            │
│  │      ├── endpoint_0x82 "when enabled" (endpoint_IN.v)        │            │
│  │      │   ├── Read 16-bit from ADC2_FIFO                      │            │
│  │      │   └── pass 16-bit to be sent to FX3 FIFO              │            │
│  │      ├── endpoint_0x03 "when enabled" (endpoint_OUT.v)       │            │
│  │      │   └── write 16-bit to AWG_FIFO                        │            │
│  │      ├── endpoint_0x04  (endpoint_OUT.v)                     │            │
│  │      │   └── write 16-bit to CMD_FIFO                        │            │
│  │      │                                                       │            │
│  │      ├── Round-robin across enabled endpoints + CMD_endpoint │            │
│  │      ├── Drives: faddr, slcs_n, slwr_n, sloe_n, slrd_n       │            │
│  │      ├── Reads: FLAG_A (current thread DMA ready),           │            │
│  │      │       ADC1_EN_n,ADC2_EN_n,AWG_EN_n (endpoints enable) │            │
│  │      └── Tri-state bus control (OE_N based)                  │            │
│  │                                                              │            │
│  └──────────────────────────────────────────────────────────────┘            │
└─────────────────────────┬────────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼────────────────────────────────────────────────────┐
│    ANALOG FRONTEND      │    (PCB)                                           │
│  ┌──────────────────────┴──────────────────────────────────────┐             │
│  │  Scope Input Path (P2: 4 channels):                         │             │
│  │    BNC → AC/DC Coupling → 50x Attenuator → Input Buffer     │             │
│  │    (BUF802) → DC Offset & Bias Control (OPA140 &            │             │
│  │    TMUX4053)→ PGA (LMH6518) → AD9288 (Dual 8-bit, 80 MSPS)  │             │
│  │                                                             │             │
│  │                                                             │             │
│  │  AWG Output Path (P2: 1 Channel):                           │             │
│  │    [FPGA Data] → DAC908E (8-bit, 100MSPS) → Ofsset          │             │
│  │    Control (MCP4725) → BNC                                  │             │
│  │                                                             │             │
│  │  Sync In/Out Path (P2: 1 Channel):                          │             │
│  │     Sync In case (SYNC_REn → HIGH) "Default" :              │             │
│  │       BNC → Direction control (FIN1019) -> System clock     │             │
│  │     Sync Out case (SYNC_REn Low) :                          │             │
│  │       System clock → Direction control (FIN1019) -> BNC     │             │
│  └─────────────────────────────────────────────────────────────┘             │
└──────────────────────────────────────────────────────────────────────────────┘
```

### 3.2 Clock Architecture (Prototype 2)

| Clock            | Frequency               | Source                 | Consumers                                                   |
| ---------------- | ----------------------- | ---------------------- | ----------------------------------------------------------- |
| `sys_clk_p`      | 100 MHz (board crystal) | PCB crystal oscillator | MMCM input                                                  |
| `clk_FX3_100mhz` | 100 MHz                 | MMCM output            | FX3 PCLK, Bridge FSM, DAC FIFO write side                   |
| `clk_ADC_80mhz`  | 80 MHz                  | MMCM output            | ADC 1 & 2 encode clocks (A & B), ADC reader, ADC FIFO write |
| `clk_AWG_100mhz` | 100 MHz                 | MMCM output            | AWG DAC clock, DAC Right Clock, DAC write, AWG FIFO Read    |

All clock forwarding to external pins uses **ODDR** primitives (clean, glitch-free).

### 3.3 USB Endpoint Map (Prototype 2)

| Endpoint | Direction     | FPGA Thread (`faddr`) | What It Carries                                    | P2 Status                              |
| -------- | ------------- | --------------------- | -------------------------------------------------- | -------------------------------------- |
| `0x81`   | IN (FPGA→PC)  | `2'b00`               | ADC1: Ch1 (low 8b) + Ch2 (high 8b) packed 16-bit   | ✅ Working (P1)                         |
| `0x82`   | IN (FPGA→PC)  | `2'b01`               | ADC2: Ch3 (low 8b) + Ch4 (high 8b) packed 16-bit   | ⚠️ Loopback only (P1)                  |
| `0x03`   | OUT (PC→FPGA) | `2'b10`               | AWG waveform data (16-bit, only lower 8 bits used) | ⚠️ Pipeline only, no physical DAC (P1) |
| `0x04`   | OUT (PC→FPGA) | `2'b11`               | 16-bit HW Control Commands                         | ❌ Not implemented in P1 or P2          |

---

## 4. Layer-by-Layer Deep Dive

### 4.1 Hardware Layer (PCB — KiCad)

**What exists on the Prototype 2 board:**

| Component               | Part                                            | Qty in P2             | Interface          | Controller |
| ----------------------- | ----------------------------------------------- | --------------------- | ------------------ | ---------- |
| ADC                     | **[[11_ADC_Subsystem\|AD9288]]**                | 2 (dual channel)      | 8-bit parallel × 2 | FPGA       |
| DAC (AWG)               | **[[12_DAC_AWG_Subsystem\|DAC908E_2K5]]**       | 1 (single channel)    | 8-bit parallel     | FPGA       |
| PGA                     | **[[13_Digital_Amplifier\|LMH6518]]**           | 4 (1 per ADC channel) | SPI                | FPGA       |
| Offset DAC (Scope)      | **[[14_Analog_Offset_DAC\|MCP4728]]**           | 1 (4 Channels)        | I2C                | FPGA       |
| Offset DAC (AWG)        | **[[16_AWG_Fine_Offset_Digital_Pot\|MCP4725]]** | 1 (single Channels)   | I2C                | FPGA       |
| Sync Transceiver        | **[[17_Sync_Interface\|FIN1019MTCX]]**          | 1                     | GPIO               | FPGA       |
| AC/DC Coupling Mux      | TMUX4053                                        | Per channel           | GPIO               | FX3        |
| TERM "Impedance" Relays | Present                                         | Per channel           | GPIO               | FPGA       |
| 50x Attenuator Relays   | Present                                         | Per channel           | GPIO               | FPGA       |
| Channel state LEDs      | Present                                         | Per channel           | GPIO               | FX3        |

### 4.2 FPGA Layer (Verilog — Vivado)

**Actual source files in P2:**

| File                  | Purpose                                                         | Lines |
| --------------------- | --------------------------------------------------------------- | ----- |
| top_module.v          | Top-level: clocks, tri-state bus, module instantiation          | -     |
| adc_reader.v          | Captures 2 x 8-bit ADC data, packs into 16-bit words            | -     |
| dac_writer.v          | Write LSB 8-bit AWG data to DAC                                 | -     |
| HW_control.v          | Read CMD_FIFO and send SPI or I2C HW control signal             | -     |
| SPI_Controller.v      | take 8-bit data and send through SPI standard                   | -     |
| I2C_Controller.v      | take 8-bit data and send through I2C standard                   | -     |
| fx3_fifo_controller.v | Bridge FSM: Round-robin across enabled endpoints for Slave FIFO | -     |
| endpoint_IN.v         | Take 16-bit Data and Pass them to 16-bit FIFO                   | -     |
| endpoint_OUT.v        | Read 16-bit Data from FIFO and Pass them for upper Module       | -     |

**Xilinx IPs used:**
- **Clocking Wizard:** `clk_wiz_0` — MMCM clock generator (input crystal → 100 MHz + 80 MHz)
- **FIFO Generator:** `fifo_generator_0` — Async FIFO (independent clocks, First-Word-Fall-Through, 16-bit)

**What the FPGA does NOT have in P2:**
- ❌ There's no modules implemented yet, a new Vivado project will be created for P2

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
4. PC app sends FPGA bitstream (`top_module.bin`) via Vendor Command `0xB2`
5. FX3 configures FPGA over SPI (Slave Serial mode)
6. FX3 switches I/O matrix to Slave FIFO mode
7. 4× Auto DMA channels are created
8. System is ready for data streaming

**FX3 DMA configuration (P2):**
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
- `0xA6` — Endpoint Enable control

**What's NOT in the Python app for P2:**
- ❌ Signal processing functions
- ❌ Waveform Drawing for AWG

### 4.5 Additional Software (Experimental)
> [!NOTE]
> Neglected until Confirming HW,FPGA and FX3 functions then maybe used for new PC APP instead of python app

| Directory                                                                     | What                                              | Status                                                                                   |
| ----------------------------------------------------------------------------- | ------------------------------------------------- | ---------------------------------------------------------------------------------------- |
| [SW/Cpp_App/](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Cpp_App)           | C++ backend using Mongoose (embedded HTTP server) | Experimental — appears to be a WebSocket bridge for streaming USB data to a web frontend |
| [SW/Web_Frontend/](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Web_Frontend) | Vite.js web frontend                              | Experimental — likely a browser-based oscilloscope UI                                    |

---

## 5. Known Issues & Architectural Debt at P1 need to be tested and fix at P2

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

### P1 Missing for P2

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
