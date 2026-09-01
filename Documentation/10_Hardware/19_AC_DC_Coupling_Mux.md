---
component: AC/DC Coupling Mux
part_number: TMUX4053
manufacturer: Texas Instruments
interface: GPIO (FX3 Controlled)
channels: 3 switches per IC (1 used per scope channel)
datasheet: "[[TMUX4053.pdf]]"
tags: [hardware, mux, coupling, frontend, analog]
aliases: [AC/DC Coupling Mux, TMUX4053]
---
# AC/DC Coupling Mux Subsystem (TMUX4053)

> [!summary] Overview
> The AC/DC Coupling subsystem utilizes the **TMUX4053**, a triple 2-channel analog multiplexer/demultiplexer. It is placed at the front of each oscilloscope channel's signal path to select between AC-coupled (capacitor-blocked DC) and DC-coupled (direct) input modes.

## Architecture and Control
- **Hardware Configuration:** One TMUX4053 per oscilloscope channel (4 total in Prototype 2).
- **Control Interface:** FX3 GPIO pins — each channel's coupling state is toggled via a USB Vendor Command (`0x5A`) from the Host PC.
- **Functionality:** The TMUX4053 switches the analog input path between:
  - **AC Coupling:** Input passes through a series DC-blocking capacitor before reaching the attenuator.
  - **DC Coupling:** Input is routed directly to the attenuator, preserving DC offset information.

## Signal Path Context

```
BNC Input → **TMUX4053 (AC/DC Select)** → 50× Attenuator → BUF802 → DC Offset & Bias → PGA → ADC
```

## FX3 GPIO Control

The TMUX4053 select lines are driven by FX3 GPIO pins, not the FPGA. The control is handled entirely through USB Vendor Commands on Endpoint 0.

| Channel | FX3 GPIO | Vendor Cmd | `wIndex` | AC = `wValue 0` | DC = `wValue 1` |
| :--- | :---: | :---: | :---: | :--- | :--- |
| **CH 1** | `GPIO[38]` | `0x5A` | `1` | GPIO LOW | GPIO HIGH |
| **CH 2** | `GPIO[36]` | `0x5A` | `2` | GPIO LOW | GPIO HIGH |
| **CH 3** | `GPIO[37]` | `0x5A` | `3` | GPIO LOW | GPIO HIGH |
| **CH 4** | `GPIO[34]` | `0x5A` | `4` | GPIO LOW | GPIO HIGH |

> [!NOTE]
> The GPIO pin assignments and vendor command details are documented in [[01-USB_Vendor_Commands]].

## Pin Connections & Functions

The TMUX4053 is a triple 2:1 analog switch. Below are the critical pin functions for its BEDO-Scope integration:

| Pin Name(s) | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **Sx** | Digital Input | Select pin for each switch channel. Driven by FX3 GPIO to choose AC or DC path. |
| **Ax, Bx** | Analog I/O | The two input paths (AC-coupled and DC-coupled signal). |
| **COMx** | Analog I/O | Common output — connected to the 50× attenuator input. |
| **VDD, GND** | Power Supply | Single-supply operation from the AFE power rail. |
| **EN** | Digital Input | Active-high enable. Typically tied high (always enabled). |

## Datasheet References

The official datasheet is linked here: ![[TMUX4053.pdf]]
- *Key Pages to Note:*
  - **Pin Configuration:** See pinout diagram for package used
  - **On-Resistance:** Check R_ON specification for signal integrity
  - **Bandwidth:** Verify analog bandwidth exceeds 8 MHz system target
  - **Charge Injection:** Important for AC coupling switching transients

---
**Parent Link:** [[10_Hardware_Overview]]
