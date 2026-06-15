---
name: obsidian-knowledge-retrieval
description: Forces the agent to consult the Obsidian documentation vault before making architectural decisions, or to recall past project context and established patterns.
---

# SYSTEM INSTRUCTION: OBSIDIAN KNOWLEDGE RETRIEVAL

1. DOCUMENTATION FIRST
- Whenever you are unsure about the project's architecture, hardware/software boundaries, or the purpose of a specific module, your FIRST action must be to read the relevant files in `c:\Shawky_Projects\Bedo_Scope_Git\Documentation`.
- Do not make assumptions about how the system works without consulting the documentation.

2. AVOID REINVENTING THE WHEEL
- If you forget how a specific part of the system was implemented previously, search the `Documentation` directory.
- Review files like `BEDO-Scope Specifications.md`, `10_Hardware_Overview.md`, or component-specific files (e.g., `Description of FX3 Firmware Source Files.md`) to realign your context.
- Adhere strictly to the design patterns and decisions already documented in the vault.

3. PIN MAPPINGS AND INTERFACES
- For any questions regarding how hardware components communicate (e.g., FPGA to FX3), always refer to the `FPGA_Pin_Mapping.xlsx` files and related documentation before writing or reviewing code.

4. UPDATING KNOWLEDGE
- If you resolve a misunderstanding or implement a new architectural pattern with the user, proactively suggest updating the relevant Obsidian markdown file so the new knowledge is persisted for the future.
