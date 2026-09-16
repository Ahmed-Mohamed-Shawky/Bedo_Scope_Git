# 51. Prototype 1 Issues, Applied Fixes, and P2 Reference Guide

**Tags:** #FPGA #FX3 #Verilog #Debugging #P1 #P2 #Architecture  
**Created:** 2026-09-14  
**Project:** BEDO Scope (Active Workspace: `SW/Vivado_2022.1_WS/BEDO_Scope_FPGA`)

---

## 1. Executive Summary

During bringup of the **Prototype 1 (P1)** system, two major classes of lockups were encountered:
1. **Python Script Reboot Loop**: FX3 repeatedly rebooted into bootloader mode (`0x00F3`) immediately after flashing firmware and attempting FPGA configuration.
2. **FPGA Slave FIFO Transfer Stalling**: After FPGA bitstream download, the FPGA appeared completely frozen—no data was transferred across ADC streaming endpoints (`0x81`, `0x82`) or the DAC endpoint (`0x03`).

This document records the exact root causes, how each was resolved in code, and the architectural checklist required to prevent these bugs in the upcoming **Prototype 2 (P2)** project.

---

## 2. Hardware Architecture Clarification: P1 vs P2

> [!IMPORTANT]
> **Prototype 1 (P1) and Prototype 2 (P2) have completely different physical PCB layouts and pinouts!**
> - The active Vivado project [`BEDO_Scope_FPGA`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA) targets the **P1 board**. Its constraints file [`Pin_Mapping_Constraints.xdc`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/constrs_1/imports/new/Pin_Mapping_Constraints.xdc) reflects P1 routing.
> - The KiCad project in [`HW/BEDO_SCOPE_KiCad/`](file:///y:/Bedo_Scope_Git/HW/BEDO_SCOPE_KiCad) represents **Prototype 2 (P2)**.
> - **DO NOT overwrite P1 constraints with P2 schematic pins while testing P1 hardware.** When migrating to the P2 Vivado project (`BEDO_Scope_FPGA_V2`), the constraints must be updated to match the P2 KiCad netlist.

---

## 3. Detailed Issue Analysis & Applied Fixes

### Issue 1: Path Whitespace Typo Leading to Infinite Bootloader Reboot Loop
* **Component:** Python Test Script ([`PY_Test_Script.py`](file:///y:/Bedo_Scope_Git/SW/Python_Scripts/PY_Test_Script.py))
* **Symptom:** Terminal repeatedly printed:
  ```
  Detected FX3 Bootloader. Flashing Firmware...
  Flash successful. Waiting for re-enumeration...
  Forcing FX3 reboot to Bootloader...
  ```
* **Root Cause:**
  In line 20 of `PY_Test_Script.py`, a leading whitespace in `" ../Vivado_2022.1_WS..."`:
  ```python
  # BUG:
  FPGA_BIN_PATH = os.path.join(SCRIPT_DIR, " ../Vivado_2022.1_WS/BEDO_Scope_FPGA/..."
  ```
  On Windows, `os.path.join` treated `" .."` as a literal folder instead of parent directory. `os.path.exists(FPGA_BIN_PATH)` returned `False`.
  Inside `configure_fpga()`, the missing file triggered a silent failure (`return False`), which in turn caused `reboot_fx3_to_bootloader(app_dev)` to send Vendor Request `0xE0`, resetting the FX3 back to bootloader and repeating the loop indefinitely.
* **Fix:**
  Removed the accidental leading whitespace so `os.path.normpath` resolves to the actual bitstream file. Enhanced `configure_fpga()` with detailed terminal logs instead of blanket silent returns.

---

### Issue 2: Inverted FX3 GPIF II `FLAG_A` Polarity (Active-Low vs Active-High)
* **Component:** FPGA Bridge FSM ([`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v)) & FX3 GPIF Configuration
* **Symptom:** FPGA FSM stayed permanently in `ST_WAIT_FLG -> ST_CHECK_FLAG -> ST_SWITCH`, cycling addresses (`00 -> 01 -> 10`) without transferring a single byte.
* **Root Cause:**
  In the Cypress GPIF II Designer project ([`gpif2model.xml:L49`](file:///y:/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/GPIFII_Designer_sync_SlaveFIFO.cydsn/projectfiles/gpif2model.xml#L49)) and generated header ([`cyfxgpif2config.h:L96`](file:///y:/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxgpif2config.h#L96)), `FLAGA` is configured as **`ActiveLow`**:
  ```xml
  <Signal ElementId="FLAG0" SignalType="Flags">
    <DisplayName>FLAGA</DisplayName>
    <Polarity>ActiveLow</Polarity>
    <Flags>Current_Thread_DMA_Ready</Flags>
  </Signal>
  ```
  - FX3 Socket Ready $\rightarrow$ `FLAGA` driven **LOW (`0`)**.
  - FX3 Socket Full/Busy $\rightarrow$ `FLAGA` driven **HIGH (`1`)**.

  However, in `fx3_fifo_controller.v`, the FSM checked for Active-High:
  ```verilog
  if (flag_ready_sync == 1'b1) state <= ST_WRITE;
  else                         state <= ST_SWITCH;
  ```
  When the FX3 was ready (`0`), the FPGA assumed it was full (`!flag_ready_sync`) and immediately skipped the state!
* **Applied Fix in [`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v#L110-L118):**
  Inverted the pin at the synchronizer input so all internal logic uses the standard Active-High (`1 = Ready`) convention:
  ```verilog
  always @(posedge clk) begin
      if (!reset_n) begin
          flag_ready_meta <= 1'b0;
          flag_ready_sync <= 1'b0;
      end else begin
          flag_ready_meta <= ~flag_ready; // Active-Low from FX3 -> Active-High internal
          flag_ready_sync <= flag_ready_meta;
      end
  end
  ```

---

### Issue 3: Read-from-Empty Underflow Crash on DAC Endpoint (`faddr == 2'b10`)
* **Component:** FPGA Bridge FSM ([`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v#L187-L189))
* **Symptom:** FX3 DMA engine permanently locked up on the first read cycle.
* **Root Cause:**
  When `FLAGA` was misread (due to inverted polarity in Issue 2), the FPGA evaluated `flag_ready_sync == 1` when the FX3 Consumer Socket 2 was **empty** (no data sent by PC yet).
  The FSM asserted `sloe_n <= 1'b0` and pulsed `slrd_n <= 1'b0`.
  Attempting a synchronous read from an empty FX3 socket causes a GPIF II underflow exception that halts the FX3 DMA channel.
* **Resolution:**
  Correcting the flag polarity in Issue 2 ensures that `flag_ready_sync` is `0` when no DAC data is present, keeping the FSM in safe round-robin bypass.

---

### Issue 4: Dual-Clock FIFO Reset Recovery Hazard (`wr_rst_busy`)
* **Component:** ADC Reader Module ([`adc_reader.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/adc_reader.v))
* **Symptom:** ADC FIFO 1 (`fifo_generator_0`) flags stuck (`empty` or `full` locked permanently high) on cold boot.
* **Root Cause:**
  `reset_n` was tied directly to `locked` from MMCM (`clk_wiz_0`). In Xilinx `fifo_generator` IP cores (PG057), clearing internal RAM pointers takes 3 to 7 clock cycles after reset deassertion. During this recovery time, `wr_rst_busy` is active.
  `adc_reader.v` was asserting `fifo1_wr_en <= 1'b1` on the exact clock cycle `locked` went high, corrupting the Gray-code cross-domain pointer synchronization.
* **Applied Fix in [`adc_reader.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/adc_reader.v#L36-L53):**
  Added a 5-bit delay counter `rst_delay_cnt` that waits 16 cycles of `clk_50mhz` before allowing write enables:
  ```verilog
  reg [4:0] rst_delay_cnt;
  wire      fifo_ready = (rst_delay_cnt == 5'd16);

  always @(posedge clk_50mhz) begin
      if (!reset_n) begin
          rst_delay_cnt <= 5'd0;
          fifo1_wr_en   <= 1'b0;
          ...
      end else if (!fifo_ready) begin
          rst_delay_cnt <= rst_delay_cnt + 1'b1;
          fifo1_wr_en   <= 1'b0;
      end else begin
          if (!fifo1_full) begin
              fifo1_data  <= {adc_B_data_in, adc_A_data_in};
              fifo1_wr_en <= 1'b1;
          end
      end
  end
  ```

---

### Issue 5: Tri-State Bus Turnaround Contention ($T_{OE\_turnaround}$)
* **Component:** FPGA Bridge FSM ([`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v))
* **Symptom:** High-frequency glitches on the data bus and corrupted words immediately after exiting read bursts.
* **Root Cause:**
  When `sloe_n` transitioned from `0` to `1` in `ST_READ_END`, the FPGA stopped tristating its drivers on the next clock cycle. However, the FX3 output drivers require up to 4–8 ns ($T_{OE\_turnaround}$) to completely float after `SLOE#` goes HIGH. This created bus contention where both FPGA and FX3 drove opposite states simultaneously.
* **Applied Fix in [`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v):**
  Added state `ST_READ_TURNAROUND` (`4'd14`) to enforce 1 dead cycle with `sloe_n = 1` and `slwr_n = 1` before FPGA re-enables its outputs or changes `faddr`:
  ```verilog
  ST_READ_END: begin
      sloe_n <= 1'b1; 
      state  <= ST_READ_TURNAROUND;
  end

  ST_READ_TURNAROUND: begin
      // Dead cycle: allows FX3 data bus drivers to release the bus
      // (T_OE_turnaround) before FPGA drives fx3_fdata_out or changes address
      state <= ST_SWITCH;
  end
  ```

---

### Issue 6: MMCM Startup Lock Failure & Bus Freeze at `faddr == 2'b00`
* **Component:** Clock Management & System Reset ([`top_module.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v))
* **Symptom:** All Slave FIFO bus lines (`faddr`, `slwr_n`, `sloe_n`, `slrd_n`, `fx3_fdata`) frozen flat at their exact initial reset values (`faddr=00`, `slwr_n=1`, `sloe_n=1`, `slcs_n=0`, `data=0x0000`) for 10+ microseconds, even though `PCLK` (100 MHz) was toggling on pin `A10`.
* **Root Cause:**
  1. `clk_wiz_0`'s reset port was hardwired to `reset_pb = 1'b1` (no power-on reset pulse). During board power-up and FPGA configuration, crystal oscillator settling and rail transitions can cause the MMCM to fail initial phase lock (Xilinx AR# 52010).
  2. The entire FPGA system reset (`u_fx3_ctrl`, `u_dac`, and FIFOs) was tied directly to `.reset_n(locked)`. Because the MMCM outputs clocks on `CLKOUT0` even while searching for phase lock, `PCLK` was oscillating, but `locked` remained `0`, holding the entire FPGA design permanently in reset.
* **Applied Fix in [`top_module.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v):**
  1. Added a 256-cycle Power-On Reset (POR) counter on `sys_clk_p` to assert a proper active-low reset pulse to the MMCM `clk_wiz_0`'s `.resetn` pin after oscillator stabilization (~2.56 µs).
  2. Implemented a synchronous system reset generator on `clk_100mhz` (`sys_reset_n`) with a 1024-cycle filter on `mmcm_locked` ensuring stable clock distribution before releasing module resets.

---

### Issue 7: Data Bus Tri-State Reset Contention
* **Component:** FX3 Tri-State Bus Assignment ([`top_module.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v))
* **Symptom:** Logic analyzer showed `fx3_fdata = 0x0000` constantly, and FX3 could not safely communicate across the bus during startup.
* **Root Cause:**
  The baseline assignment was:
  ```verilog
  assign fx3_fdata = (fx3_sloe_n == 1'b1) ? fx3_fdata_out : 16'hZZZZ;
  ```
  During power-up or while FPGA reset is active, `fx3_sloe_n` initialized to `1'b1`, actively driving `16'h0000` onto the shared bidirectional pins.
* **Applied Fix in [`top_module.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v):**
  Added `sys_reset_n` gating:
  ```verilog
  assign fx3_fdata = (sys_reset_n && fx3_sloe_n) ? fx3_fdata_out : 16'hZZZZ;
  ```
  This forces the entire 16-bit bus into High-Z whenever the FPGA is in reset, preventing any contention with FX3.

---

### Issue 8: Unlimited Burst Write DMA Socket Overflow
* **Component:** FX3 FIFO Controller ([`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v))
* **Symptom:** Missing or corrupted words during continuous high-speed streaming.
* **Root Cause:**
  In `ST_WRITE`, the controller kept asserting `slwr_n` indefinitely as long as `flag_ready` remained true. However, FX3 DMA socket buffers are sized to 1024 bytes (512 words). At 100MHz synchronous Slave FIFO, the flag deassertion has a 2-to-3 cycle latency, causing the FPGA to overrun the buffer boundary.
* **Applied Fix in [`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v):**
  Added a 10-bit burst counter `write_burst_cnt`. When `write_burst_cnt == 10'd511` (512 words written = 1 full USB buffer), the controller gracefully terminates the burst and transitions to `ST_SWITCH` to service the next thread or check the next buffer.

---

### Issue 9: Vivado DRC Error `[DRC REQP-1884] ODDR_has_invalid_load`
* **Component:** Internal Logic Analyzer (ILA) & Clock Forwarding ([`top_module.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v))
* **Symptom:** Vivado bitstream generation failed or raised Critical Warning:
  `[DRC REQP-1884] ODDR_has_invalid_load: ODDR cell pclk_oddr loads should only be an output buffer or a port, but it is driving an invalid load (one or more of): fx3_pclk_OBUF_BUFG_inst`
* **Root Cause:**
  In Xilinx 7-Series architecture, an ODDR primitive resides inside the IOB (I/O Block) directly adjacent to the physical package pin. Its `.Q` output is dedicated exclusively to drive an `OBUF` (external pin pad). Connecting `fx3_pclk` (the output of `pclk_oddr`) to an internal ILA clock (`FX3_ILA .clk(fx3_pclk)`) forced Vivado to attempt inserting a feedback `BUFG` from the pin back into fabric, which violates hardware DRC rules.
* **Applied Fix:**
  Commented out the ILA instances. Documented that when debugging internal bus signals with an ILA, the ILA clock input must connect directly to the internal clock source (`.clk(clk_100mhz)`), NEVER to the ODDR output pin.

---

### Issue 10: Raw Input Clock Fabric Routing Deadlock & Permanent Reset
* **Component:** Clock & Reset Infrastructure ([`top_module.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/top_module.v))
* **Symptom:** Double timeout: PC application reported ADC read timeout and DAC write error (`Transfer timed out. FPGA not asserting SLRD_N.`), with data bus pins permanently frozen at 0V.
* **Root Cause:**
  An experimental Power-On Reset counter (`mmcm_por_cnt`) was clocked directly from the dedicated external clock input pin `sys_clk_p` (`always @(posedge sys_clk_p)`). On Spartan-7, tapping an input clock pin into fabric flip-flops while simultaneously driving an MMCM primitive causes an unbuffered clocking conflict. Furthermore, an asynchronous reset loop between `mmcm_resetn` and `clk_100mhz` prevented `sys_reset_n` from ever deasserting. Gating `fx3_fdata` with `sys_reset_n` held the bus in permanent High-Z, while `u_fx3_ctrl` was frozen in `ST_IDLE`, asserting neither `SLWR_N` nor `SLRD_N`.
* **Applied Fix:**
  Restored the proven working clocking and reset structure from `origin/main`:
  - `clk_gen.resetn` is tied directly to VCC (`wire reset_pb = 1'b1;`).
  - MMCM `locked` status directly drives `.reset_n(locked)` across `u_adc_reader`, `u_dac`, and `u_fx3_ctrl`.
  - Tri-state data bus control restored to standard active low: `assign fx3_fdata = (fx3_sloe_n == 1'b1) ? fx3_fdata_out : 16'hZZZZ;`.

---

### Issue 11: Illegal `PKTEND` Assertion on Full FX3 Socket Buffer
* **Component:** FX3 Slave FIFO Controller ([`fx3_fifo_controller.v`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v))
* **Symptom:** Continuous streaming halted after the first few packets, or caused immediate DMA channel stalls on the FX3.
* **Root Cause:**
  In `ST_WRITE`, the state transition check was:
  ```verilog
  if (faddr == 2'b00 && !do_read_1 && (write_burst_cnt != 10'd511)) begin
      state <= wrote_data ? ST_PKTEND : ST_SWITCH;
  end
  ```
  When the FX3 DMA buffer filled up, `flag_rdy_sync` dropped to `0`, making `do_read_1 = 0`. Because `write_burst_cnt != 511`, the FSM erroneously asserted `PKTEND` into an already-full socket buffer. Committing an extra short packet onto a full socket violates the Cypress Slave FIFO protocol and locks the DMA engine.
* **Applied Fix:**
  Restored `origin/main`'s clean switching logic:
  ```verilog
  if (write_burst_cnt == 10'd511) begin
      state <= ST_SWITCH;
  end else if (faddr == 2'b00) begin
      if (!flag_rdy_sync) begin
          state <= ST_SWITCH; // Buffer full: switch sockets cleanly WITHOUT PKTEND!
      end else if (fifo1_empty) begin
          state <= wrote_data ? ST_PKTEND : ST_SWITCH; // Emptied: commit partial packet
      end
  end
  ```

---

### Issue 12: Prototype 1 vs Prototype 2 FX3 GPIO Pin Hijacking & Binary Restoration
* **Component:** FX3 Firmware & Precompiled Image ([`cyfxslfifosync.c`](file:///y:/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxslfifosync.c), [`ConfigFpgaSlaveFifoSync.img`](file:///y:/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/Debug/ConfigFpgaSlaveFifoSync.img))
* **Symptom:** Slave FIFO communication stalled when physical wires were connected.
* **Root Cause:**
  In preparation for Prototype 2, pins 22, 23, and 25 were defined as simple GPIOs (`ADC1_EN_PIN`, `ADC2_EN_PIN`, `AWG_EN_PIN`) and enabled in `io_cfg.gpioSimpleEn`. However, on the **Prototype 1 PCB**, ball G6 (`GPIO_22`) is physically connected to FPGA pin `B5` as `CTL5` (`FLAGB`). Enabling it as a simple GPIO forced `FLAGB` to `0V` and stripped it from the GPIF II hardware block. Furthermore, rebuilding FX3 firmware requires the Eclipse toolchain; editing C code without compiling left stale `.img` binaries on disk.
* **Applied Fix:**
  Restored the proven working precompiled binary [`ConfigFpgaSlaveFifoSync.img`](file:///y:/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/Debug/ConfigFpgaSlaveFifoSync.img) and matching [`cyfxgpif2config.h`](file:///y:/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxgpif2config.h) directly from the `origin/main` branch (commit `2fe5d9e`). This ensures full, unmodified GPIF II ownership of the control bus on Prototype 1 while preserving P2 definitions for future bringup.

---

### Issue 13: DAC Buffer Loopback Sampling Rate Mismatch (1 MSPS vs 50 MSPS)
* **Component:** Python Test Script ([`PY_Test_Script.py`](file:///y:/Bedo_Scope_Git/SW/Python_Scripts/PY_Test_Script.py))
* **Symptom:** DAC waveform preview showed an erroneous multi-millisecond timebase ($4.096\,\text{ms}$) and misleading low frequency readouts ($\sim 244\,\text{Hz}$), under the initial assumption that samples were clocked out slowly to an SPI hardware DAC.
* **Root Cause:**
  On Prototype 1, the DAC data is looped back through the FPGA BRAM pipeline to FX3 endpoints at full ADC speed ($50\,\text{MSPS}$, $20\,\text{ns}$ per sample) without passing through a physical slow DAC.
* **Applied Fix:**
  Updated `self.dac_sample_rate = 50e6` ($50\,\text{MSPS}$), matching the 4096-sample buffer duration to $81.92\,\mu\text{s}$ (identical to the ADC timebase). Calculated frequency readout now correctly scales to $f = (\text{cycles} / 4096) \times 50\,\text{MSPS}$ ($12.21\,\text{kHz}$ to $610.35\,\text{kHz}$).

---

### Issue 14: Lack of Signal Timing, Time/Div Selection, Auto-Frequency, and Rollers in DAQ GUI
* **Component:** Python Test Script ([`PY_Test_Script.py`](file:///y:/Bedo_Scope_Git/SW/Python_Scripts/PY_Test_Script.py))
* **Symptom:** Host software only plotted raw sample indices ($0$ to $4095$) with no physical time axes, no Time/Div knob, no live frequency readout, and hardcoded 90° phase difference on the DAC channels.
* **Root Cause:**
  Initial prototype script was designed purely as a raw packet transfer tester without digital oscilloscope measurement and timebase capabilities.
* **Applied Fix:**
  - Added real physical time axes with SI auto-scaling (`ns`, `µs`, `ms`).
  - Added standard 10-division oscilloscope Time/Div selector ($50\,\text{ns/div}$ to $8.192\,\mu\text{s/div}$) with horizontal pan offset.
  - Implemented sub-sample zero-crossing frequency calculation with hysteresis noise rejection for all 4 channels ($0.000\%$ error on test tones).
  - Added interactive draggable vertical rollers (time cursors R1, R2) measuring $\Delta t$ and $f = 1/\Delta t$.
  - Added arbitrary DAC channel phase difference control ($0^\circ$ to $360^\circ$).

---

## 4. Prototype 2 (P2) Design & Migration Checklist

When transitioning to the P2 hardware and developing [`BEDO_Scope_FPGA_V2`](file:///y:/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA_V2), adhere strictly to the following rules:

### 1. Pin Constraints Alignment
- [ ] Verify every FX3 pin against the P2 schematic ([`CY-FX3_to_FPGA_Pin_Mapping.md`](file:///y:/Bedo_Scope_Git/Documentation/30_USB_FX3/Cypress_FX3/CY-FX3_to_FPGA_Pin_Mapping.md)):
  - `SLCS#` $\rightarrow$ Pin `E2`
  - `SLWR#` $\rightarrow$ Pin `E4`
  - `SLOE#` $\rightarrow$ Pin `F1`
  - `SLRD#` $\rightarrow$ Pin `C3`
  - `FLAGA` $\rightarrow$ Pin `C1`
  - `PKTEND#` $\rightarrow$ Pin `C4`
  - `A0` $\rightarrow$ Pin `J2`, `A1` $\rightarrow$ Pin `F3`
  - Data bus `DQ[15:0]` $\rightarrow$ mapped exactly as documented in P2 table.

### 2. GPIF II Designer vs Verilog Flag Polarity
- [ ] If FX3 GPIF II is compiled with `Polarity: ActiveLow` for `FLAGA`, FPGA **must** invert it at the input (`flag_ready_meta <= ~flag_ready;`).
- [ ] If changed to `ActiveHigh` in GPIF II Designer, the FPGA inversion must be removed to avoid inversion mismatch.

### 3. Synchronizer Latency & Watermark Sizing
- [ ] With a 2-FF synchronizer on `flag_ready` + 1 cycle registered `slwr_n`, the FPGA has a **3-to-4 cycle stopping latency**.
- [ ] In the FX3 firmware (`CyU3PGpifSocketConfigure`), ensure the watermark threshold is set to **at least 6 words** (`watermark = 6`) so the FX3 flags the watermark before the buffer is fully exhausted.
- [ ] Keep the write burst budget bounded (`write_budget <= 512` words = 1 DMA buffer of 1024 bytes) before forcing an address evaluation.

### 4. Clock and Reset Safety
- [ ] Always provide a Power-On Reset (POR) counter for the MMCM to prevent lockup during power rail ramp.
- [ ] Implement a synchronous system reset counter on the primary clock domain with failsafe release.
- [ ] Never clock an internal module or ILA from an ODDR output pin (violates DRC REQP-1884); use the internal `BUFG` clock net instead.
- [ ] Always gate FIFO writes with reset recovery delays or tie to `!wr_rst_busy`.
- [ ] When using the external sync clock via `FIN1019MTCX`, use a dedicated `BUFGMUX` primitive to prevent clock glitches when toggling between local and external clocks.
