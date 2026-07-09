
| Category                   | Plugin Name             | Core Function                                          | BEDO-Scope Use Case                                                      |
| :------------------------- | :---------------------- | :----------------------------------------------------- | :----------------------------------------------------------------------- |
| **Hardware Visualization** | **WaveDrom**            | Generates digital timing diagrams/waveforms from text. | Documenting FPGA to ADC timing, clock cycles, and data bus signaling.    |
| **Hardware Visualization** | **CircuitJS**           | Embeds interactive electronic circuit simulations.     | Testing analog front-end (AFE) filter designs before prototyping.        |
| **Hardware Visualization** | **TikZJax**             | Renders precise, LaTeX-based engineering diagrams.     | Creating academic-level control system or signal flow graphs.            |
| **Architecture**           | **Excalidraw**          | Digital whiteboard for hand-drawn sketches.            | Sketching PCB layouts, state machines, and pinout mappings.              |
| **Architecture**           | **Canvas** *(Native)*   | Built-in infinite visual workspace.                    | Building a master dashboard linking FPGA code with ADC datasheets.       |
| **Datasheets**             | **PDF++ / Annotator**   | Deep linking and extracting blocks from PDFs.          | Linking exact register maps from the ADC datasheet to notes.             |
| **Datasheets**             | **Dataview**            | Live, queryable database for vault notes.              | Creating an auto-updating Bill of Materials (BOM) or hardware inventory. |
| **Firmware / Code**        | **Embedded Code Title** | Adds file names to markdown code blocks.               | Organizing Verilog/VHDL and C/C++ files (e.g., `adc_driver.v`).          |
| **Firmware / Code**        | **Code Styler**         | Enhances code block readability and formatting.        | Documenting complex bit-shifting and register configuration logic.       |

``` markdown:Markdown
![[BEDO-Scope-Schematic.svg]]
``` 

**Directory Junction Command example**
``` DOS
mklink /J "C:\Users\Name\Documents\ObsidianVault\Bedo_Scope" "C:\Shawky_Projects\Bedo_Scope_Git"
```
