---
component: Offset DAC (Scope)
part_number: MCP4728T-E/UN
manufacturer: Microchip Technology
resolution: 12-bit
interface: I2C
channels: 4
datasheet: "[[MCP4728.pdf]]"
tags: [hardware, dac, offset, frontend]
aliases: [Scope Offset DAC, MCP4728]
---
# Offset DAC Subsystem (Scope)

> [!summary] Overview
> The Offset DAC subsystem utilizes the **MCP4728**, a Quad (4-Channel) 12-bit Voltage Output DAC with an I2C interface. It is used to individually control the analog vertical offset for each of the 4 oscilloscope channels.

## Architecture and Control
- **Hardware Configuration:** A single MCP4728 chip serving all 4 input channels.
- **Control Interface:** I2C Bus controlled directly by the FPGA.
- **Functionality:** The analog output voltages from the MCP4728 are fed into the respective LMH6518 PGAs ([[13_Digital_Amplifier]]) to shift the vertical baseline of the analog signals before digitization.

## Pin Connections & Functions

The MCP4728 is a Quad 12-bit I2C DAC. Below are the critical pin functions and how they connect in the BEDO-Scope architecture:

| Pin Name(s) | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **SCL** | Digital Input | I2C Serial Clock. Driven by the FPGA I2C controller. |
| **SDA** | Digital I/O | I2C Serial Data. Bidirectional bus connected to the FPGA I2C controller. |
| **VOUTA – VOUTD** | Analog Output | Four independent voltage outputs. Each output connects to the `V_AUX` offset input of one of the four [[13_Digital_Amplifier\|LMH6518 PGAs]]. |
| **LDAC** | Digital Input | Latch DAC input. Used to update all DAC outputs simultaneously. |
| **RDY/BSY** | Digital Output | Ready/Busy indicator for internal EEPROM programming. |

## Datasheet References

The official datasheet is linked here: ![[MCP4728.pdf]]
- *Key Pages to Note:*
  - **I2C Serial Interface:** Page 35
  - **Register Map & Command Structure:** Page 40
  - **Application Examples:** Page 61

---
**Parent Link:** [[10_Hardware_Overview]]
