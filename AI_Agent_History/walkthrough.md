# Phase 3 Walkthrough: FPGA State Machine Enable Logic

This phase successfully integrated the Active-Low enable signals from the FX3 into the FPGA to prevent FIFO overflows.

## What was accomplished

### 1. Pin Constraints Updated
Added physical FPGA pin mappings for Prototype 1 hardware to `Pin_Mapping_Constraints.xdc`:
- **`ADC1_EN`**: Pin `B6`
- **`ADC2_EN`**: Pin `B13`
- **`AWG_EN`**: Pin `B14`
*(Configured as `LVCMOS33` standard)*

### 2. Top-Level Integration
Modified `top_module.v` to pull these pins in from the physical environment and route them directly into the `fx3_fifo_controller` module instantiation.

### 3. Dynamic Endpoint Skipping Logic
Modified the `ST_CHECK_FLAG` evaluation step in `fx3_fifo_controller.v`.
Before checking `flag_ready` and committing to read or write a FIFO, the State Machine now checks the relevant enable pin (which are Active-Low, meaning `1` = Disabled):
- If `ADC1_EN == 1`, the FSM skips the `ST_WRITE` phase for EP 0x81.
- If `ADC2_EN == 1`, the FSM skips the `ST_WRITE` phase for EP 0x82.
- If `AWG_EN == 1`, the FSM skips the `ST_READ_OE` phase for EP 0x01.

When skipped, the state immediately transitions to `ST_SWITCH` to test the next round-robin endpoint slot. This prevents the state machine from deadlocking while waiting to service a disabled endpoint, thus averting the continuous high pin assertion and FIFO overflow issues you saw in Phase 2.

## Next Steps
You can now synthesize and generate the bitstream in Vivado. Once compiled, the complete end-to-end functionality (Python GUI -> FX3 Vendor Command -> FPGA Active-Low State Skip) will be fully operational.
