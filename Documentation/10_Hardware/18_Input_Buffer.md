---
component: Input Buffer
part_number: BUF802
manufacturer: Texas Instruments
interface: None (Passive)
datasheet: "[[BUF802.pdf]]"
tags: [hardware, buffer, frontend, analog]
aliases: [Input Buffer, BUF802]
---
# Input Buffer Subsystem (BUF802)

> [!summary] Overview
> The Input Buffer subsystem utilizes the **BUF802**, a high-impedance, high-bandwidth open-loop input buffer from Texas Instruments. It is placed in the scope analog input signal path between the 50× attenuator stage and the DC offset / bias control stage (OPA140 + TMUX4053).

## Architecture and Control
- **Hardware Configuration:** One BUF802 per oscilloscope channel (4 total in Prototype 2).
- **Control Interface:** None — the BUF802 is always-on and requires no digital control from the FPGA or FX3.
- **Functionality:** Provides high-impedance buffering to isolate the attenuator network from the downstream offset/bias and PGA stages. This prevents loading effects on the attenuator, preserving signal fidelity before the signal enters the [[13_Digital_Amplifier|LMH6518 PGA]].

## Signal Path Context

```
BNC Input → AC/DC Coupling (TMUX4053) → 50× Attenuator → **BUF802** → DC Offset & Bias (OPA140) → PGA (LMH6518) → ADC (AD9288)
```

## Pin Connections & Functions

The BUF802 is a simple high-impedance buffer. Below are the critical pin functions and how they connect in the BEDO-Scope architecture:

| Pin Name(s) | Pin Type | Function / Hardware Connection |
| :--- | :--- | :--- |
| **IN+** | Analog Input | High-impedance input from the 50× attenuator output. |
| **OUT** | Analog Output | Buffered output, connected to the DC offset / bias control stage. |
| **V+, V-** | Power Supply | Bipolar power supply rails. Powered by the AFE ±5V rails (controlled by FX3 `FE_EN`). |

> [!NOTE]
> The BUF802 has no digital control pins. It is purely a passive analog component in the signal chain. Its power is gated by the system-level `FE_EN` power enable controlled by the FX3.

## Datasheet References

The official datasheet is linked here: ![[BUF802.pdf]]
- *Key Pages to Note:*
  - **Pin Configuration:** See pinout diagram
  - **Input Impedance Specifications:** Check input bias current and impedance specs
  - **Bandwidth & Slew Rate:** Verify bandwidth exceeds the 8 MHz system bandwidth target

---
**Parent Link:** [[10_Hardware_Overview]]
