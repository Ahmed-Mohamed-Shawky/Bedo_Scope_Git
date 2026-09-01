# Agent Workspace Rules

These rules apply universally to ALL agents operating within the BEDO Scope project workspace. They override default behaviors and must be strictly adhered to at all times.

## 1. Zero-Assumption Protocol
- **NEVER** guess or invent hardware pin mappings, register addresses, interface specifications, or buffer sizes.
- **NEVER** generate placeholder code for unknown hardware or software interfaces under the assumption that it can be fixed later.
- **NEVER** assume the state or configuration of external systems, dependencies, or undocumented files.
- If data is not explicitly provided in the context, codebase, or documentation, consider it missing.

## 2. Strict Verification Protocol
- Before implementing any hardware-to-software integration code (e.g., FX3 to FPGA interfaces), you MUST verify the logic against the official documentation (datasheets, `.xdc` constraint files, etc.).
- If modifying critical files (like state machines or USB bulk transfer configurations), ensure the data is complete and accurate.

## 3. The "Pause and Ask" Protocol
- If you encounter missing data, ambiguous instructions, or conflicting information (e.g., the FPGA pin mapping Excel file contradicts the KiCad schematic, or the documentation contradicts the source code), **you are strictly forbidden from proceeding.**
- You **MUST** immediately pause execution.
- Respond to the user with a clear, concise message specifying:
  1. The exact missing or conflicting information.
  2. The specific files where the conflict occurs (if applicable).
  3. Why this information is critical to proceed.
- Do NOT take further action until the user provides explicit clarification or missing data.
