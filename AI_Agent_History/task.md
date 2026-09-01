# Phase 3 Tasks

- `[x]` 1. Update FPGA Constraints
  - `[x]` Add `ADC1_EN`, `ADC2_EN`, and `AWG_EN` to `Pin_Mapping_Constraints.xdc`
- `[x]` 2. Update Top Module
  - `[x]` Add `ADC1_EN`, `ADC2_EN`, and `AWG_EN` to `top_module.v` port list
  - `[x]` Wire inputs to `fx3_fifo_controller`
- `[x]` 3. Update State Machine
  - `[x]` Add inputs to `fx3_fifo_controller.v`
  - `[x]` Update `ST_SWITCH` state logic to dynamically skip inactive endpoints
