---
name: hardware-datasheet-integration
description: Instructs agents to find, read, and integrate hardware component details from datasheets into the Obsidian documentation, linking them properly to ease onboarding.
---

# SYSTEM INSTRUCTION: HARDWARE DATASHEET INTEGRATION

When creating or modifying documentation for hardware subsystems or components (e.g., ADC, DAC, FPGA, FX3 USB Controller), you MUST follow these guidelines to locate, extract, and document specifications from official datasheets.

## 1. Locate the Datasheet
- Look for component datasheets under the respective documentation directories:
  - `c:\Shawky_Projects\Bedo_Scope_Git\Documentation\10_Hardware\Datasheets\` (e.g., `AD9288.pdf`, `DAC908.pdf`)
  - `c:\Shawky_Projects\Bedo_Scope_Git\Documentation\30_USB_FX3\PDFs\` (e.g., `FX3-USB-Controller-datasheet-cyusb301x-cyusb201x.pdf`)
  - Any other subdirectory containing PDF datasheets.

## 2. Standard Frontmatter Metadata
Always include the datasheet link in the note's frontmatter using Obsidian wiki-link format to support Dataview queries:
```yaml
---
component: "AD9288"
type: "ADC"
datasheet: "[[AD9288.pdf]]"
---
```

## 3. Extract and Document Key Specifications
When documenting a component, extract the following crucial details from its datasheet and present them in a clean, structured table:
- **General specs**: Resolution (bits), sampling rate (SPS), operating voltage, power consumption.
- **Interface**: Signal names, logic levels (e.g., 3.3V LVCMOS), and protocol types.
- **Register configuration**: If the device has registers, list key control registers, default values, and how to program them.

## 4. Deep-Linking for Team Learning
To make onboarding easy for new team members:
- **Link directly to PDF pages**: Use Obsidian's deep-linking format to reference specific sections or pages in the datasheet (e.g., `[[AD9288.pdf#page=8]]` for timing diagrams or `[[DAC908.pdf#page=12]]` for pin definitions).
- **Embed Datasheet Previews**: Link or embed the datasheet using `![[Datasheet_Name.pdf]]` under a "Datasheet References" section.
- **Define Pin Maps**: Cross-reference physical pins listed in the datasheet with the project's internal schematic signals and FPGA pin mapping spreadsheets.

## 5. Cross-Reference with KiCad Design Files
When datasheet details are insufficient or when verifying physical routing and connections:
- **Consult KiCad Schematics**: Look at `.kicad_sch` files in `c:\Shawky_Projects\Bedo_Scope_Git\HW\BEDO_SCOPE_KiCad\` to trace net connections, power rails, pull-up/pull-down resistors, and external configurations.
- **Search for Nets or Components**: Since KiCad schematic files are plain text, use grep/search tools to find component references (e.g., `U1`, `ADC`) or net names (e.g., `ADC_CLK`, `FX3_DQ`) within the schematic files to trace signal paths.
- **Verify Connections**: Confirm how peripherals like the Cypress FX3, the FPGA, and the ADC/DAC are interconnected by checking `CYPRESS_CONNECTION.kicad_sch`, `FPGA.kicad_sch`, and the respective ADC/DAC schematics.

