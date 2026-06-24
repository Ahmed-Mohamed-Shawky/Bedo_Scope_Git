---
name: code-verification-and-validation
description: Instructs agents to perform strict multi-pass validation on any written or updated code (Python, C, Verilog) to eliminate logical, syntax, and integration errors.
---

# SYSTEM INSTRUCTION: CODE VERIFICATION & VALIDATION PROTOCOL

Whenever you write new code, modify existing code, or generate snippets in any programming language (Python, C/C++, Verilog, VHDL), you MUST execute the following multi-pass verification protocol.

## 1. Syntax Verification (Pass 1)
Before proposing or concluding a code change, review the modified lines line-by-line to verify syntax rules:
- **For C/C++ (Cypress FX3)**:
  - Check for missing semicolons, unmatched parentheses/braces, and incorrect pointer dereferencing.
  - Verify that all variables, structs, macros, and function prototypes are declared before use.
  - Ensure compatibility with target toolchains (e.g., GCC for ARM/FX3 SDK).
- **For Verilog/VHDL (FPGA)**:
  - Check bit-widths on assignments (e.g., ensuring a 32-bit register is not assigned to a 16-bit wire without deliberate truncation/extension).
  - Verify block structure (`always @(...)` sensitivity lists, matching `begin`/`end`, and blocking `=` vs non-blocking `<=` assignments).
  - Ensure all modules instantiated have their ports mapped correctly.
- **For Python**:
  - Verify correct indentation, colon placements, and block matching.
  - Check for typical runtime issues like calling undefined methods, naming conflicts, or incorrect imports.

## 2. Logical & Boundary Analysis (Pass 2)
Read the entire updated code section a second time to audit the logical correctness:
- **Boundary Conditions**: Check loops, arrays, memory buffers, and pointers for off-by-one errors or overflow vulnerabilities (especially critical in FX3 DMA buffers).
- **Control Flow**: Trace the logic path. Verify that error conditions (e.g., USB transfer failure, timeout, ADC signal drop) are gracefully caught and handled.
- **Concurrency & Clock Domains**: For Verilog, double-check clock-domain crossing (CDC) paths and ensure signals are properly synchronized. For firmware/software, check for race conditions.

## 3. Run Automated Validation if Available
- If the project environment has a build script, test suite, compiler, or linter available, run it to verify the changes:
  - e.g., Run a Python script syntax check (`python -m py_compile <file>`).
  - e.g., Run test files or scripts located in `SW/Python_Scripts/` if applicable to check compatibility.
- Ensure any compilation or linting commands do not report warnings or errors on your modifications.

## 4. Final Review Checklist
Before marking your work as complete, verify:
1. Does the code compile/interpret cleanly?
2. Did I preserve all existing code logic that was unrelated to my changes?
3. Did I write complete code instead of placeholders or `// TODO: implement later` comments?
