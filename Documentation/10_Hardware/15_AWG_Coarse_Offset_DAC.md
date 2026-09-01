---
component: Offset DAC (AWG)
part_number: MCP4725T-E/UN
manufacturer: Microchip Technology
resolution: 12-bit
interface: I2C
channels: 1
datasheet: "[[MCP4725.pdf]]"
tags:
  - hardware
  - dac
  - offset
  - awg
aliases:
  - AWG Coarse Offset DAC
  - MCP4725
---
# AWG Offset DAC Subsystem

> [!summary] Overview
> The AWG Offset DAC subsystem utilizes the **MCP4725**, a single-channel 12-bit Voltage Output DAC with non-volatile memory and an I2C interface. It is used to control the analog vertical DC offset for the Arbitrary Waveform Generator (AWG) output.

## Architecture and Control
- **Hardware Configuration:** A single MCP4725 chip serving the AWG output channel.
- **Control Interface:** I2C Bus controlled directly by the FPGA.
- **Functionality:** The analog output voltage from the MCP4725 provides the precise DC offset level, working in conjunction with the high-speed DAC908E/2K5 ([[12_DAC_AWG_Subsystem]]) to shift the baseline of the generated analog waveform.

## Pin Connections & Functions

The MCP4725 is a single-channel 12-bit I2C DAC. Below are the critical pin functions and how they connect in the BEDO-Scope architecture:

| Pin Name | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **SCL** | Digital Input | I2C Serial Clock. Driven by the FPGA I2C controller. |
| **SDA** | Digital I/O | I2C Serial Data. Bidirectional bus connected to the FPGA I2C controller. |
| **VOUT** | Analog Output | Single voltage output. Connects to the offset control circuitry for the DAC908. |
| **A0** | Digital Input | I2C Address selection pin. Allows configuration of the I2C address. |

## Datasheet References

The official datasheet is linked here: ![[MCP4725.pdf]]
- *Key Pages to Note:*
  - **I2C Serial Interface:** See I2C Serial Interface section for addressing.
  - **Command Structure:** See write command structure for updating DAC register and EEPROM.

---
**Parent Link:** [[10_Hardware_Overview]]
