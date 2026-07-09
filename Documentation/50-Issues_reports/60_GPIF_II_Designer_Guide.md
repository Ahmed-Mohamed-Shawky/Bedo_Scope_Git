# GPIF II Designer — FLAG_A Verification & GPIO Pin Reconfiguration Guide

## Overview

This guide walks you through reconfiguring the GPIF II state machine in the Cypress GPIF II Designer tool to:
1. **Verify** that FLAG_A (`CTL[4]`) is correctly mapped to "Current Thread DMA Ready"
2. **Remove** the flag assignment from `CTL[5]` (currently DMA Watermark) so it can be reused as GPIO[22]
3. **Ensure** `CTL[6]` and `CTL[8]` are unassigned so they can be used as GPIO[23] and GPIO[25]

## Pin Mapping Reference (FX3 CTL ↔ GPIO)

| CTL Pin | GPIO # | Current Function | New Function (Prototype 2) |
|---------|--------|-----------------|---------------------------|
| CTL[4] | GPIO[21] | `0x18` = FLAG_A (DMA Ready) | **Keep** — FLAG_A (Current Thread DMA Ready) |
| CTL[5] | GPIO[22] | `0x19` = FLAG_B (DMA Watermark) | **Remove** → Reuse as `ACQ_EN` (ADC1 Buffer Enable) |
| CTL[6] | GPIO[23] | Unassigned | **Keep free** → Reuse as `ADC2_EN` (ADC2 Buffer Enable) |
| CTL[8] | GPIO[25] | Unassigned | **Keep free** → Reuse as `AWG_EN` (AWG Output Enable) |

---

## Step-by-Step Instructions

### Step 1: Open the Project

1. Launch **GPIF II Designer** (from the Cypress FX3 SDK)
2. Open your project file: `GPIFII_Designer_sync_SlaveFIFO_v2.cyfx`
   - This is the project that generated [cyfxgpif2config.h](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxgpif2config.h)

### Step 2: Verify the Interface Settings

1. Go to the **Interface Definition** tab
2. Confirm these settings:
   - **Data Bus Width**: 16-bit
   - **Address Bus**: 2-bit (A[1:0]) — this selects the active thread
   - **Number of Threads**: 4 (Thread 0–3)

### Step 3: Verify FLAG_A (CTL[4]) — Critical!

1. Go to the **Control Outputs / Flags** section (or **CTL Bus Configuration**)
2. Find **CTL[4]** (this is your FLAG_A pin connected to the FPGA)
3. Verify its assigned function is one of these (name varies by designer version):
   - ✅ `PARTIAL_FLAG` (Current Thread)
   - ✅ `DMA_READY` (Current Thread)  
   - ✅ `DMA_RDY_CURR_THREAD`
   
4. **If it says any of these, it's WRONG — fix it:**
   - ❌ `DMA_RDY_TH0` — This is Thread 0 ONLY, not current thread!
   - ❌ `DMA_WATERMARK_TH0` — Wrong signal type
   - ❌ `FULL_FLAG` — Wrong polarity (you want "ready", not "full")

> [!IMPORTANT]
> The function code should be **0x18 (decimal 24)** in the exported header. This corresponds to the current-thread partial flag. If you see 0x10 (decimal 16), that's Thread-0-only and needs to be changed.

### Step 4: Remove FLAG_B (CTL[5]) Assignment

1. Find **CTL[5]** in the control outputs configuration
2. Its current assignment should be `DMA_WATERMARK` or `FULL_FLAG` (function `0x19`)
3. **Remove this assignment entirely** — set it to `None` / `Unused` / `Not Connected`
4. This frees GPIO[22] for use as a regular GPIO output in the FX3 firmware

### Step 5: Verify CTL[6] and CTL[8] Are Free

1. Check **CTL[6]** — should already be `None` / unassigned
2. Check **CTL[8]** — should already be `None` / unassigned
3. If either has a flag function assigned, remove it

> [!NOTE]
> The backup config (`cyfxgpif2config_backup.h`) had CTL[6]=`0x13` (DMA_RDY_TH3) and CTL[8]=`0x17` (DMA_WM_TH3). Make sure these were removed in the v2 config. They appear to already be gone, but verify in the designer.

### Step 6: Verify Active-Low Polarity

1. Check the **polarity** setting for CTL[4] (FLAG_A)
2. The current CTRL_BUS_POLARITY register is `0x000000BF` — bit 4 is SET, meaning CTL[4] is **active-low**
3. In the FPGA, your `flag_ready` input treats HIGH=ready, LOW=not-ready
4. **Confirm**: Does your physical PCB trace invert the signal? If CTL[4] is active-low and your FPGA expects active-high, you need either:
   - A hardware inverter on the PCB (already present?), OR
   - Invert `flag_ready` in the Verilog: `wire flag_ready_raw = ~fx3_flagA;`

> [!WARNING]
> If the polarity is wrong, FLAG_A will appear inverted: "ready" when actually full, "not ready" when actually has space. This would cause immediate and consistent failure, so if your system works *sometimes*, the polarity is likely correct. But please double-check your schematic.

### Step 7: Export the Configuration

1. Click **Build** / **Generate** in the GPIF II Designer
2. The tool will regenerate the `cyfxgpif2config.h` file
3. Copy the new file to: `c:\Shawky_Projects\Bedo_Scope_Git\SW\CY_WS\ConfigFpgaSlaveFifoSync\cyfxgpif2config.h`

### Step 8: Update FX3 Firmware for GPIO Enables

After re-exporting, you need to update the FX3 firmware to:
1. Add the new GPIO pin definitions in [cyfxslfifosync.h](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxslfifosync.h)
2. Configure them as GPIO outputs in `CyFxSlFifoApplnInit()` 
3. Add vendor commands to control them
4. Add them to the IO Matrix in `CyFxSwitchtoslFifo()`

**We can implement these FX3 changes together once you've verified the GPIF II Designer settings.**

---

## Quick Validation Checklist

After exporting, open the new `cyfxgpif2config.h` and verify:

```
CTRL_BUS_SELECT registers (indices 13-28 in the array):

Index 17 (CTL[4]): Should be 0x00000018  ← Current-thread DMA Ready
Index 18 (CTL[5]): Should be 0x00000000  ← FREED for GPIO[22]
Index 19 (CTL[6]): Should be 0x00000000  ← Already free for GPIO[23]
Index 21 (CTL[8]): Should be 0x00000000  ← Already free for GPIO[25]
```

If CTL[5] still shows `0x00000019` after export, the removal didn't take effect — go back to the designer and try again.
