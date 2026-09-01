# BEDO Scope Project Plan

## Overview
This document outlines the short-term and long-term tasks for the BEDO Scope project. Now that we have completely reverted the codebase to the stable `main` branch (which includes the new Watermark Flag continuous streaming architecture), we have a clean slate. 

The goal is to implement our requested features carefully, validating each domain (Python, FX3, FPGA) individually before moving to the next.

## Phase 1: Python Script Updates
**Goal:** Enhance the Python UI without touching the hardware.
- [ ] Add `0x81`, `0x82`, and `0x03` active endpoint checkboxes.
- [ ] Dynamically show/hide the DAC plot and controls based on the `0x03` checkbox.
- [ ] Implement the `0xA6` USB Control Transfer logic to send enable/disable signals.
- [ ] **AWG Updates:** Update AWG Signal Generation to scale the output signal values to a range of 0 to 255.
- [ ] **Data Handling:** Update data handling for endpoint `0x82` so that it separates the data into two distinct channels (mirroring the `0x81` implementation).

## Phase 2: FX3 Firmware Updates
**Goal:** Enable the FX3 to translate Python vendor commands into physical GPIO signals.
- [ ] Register a vendor command intercept in `CyFxSlFifoApplnUSBSetupCB` for `0xA6`.
- [ ] Override and configure GPIO pins 22, 23, and 25 as simple outputs.
- [ ] Map the bits from the `0xA6` payload to drive the GPIO pins high or low.
- [ ] Verify that the FX3 compiles cleanly and responds to the Python GUI toggles without freezing the USB bus.

## Phase 3: FPGA Logic & Constraints
**Goal:** Make the FPGA State Machine dynamic, skipping disabled endpoints to boost bandwidth.
- [ ] Add `ADC1_EN`, `ADC2_EN`, and `AWG_EN` input ports to the `top_module` and `fx3_fifo_controller`.
- [ ] Map these new input ports to the physical pins (B6, B13, B14) in `Pin_Mapping_Constraints.xdc`.
- [ ] Redesign the `ST_SWITCH` logic in the state machine to bypass disabled endpoints rather than hardcoding the cycle, while keeping the watermark logic intact.
- [ ] Verify that disabling an endpoint dynamically boosts the throughput of the remaining active endpoints.

## Phase 4: AI Agent Protocols (Ongoing)
**Goal:** Enhance AI reliability for future edits.
- [ ] Create specialized skills to enforce strict constraint-based behaviors.
- [ ] Implement protocols forcing agents to pause and request clarification when encountering missing data or uncertainty, minimizing hallucinations.
