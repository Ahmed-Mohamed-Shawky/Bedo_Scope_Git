---
tags: [hardware, kicad, pcb, overview]
aliases: [Hardware Overview, AFE Overview]
---

# Hardware & Analog Frontend (AFE) Overview

> [!summary] Subsystem Role
> The Hardware subsystem captures the physical analog signals, scales and filters them (Analog Frontend), and digitizes them using high-speed ADCs. It also includes the DACs for the Arbitrary Waveform Generator (AWG) output. The PCB is designed using **KiCad**.

## Architecture & Data Flow

```mermaid
flowchart LR
    A[Analog Input] --> B[Offset DAC / Scaling]
    B --> C[Digital Amplifier]
    C --> D[ADC Subsystem]
    D -- Digital Bus --> E[FPGA]
    
    E -- Digital Bus --> F[DAC AWG Subsystem]
    F --> G[Analog Output]
```

## Component Database

This database tracks the core components used in the BEDO-Scope design. Each link contains detailed documentation, register mappings, and timing information.

| Component Type | Documentation Link | Status / Notes |
| :--- | :--- | :--- |
| **ADC** | [[11_ADC_Subsystem]] | 2-channel ADC currently serving Ch1 & Ch2 (Prototype 1). |
| **DAC (AWG)** | [[12_DAC_AWG_Subsystem]] | Output for the AWG. Data flow tested via Endpoint 0x82 loopback in Prototype 1. |
| **Digital Amplifier** | [[13_Digital_Amplifier]] | Programmable gain amplifier for vertical scaling. |
| **Offset DAC** | [[14_Offset_DAC]] | Used for vertical offset control. |

## KiCad Project
The KiCad design files are located in the `HW/BEDO_SCOPE_KiCad/` directory.

---
**Parent Link:** [[00_BEDO-Scope_Home]]
