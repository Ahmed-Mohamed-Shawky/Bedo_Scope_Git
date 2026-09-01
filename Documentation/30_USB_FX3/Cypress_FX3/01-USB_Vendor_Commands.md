---
aliases:
tags:
---
---
# FX3 - GPIO & Vendor Command Specification

## 📋 Overview
This document outlines the hardware pin assignments and USB Control Endpoint (EP0) vendor commands used for managing the analog front-end states of the high-speed Data Acquisition (DAQ) system. Specifically, it defines the routing and control logic for the Channel Status LEDs and the AC/DC Coupling relays via the Cypress FX3 controller.

This specification serves as the primary technical reference for both the embedded firmware development and the PC-side software integration teams.

---
> [!Note] FX3 Software Vendor commands & pins
> To edit the channels led & coupling pins or the Vendor-Commands refer to the
> [cyfxslfifosync.c](file:///.../.../SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxslfifosync.c)
## 🔌 Hardware Pinout (GPIO Assignments)

The FX3 is configured to drive specific GPIO pins to control the channel LEDs and coupling circuits. These pins must be configured as **Outputs** in the IO Matrix (`gpioSimpleEn[1]`).

### [Status LEDs](USB_Led_Vendor_Cmd)
Indicates the active read-state of each specific channel.

| Channel | Macro Name | FX3 GPIO | Physical Pin |
| :--- | :--- | :---: | :---: |
| **CH 1** | `Ch1_Led_pin` | `33` | K2 |
| **CH 2** | `Ch2_Led_pin` | `35` | K1 |
| **CH 3** | `Ch3_Led_pin` | `39` | H2 |
| **CH 4** | `Ch4_Led_pin` | `42` | G2 |

### [AC/DC Coupling Control](USB_AC_DC_Offset_Vendor_Cmd.md)
Drives the analog front-end relays/switches to set the coupling mode of the input signals.

| Channel  | Macro Name         | FX3 GPIO | Physical Pin |
| :------- | :----------------- | :------: | :----------: |
| **CH 1** | `Ch1_Coupling_pin` |   `38`   |      J1      |
| **CH 2** | `Ch2_Coupling_pin` |   `36`   |      J2      |
| **CH 3** | `Ch3_Coupling_pin` |   `37`   |      J3      |
| **CH 4** | `Ch4_Coupling_pin` |   `34`   |      J4      |

### Endpoint Enable Control
Drives the Enable pins for the analog to digital converters and arbitrary waveform generator. These are **Active-Low** pins.

| Endpoint Target     | Macro Name    | FX3 GPIO | Physical Pin | Active-Low Logic |
| :------------------ | :------------ | :------: | :----------: | :--------------- |
| **ADC 1** (EP 0x81) | `ADC1_EN_Pin` |   `22`   |      G6      | `0V` = Enabled   |
| **ADC 2** (EP 0x82) | `ADC2_EN_Pin` |   `23`   |      K6      | `0V` = Enabled   |
| **AWG** (EP 0x03)   | `AWG_EN_Pin`  |   `25`   |      G5      | `0V` = Enabled   |

### Power Enable Control
Drives the Enable pins for the analog channels power.

| Function                    | Macro Name   | FX3 GPIO | Physical Pin |
| :-------------------------- | :----------- | :------: | :----------: |
| 5v Power Good Flag ->FX3    | `FE_PG_Pin`  |   `47`   |      E1      |
| 5v Power Enable <- FX3      | `FE_EN_Pin`  |   `49`   |      E4      |
| 3.3v ACQ Power Enable <-FX3 | `ACQ_EN_Pin` |   `57`   |      C4      |



---

## 🛠️ USB Vendor Commands (Setup Packets)

The PC software communicates state changes to the FX3 using standard USB Vendor Control Requests over Endpoint 0. 

### Addressing Architecture
All commands utilize the standard USB Setup Packet fields to parse instructions:
* **`bRequest`**: Defines the target parameter (LED vs. Coupling).
* **`wIndex`**: Defines the target Channel (1 through 4).
* **`wValue`**: Defines the desired State (On/Off or AC/DC).

#### Target Channel Definitions (`wIndex`)
| Channel | Macro | `wIndex` Value |
| :--- | :--- | :---: |
| CH 1 | `Ch1_Windex` | `1` |
| CH 2 | `Ch2_Windex` | `2` |
| CH 3 | `Ch3_Windex` | `3` |
| CH 4 | `Ch4_Windex` | `4` |

---
### Command 1: LED State Control
Used to toggle the indicator LEDs for active channels.

* **Command Macro:** `VND_CMD_Chx_Ledstate`
* **`bRequest` Value:** `0xA5`

**State Definitions (`wValue`):**
* `0` (`Led_Off`): Drives the corresponding GPIO **LOW**.
* `1` (`Led_On`): Drives the corresponding GPIO **HIGH**.

**Implementation Example (Python/PyUSB):**
```python
# Turn ON Channel 2 LED
ctrl_ep.ReqCode = 0xA5
ctrl_ep.Index   = 2
ctrl_ep.Value   = 1
```

---
### Command 2: AC/DC Coupling Control
Used to toggle the AC/DC Coupling relays for Analog channels.

* **Command Macro:** `VND_CMD_Chx_AC_DC_Coupling`
* **`bRequest` Value:** `0x5A`

**State Definitions (`wValue`):**
* `0` (`AC_Coupling`): Drives the corresponding GPIO **LOW**.
* `1` (`DC_Coupling`): Drives the corresponding GPIO **HIGH**.

**Implementation Example (Python/PyUSB):**
```python
# Turn ON DC_Coupling
ctrl_ep.ReqCode = 0x5A
ctrl_ep.Index   = 2        ## CH3 
ctrl_ep.Value   = 1
```

---
### Command 3: Endpoint Enable Control
Used to enable or disable the data flow for the ADCs and the AWG.

* **Command Macro:** `VND_CMD_Endpoint_Enable`
* **`bRequest` Value:** `0xA6`

**Target Endpoint (`wIndex`):**
* `0`: ADC1 (Endpoint 0x81)
* `1`: ADC2 (Endpoint 0x82)
* `2`: AWG/DAC (Endpoint 0x03)

**State Definitions (`wValue`):**
These pins are hardware **Active-Low**, meaning the physical pin is pulled LOW to enable the device. The FX3 firmware handles this logic inversion so the Python script can use intuitive boolean values.
* `0` (Disable): Instructs FX3 to disable the endpoint (Drives GPIO to **3.3V**).
* `1` (Enable): Instructs FX3 to enable the endpoint (Drives GPIO to **0V**).

**Implementation Example (Python/PyUSB):**
```python
# Enable ADC 1
ctrl_ep.ReqCode = 0xA6
ctrl_ep.Index   = 0
ctrl_ep.Value   = 1
```

---
### Command 4: Power Enable Control
Used to enable or disable the analog channels Power.

* **Command Macro:** `VND_CMD_Power_Enable`
* **`bRequest` Value:** `0xAA`

**Target Endpoint (`wIndex`):**
* `0`: All Power Control

**State Definitions (`wValue`):**
* `0` (Disable): Instructs FX3 to disable the HW Power (Drives GPIO to **0V**).
* `1` (Enable): Instructs FX3 to enable the HW Power (Drives GPIO to **3.3V**).

**Implementation Example (Python/PyUSB):**
```python
# Enable HardWare Power
ctrl_ep.ReqCode = 0xAA
ctrl_ep.Index   = 0
ctrl_ep.Value   = 1
```
