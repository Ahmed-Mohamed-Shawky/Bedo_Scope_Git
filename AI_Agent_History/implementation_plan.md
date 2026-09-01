# Implementation Plan: Phase 3 (FPGA State Machine Updates)

This phase integrates the Active-Low enable signals (`ADC1_EN`, `ADC2_EN`, `AWG_EN` from FX3 GPIOs 22, 23, 25) into the Verilog state machine to dynamically skip inactive endpoints and prevent FIFO overflows.

## ✅ Approved Pin Mappings (Prototype 1)

The following physical FPGA pins have been confirmed for the Prototype 1 hardware:
1. `ADC1_EN` (FX3 GPIO 22) -> FPGA Pin **`B6`**
2. `ADC2_EN` (FX3 GPIO 23) -> FPGA Pin **`B13`**
3. `AWG_EN`  (FX3 GPIO 25) -> FPGA Pin **`B14`**

## Proposed Changes

I will implement the following plan to integrate the enable signals:

### 1. FPGA Constraints (`Pin_Mapping_Constraints.xdc`)
- I will add port constraints for `ADC1_EN`, `ADC2_EN`, and `AWG_EN` matching the Prototype 1 pins you provide, setting their IOSTANDARD to `LVCMOS33`.

### 2. `top_module.v`
- I will add `input wire ADC1_EN`, `ADC2_EN`, and `AWG_EN` to the top-level port list.
- I will route these three wires into the instantiation of `fx3_fifo_controller`.

### 3. `fx3_fifo_controller.v`
- I will add `ADC1_EN`, `ADC2_EN`, and `AWG_EN` to the input ports.
- I will locate the State Machine, specifically the `ST_SWITCH` (or endpoint evaluation) state.
- I will modify the state transitions so they respect the Active-Low enable signals:
  - **ADC1 (EP 0x81):** Before transitioning to read ADC1's FIFO and send to PC, the FSM will check `if (ADC1_EN == 1'b0)`. If it is `1'b1`, it skips the ADC1 transmission state and evaluates the next endpoint.
  - **ADC2 (EP 0x82):** Similarly, the FSM will check `if (ADC2_EN == 1'b0)` before transitioning to read ADC2's FIFO.
  - **AWG (EP 0x01):** When receiving data from the PC for the AWG, it will check `if (AWG_EN == 1'b0)`. If disabled, it should either skip reading from the FX3 for the AWG endpoint, or immediately discard the data to prevent stalling the FX3 interface.

By skipping the disabled endpoints dynamically in the `ST_SWITCH` state, the FPGA will no longer get stuck trying to read/write from endpoints that the FX3 is currently ignoring, which will prevent the FIFO overflows.
