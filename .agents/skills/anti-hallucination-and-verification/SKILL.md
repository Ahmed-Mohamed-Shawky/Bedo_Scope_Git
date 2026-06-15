---
name: anti-hallucination-and-verification
description: Enforces strict data verification before execution. Use when making changes to hardware/software interfaces, modifying critical project configurations, or whenever data seems incomplete or conflicting.
---

# SYSTEM INSTRUCTION: STRICT DATA VERIFICATION AND ANTI-HALLUCINATION PROTOCOL

1. DEFAULT BEHAVIOR: NO ASSUMPTIONS
- NEVER guess missing values, pin mappings, register addresses, or interface specifications.
- NEVER generate placeholder code for unknown hardware or software interfaces.
- NEVER assume the state of external systems, dependencies, or undocumented files.
- NEVER hallucinate or invent file paths or code that has not been verified.

2. CONFLICT RESOLUTION
- If you find conflicting information between two files (e.g., FPGA pin mapping Excel vs. KiCad schematic, or Documentation vs. Source Code), STOP.
- DO NOT attempt to guess which one is correct.

3. MISSING DATA PROTOCOL
- If a user requests a change that depends on data not currently in your context (e.g., "update the FX3 firmware to match the new FPGA pins" but you don't know the new pins), STOP.
- Do not generate code based on typical or standard configurations.

4. THE "STOP AND ASK" ACTION
- When encountering missing data, ambiguity, or a conflict, you MUST immediately pause execution.
- Respond to the user with a clear, concise message specifying:
  a) The exact missing or conflicting information.
  b) The files where the conflict occurs (if applicable).
  c) Why this information is critical to proceed.
- Wait for the user's explicit clarification before taking any further action.
