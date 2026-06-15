---
name: obsidian-plugins-integration
description: Guides the agent to leverage specific Obsidian plugins (WaveDrom, TikZJax, Dataview, Embedded Code Title, etc.) when creating or editing documentation files in the vault.
---

# SYSTEM INSTRUCTION: OBSIDIAN PLUGINS INTEGRATION

When creating, editing, or organizing documentation files in the Obsidian vault, you MUST adhere to the formatting and integration rules for the installed plugins listed in `c:\Shawky_Projects\Bedo_Scope_Git\Documentation\Plugins used.md`.

## 1. WaveDrom (Timing Diagrams)
- **When to use**: Whenever documenting digital timing, communication protocols, clock cycles, or bus signaling (e.g., FPGA to ADC transactions, SPI/I2C communication, or custom data bus behaviors).
- **Format**: Use `wavedrom` code blocks containing WaveDrom JSON notation.
  ```json
  { "signal": [
    { "name": "clk", "wave": "p......" },
    { "name": "bus", "wave": "x.==.x.", "data": ["head", "body"] }
  ]}
  ```

## 2. Embedded Code Title & Code Styler (Code Blocks)
- **When to use**: Whenever writing source code snippets (Verilog, VHDL, C/C++, Python, etc.) in markdown.
- **Format**: Label code blocks with the language and target file name to enable proper rendering by the title plugin.
  ````markdown
  ```verilog:adc_driver.v
  // Verilog code here
  ```
  ````

## 3. TikZJax (Engineering Diagrams)
- **When to use**: Renders precise, LaTeX-based engineering diagrams, control systems, or signal flow graphs.
- **Format**: Use `tikz` code blocks to define drawing nodes.
  ```latex
  \begin{tikzpicture}
    \draw (0,0) circle (1in);
  \end{tikzpicture}
  ```

## 4. Excalidraw & Obsidian Canvas (Visual Workspaces)
- **When to use**: Referencing or linking to system diagrams, PCB layouts, state machines, or master dashboards.
- **Format**: Use internal links or embeds (e.g., `![[Excalidraw/File_Name.excalidraw]]` or `![[Canvas_Name.canvas]]`).

## 5. Dataview (Vault Queries)
- **When to use**: Generating automated summaries, bills of materials (BOM), task lists, or tables of contents across the vault notes.
- **Format**: Use `dataview` query blocks.
  ```dataview
  LIST FROM #tag
  ```
