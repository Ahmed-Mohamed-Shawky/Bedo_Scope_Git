# Phase 3: Prototype 2 Hardware Migration Plan

## 1. Objective
Migrate the existing FPGA and firmware logic to be fully compatible with the new **Prototype 2 Hardware** and implement architectural optimizations in the FPGA state machine for efficient DMA streaming.

## 2. Planned Changes

### 2.1 Hardware Pin Mapping Updates (.xdc)
The `Pin_Mapping_Constraints.xdc` file needs to be updated to match the Prototype 2 PCB layout. This includes:
*   Updating the I/O standards and package pins for the ADC and DAC interfaces.
*   Mapping the new Cypress FX3 Enable GPIOs (`ADC1_EN`, `ADC2_EN`, `AWG_EN`) to their correct FPGA pins.

### 2.2 FPGA Top Module Updates (top_module.v)
*   Declare the new active-low enable pins (`ADC1_EN`, `ADC2_EN`, `AWG_EN`) as inputs in the top module's port list.
*   Route these enable signals from the top module directly into the `fx3_fifo_controller` module.

### 2.3 Bridge State Machine Enhancements (fx3_fifo_controller.v)
*   **Active-Low Enable Integration:** Update the FSM logic to respect the new enable signals. The FSM must skip endpoints that are disabled (pin is `3.3V` / `1'b1`).
*   **ST_SWITCH Optimization:** Update the `ST_SWITCH` state to look ahead and jump directly to the *next enabled endpoint*, bypassing any disabled endpoints to save clock cycles.
*   **DMA Burst Size Alignment:** Update the `write_budget` and `read_budget` limits to exactly `512` words (1024 bytes). This perfectly aligns the FPGA bursts with the FX3 DMA buffer size, preventing DMA channel hanging and `FLAG_A` deadlocks.

## 3. Verification
After the changes are implemented:
1. Synthesize and generate the bitstream for Prototype 2.
2. Verify that the PC App can dynamically enable/disable endpoints and the FPGA instantly routes data without crashing the USB bus.
3. Verify that DAC data (AWG) streaming works concurrently with ADC reading.
