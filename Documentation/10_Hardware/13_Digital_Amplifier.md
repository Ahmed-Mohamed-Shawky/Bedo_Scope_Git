---
component: Digital Amplifier (PGA)
part_number: LMH6518SQX/NOPB
manufacturer: Texas Instruments
interface: SPI
datasheet: "[[LMH6518.pdf]]"
tags: [hardware, pga, amplifier, frontend]
aliases: [Digital Amplifier, LMH6518]
---
# Digital Amplifier (PGA) Subsystem

> [!summary] Overview
> The Digital Amplifier subsystem uses the **LMH6518** Programmable Gain Amplifier (PGA) for each of the oscilloscope channels. It provides digitally controlled variable gain to properly scale the incoming analog signals before they reach the ADC.

## Architecture and Control
- **Hardware Configuration:** One LMH6518 per channel (Total of 4 PGAs in Prototype 2).
- **Control Interface:** 3-wire SPI (`PGA_CSn`, `PGA_SCLK`, `PGA_SDIO`) driven by the FPGA.
- **Offset Control:** The vertical offset for each PGA is provided by an external 4-Channel I2C DAC ([[14_Analog_Offset_DAC]]).
- **Output:** The LMH6518 provides a differential output that is directly coupled to the ADC subsystem ([[11_ADC_Subsystem]]).

## Pin Connections & Functions

The LMH6518 provides digitally controlled variable gain. Below are the critical pin functions and how they connect in the BEDO-Scope architecture:

| Pin Name(s) | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **IN+ / IN-** | Analog Input | Differential/Single-ended analog input from the AC/DC Coupling scaling circuit. |
| **OUT+ / OUT-** | Analog Output | Differential analog output. Connected directly to the ADC differential inputs (`AIN+ / AIN-`). |
| **CSn**| Digital Input | Active-low SPI Chip Select. Driven by the FPGA (`PGA_CSn`) to initiate SPI transactions. |
| **SCLK** | Digital Input | SPI Serial Clock. Driven by the FPGA (`PGA_SCLK`). |
| **SDIO** | Digital I/O | SPI Serial Data In/Out. Driven by the FPGA (`PGA_SDIO`) to set the gain registers and filters. |
| **V_AUX** | Analog Input | Auxiliary offset voltage input. Driven by the 4-Channel I2C DAC ([[14_Analog_Offset_DAC\|MCP4728]]) to control vertical shift. |

## Datasheet References

The official datasheet is linked here: ![[LMH6518.pdf]]
- *Key Pages to Note:*
  - **Pin Configuration:** Page 4
  - **SPI Register Map & Timing:** Page 24
  - **Application Information:** Page 31

---
**Parent Link:** [[10_Hardware_Overview]]
