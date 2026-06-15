---
component: DAC (AWG)
part_number: DAC908E/2K5
manufacturer: Texas Instruments
resolution: 8-bit
max_sample_rate: 165 MSPS
interface: Parallel
datasheet: "[[DAC908.pdf]]"
tags: [hardware, dac, awg, frontend]
aliases: [AWG Subsystem, DAC908]
---

# Arbitrary Waveform Generator (AWG) Subsystem

> [!summary] Overview
> The Arbitrary Waveform Generator (AWG) utilizes the **DAC908E/2K5**, a high-speed 8-bit Digital-to-Analog Converter capable of 165 MSPS. It transforms digital waveform data streamed from the PC into analog signals. The DAC's output is further conditioned by an **MCP4725** (I2C DAC) to control the vertical output offset.

## Prototype Revisions

### Prototype 1 (Loopback Testing)
- **Hardware Configuration:** No physical DAC was placed on the board.
- **Data Flow:** The PC transmitted AWG data over USB Endpoint `0x03` (16-bit length). The FPGA captured 12 bits of this payload and internally looped it back to Endpoint `0x82` (Ch3 & Ch4) to validate the data pipeline without hardware.

### Prototype 2 (Target)
- **Hardware Configuration:** The **DAC908E/2K5** is implemented. 
- **Data Bus Allocation:** The system continues using Endpoint `0x03` (16-bit payload), but the data is explicitly split:
  - **Lower 8-bits:** Sent directly to the DAC908 parallel interface.
  - **Upper 8-bits:** Reserved for future expansion (e.g., a secondary AWG channel).
- **Operating Sample Rate:** Target is **100 MSPS** (with a potential future upgrade to 150 MSPS).
- **Offset Control:** The DAC908 analog output is paired with an **MCP4725** (I2C interface) to provide precise analog DC offset control.

---

## Digital Data Interface

The DAC908 uses a simple high-speed **Parallel interface**.
- Total data pins: **8 pins** connected to the FPGA.
- The 8-bit payload is extracted from the 16-bit USB EP `0x03` transfer and clocked into the DAC at 100 MHz.

## Pin Connections & Functions

The DAC908 is an 8-bit, high-speed parallel DAC. Below are the critical pin functions and how they connect in the BEDO-Scope AWG architecture:

| Pin Name(s) | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **D0–D7** | Digital Input | 8-bit parallel data bus (AWG Data). Connected to the FPGA. *(Note: Only 8 bits are used, the other 8 bits of the 16-bit USB endpoint are reserved for future expansion).* |
| **CLOCK** | Digital Input | Data update clock. Driven by the FPGA to latch the parallel data at the 100 MSPS (target) rate. |
| **IOUT / IOUT\\** | Analog Output | Complementary analog current outputs. These feed into a transimpedance amplifier stage to produce the final AWG voltage output. |
| **REFIO** | Analog I/O | Internal/External Reference Voltage. Used in conjunction with the 1-Channel I2C DAC (MCP4725) to control the DC offset of the AWG output. |
| **SLEEP** | Digital Input | Sleep control. Used for power saving when the AWG is not active. |

## Datasheet References

The official datasheet is linked here: ![[DAC908.pdf]]
You can use the PDF++ annotator plugin directly on the file above to capture and link specific register details.
- *Key Pages to Note:*
  - **Pin Configuration:** Page 2
  - **Timing Diagram Details:** Page 4
  - **Basic Operation & Analog Output:** Page 7

---
**Parent Link:** [[10_Hardware_Overview]]
