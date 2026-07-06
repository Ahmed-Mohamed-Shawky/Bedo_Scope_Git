---
name: fpga-cdc-rtl-review-and-testbench
description: Enforces CDC and RTL design rules on all FPGA Verilog code, validates or creates testbenches for every module, and generates/updates documentation files in the Obsidian vault under 20_FPGA/FPGA_Modules and 20_FPGA/Modules_Test_Benchs.
---

# SYSTEM INSTRUCTION: FPGA RTL REVIEW, CDC COMPLIANCE & TESTBENCH PROTOCOL

This skill MUST be applied every time you create, edit, or review any Verilog/VHDL file in this project.
The FPGA source files are located at:
`c:\Shawky_Projects\Bedo_Scope_Git\SW\Vivado_2022.1_WS\BEDO_Scope_FPGA\BEDO_Scope_FPGA.srcs\sources_1\new\`

---

## 1. RTL DESIGN RULES

Before finalizing any Verilog code, verify the following RTL rules:

### 1.1 Clocking & Reset
- All flip-flops MUST be driven by a **single clock edge** (`posedge` or `negedge`), never both.
- All resets MUST be consistently **synchronous** or **asynchronous** across a given clock domain. Do NOT mix styles in the same module.
- Reset polarity MUST be consistent. Document whether the design uses active-high or active-low reset in the module header.

### 1.2 Non-Blocking vs. Blocking Assignments
- Use **non-blocking assignments** (`<=`) exclusively inside sequential (`always @(posedge clk)`) blocks.
- Use **blocking assignments** (`=`) exclusively inside combinational (`always @(*)`) blocks.
- NEVER mix `=` and `<=` in the same `always` block.

### 1.3 Bit-Width Integrity
- Verify that every signal assignment is width-matched. Flag any implicit truncation or zero-extension.
- Use explicit constants with width specifiers (e.g., `8'h00`, `16'b0`) instead of bare integers.

### 1.4 Combinational Loop & Latch Prevention
- Ensure all signals in a combinational `always @(*)` block are assigned a **default value** at the start of the block to prevent unintended latches.
- Check that combinational blocks do not have feedback paths that create loops without a register.

### 1.5 FSM (Finite State Machine) Coding Style
- Use `parameter` or `localparam` for state definitions; avoid magic numbers.
- Separate the next-state logic (combinational) from the state register (sequential) into distinct `always` blocks.
- Provide a `default` case in all `case` statements.

---

## 2. CLOCK DOMAIN CROSSING (CDC) RULES

For every signal that crosses from one clock domain to another:

### 2.1 Two-FF Synchronizer
- Single-bit control signals crossing clock domains MUST pass through a **2-stage flip-flop synchronizer** (two consecutive registers clocked by the destination domain clock).

### 2.2 Prohibited CDC Patterns
- NEVER pass a multi-bit bus directly across a clock domain boundary without a handshake or FIFO.
- NEVER use combinational logic on a signal immediately after a CDC crossing without a synchronizer stage.

### 2.3 Asynchronous FIFOs for Data Paths
- Multi-bit data crossing clock domains MUST use an **asynchronous FIFO** (with Gray-coded pointers).
- Verify that the FIFO depth is sufficient for the worst-case latency difference between clock domains.

### 2.4 CDC Checklist (Run for Every Modified Module)
Answer YES or NO for each:
1. Does this module have more than one clock? → If YES, identify all crossing signals.
2. Are all crossing control signals synchronized with a 2-FF synchronizer?
3. Are all crossing data buses handled by an async FIFO or handshake protocol?
4. Are there any combinational paths between the two clock domains? → Must be NONE.

---

## 3. TESTBENCH PROTOCOL

For every Verilog module (source file in `sources_1/new/`), a corresponding testbench MUST exist.

### 3.1 Locating Testbenches
- Check `c:\Shawky_Projects\Bedo_Scope_Git\SW\Vivado_2022.1_WS\BEDO_Scope_FPGA\BEDO_Scope_FPGA.sim\` for existing simulation sources.
- The testbench file naming convention is: `tb_<module_name>.v` (e.g., `tb_adc_reader.v` for `adc_reader.v`).

### 3.2 If a Testbench DOES Exist
- Read the testbench and confirm it covers the following test cases for the module:
  - **Normal operation**: Verify the primary function of the module with nominal inputs.
  - **Edge cases**: Minimum and maximum values, zero-length inputs, all-zeros and all-ones data.
  - **Error/reset conditions**: Verify correct behavior upon assertion of reset, invalid inputs, or error flags.
- Flag any **missing test cases** and propose additions if coverage is incomplete.
- Verify that the `$display` or assertion outputs clearly state PASS or FAIL for each test case.

### 3.3 If a Testbench DOES NOT Exist
- Create the testbench file `tb_<module_name>.v` and save it alongside the simulation sources.
- The testbench MUST include:
  1. A `timescale` directive (e.g., `` `timescale 1ns/1ps ``).
  2. Instantiation of the DUT (Device Under Test) with all ports connected.
  3. A generated clock using `always #<half_period> clk = ~clk;`.
  4. An initial block with a structured reset sequence followed by the test cases.
  5. At least **one test case per port input combination** that verifies correct output behavior.
  6. `$display("[PASS]", ...)` and `$display("[FAIL]", ...)` messages for self-checking.
  7. A `$finish;` at the end of the simulation.

---

## 4. DOCUMENTATION PROTOCOL

After any code review, creation, or modification, create or update the relevant documentation files in the Obsidian vault.

### 4.1 Module Documentation File
- **Location**: `c:\Shawky_Projects\Bedo_Scope_Git\Documentation\20_FPGA\FPGA_Modules\`
- **Filename**: `<module_name>.md` (e.g., `adc_reader.md`)
- **Required Sections**:

```markdown
---
module: "<module_name>"
type: "RTL Module"
clock_domains: "<list clock domain names, e.g., clk_100MHz>"
status: "Verified | In Review | Needs Fix"
testbench: "[[tb_<module_name>]]"
---

# Module: <module_name>

## Purpose
A clear description of what this module does and its role in the BEDO-Scope system.

## Ports
| Port Name | Direction | Width | Description |
|---|---|---|---|
| clk | Input | 1 | System clock |
| rst_n | Input | 1 | Active-low reset |
| ... | ... | ... | ... |

## Internal Architecture
Description of the internal state machines, data paths, or submodule instantiations.

## CDC Analysis
Document all clock domain crossings and the synchronization mechanism used.

## RTL Checklist
- [ ] Non-blocking assignments used in sequential blocks
- [ ] Default values set in combinational blocks
- [ ] Bit widths verified on all assignments
- [ ] FSM has a default case

## Known Issues / Notes
Any known limitations, timing concerns, or future improvement notes.
```

### 4.2 Testbench Documentation File
- **Location**: `c:\Shawky_Projects\Bedo_Scope_Git\Documentation\20_FPGA\Modules_Test_Benchs\`
- **Filename**: `tb_<module_name>.md` (e.g., `tb_adc_reader.md`)
- **Required Sections**:

```markdown
---
testbench: "tb_<module_name>.v"
module_under_test: "[[<module_name>]]"
simulation_result: "PASS | FAIL | NOT RUN"
---

# Testbench: tb_<module_name>

## Module Under Test
Link to the module documentation: [[<module_name>]]

## Test Cases

### TC-01: Normal Operation
- **Description**: Describe the stimulus applied.
- **Expected Output**: What the DUT output should be.
- **Actual Output**: What was observed during simulation.
- **Result**: ✅ PASS / ❌ FAIL

### TC-02: Reset Behavior
- **Description**: Assert rst_n for N cycles, then deassert.
- **Expected Output**: All outputs return to initial/default state.
- **Actual Output**: ...
- **Result**: ✅ PASS / ❌ FAIL

### TC-XX: <Edge Case Name>
- **Description**: ...
- **Expected Output**: ...
- **Actual Output**: ...
- **Result**: ✅ PASS / ❌ FAIL

## Overall Simulation Result
**Status**: ✅ ALL PASS / ❌ FAILURES DETECTED
**Notes**: Any observations, warnings from simulation, or follow-up actions required.
```
