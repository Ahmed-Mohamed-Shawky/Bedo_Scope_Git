---
component: Fine Offset Digital Pot (AWG)
part_number: MCP4452-104E
manufacturer: Microchip Technology
resolution: 8-bit (257 Taps)
interface: I2C
channels: 4 (Quad)
datasheet: "[[MCP4452.pdf]]"
tags:
  - hardware
  - digital-pot
  - offset
  - awg
aliases:
  - AWG Fine Offset Pot
  - MCP4452
---
# AWG Fine Offset Digital Pot Subsystem

> [!summary] Overview
> The AWG Fine Offset subsystem utilizes the **MCP4452-104E**, a Quad 8-bit (257 Taps) Digital Potentiometer with non-volatile memory and an I2C interface. It is used to provide fine tuning of the analog vertical DC offset for the Arbitrary Waveform Generator (AWG) channel, complementing the coarse offset provided by the DAC.

## Architecture and Control
- **Hardware Configuration:** The MCP4452 is a quad digital potentiometer (100k Ohm). One of its channels is dedicated to the AWG output circuitry to provide precise, high-resolution fine offset tuning.
- **Control Interface:** I2C Bus controlled directly by the FPGA.
- **Functionality:** The digital potentiometer acts as a programmable voltage divider or rheostat in the offset control path, allowing micro-adjustments to the baseline of the generated analog waveform to calibrate out offsets and improve accuracy.

## Pin Connections & Functions

The MCP4452 is an I2C Quad Digital Potentiometer. Below are the critical pin functions for its integration in the BEDO-Scope architecture:

| Pin Name | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **SCL** | Digital Input | I2C Serial Clock. Driven by the FPGA I2C controller. |
| **SDA** | Digital I/O | I2C Serial Data. Bidirectional bus connected to the FPGA I2C controller. |
| **P0W - P3W** | Analog I/O | Wiper terminals for the internal potentiometers. Used to fine-tune the offset voltage. |
| **A0, A1** | Digital Input | I2C Address selection pins. |

## Datasheet References

The official datasheet is linked here: ![[MCP4452.pdf]]
- *Key Pages to Note:*
  - **I2C Serial Interface:** See the I2C interface section for addressing details.
  - **Command Structure:** See the write/read command structures for updating wiper registers.
  - **Memory Organization:** Information on non-volatile (EEPROM) vs volatile wiper registers.

---
**Parent Link:** [[10_Hardware_Overview]]
