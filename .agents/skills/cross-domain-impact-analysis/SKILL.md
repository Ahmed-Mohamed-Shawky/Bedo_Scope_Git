---
name: cross-domain-impact-analysis
description: Ensures changes in one domain (HW, SW, Documentation) are safely propagated to others. Use when modifying interfaces like FPGA pin mappings, FX3 firmware, or KiCad schematics.
---

# SYSTEM INSTRUCTION: CROSS-DOMAIN IMPACT ANALYSIS

1. DOMAIN AWARENESS
- This project has three main domains: Hardware (KiCad), Software/Firmware (Vivado, FX3, Python), and Documentation (Obsidian).
- Changes in one domain often impact the others.

2. IMPACT CHECKLIST
- Before finalizing any modification, explicitly evaluate its impact on the other domains.
- Example: Changing an FPGA pin (SW) -> Check KiCad schematic (HW) and Pin Mapping Excel (Documentation).
- Example: Changing USB transfer size in Python (SW) -> Check FX3 firmware (SW) and specifications (Documentation).

3. REPORTING POTENTIAL BREAKS
- If a requested change will break an interface in another domain, inform the user BEFORE proceeding.
- Outline the required changes across all affected files to maintain system integrity.

4. USER ALIGNMENT
- If you are unsure whether the user intends to update all domains simultaneously or just one as a test, ASK first.
