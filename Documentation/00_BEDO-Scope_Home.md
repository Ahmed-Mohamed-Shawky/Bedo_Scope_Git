---
tags: [moc, bedoscope, overview]
aliases: [Home, BEDO-Scope MOC]
---

# BEDO-Scope

> [!summary] Project Overview
> **BEDO-Scope** is a custom-designed, PC-based USB Digital Storage Oscilloscope (DSO) and Arbitrary Waveform Generator (AWG). This project is a full hardware and software co-design, integrating an FPGA for high-speed data acquisition, a Cypress EZ-USB FX3 controller for SuperSpeed USB 3.0 streaming, and a high-performance Python host GUI.

![[BEDO-Scope-Digram.svg]]

## Subsystems Map of Content (MOC)

### 1. Hardware & Analog Frontend (AFE)
The physical board design (KiCad) and analog signal conditioning.
- [[10_Hardware_Overview]]
- **Components**:
  - [[11_ADC_Subsystem]]
  - [[12_DAC_AWG_Subsystem]]
  - [[13_Digital_Amplifier]]
  - [[14_Offset_DAC]]

### 2. FPGA & Digital Logic
The Xilinx Vivado (2022.1) project that orchestrates the high-speed data sampling, buffering, and waveform generation.
- [[20_FPGA_Architecture]]

### 3. USB Bridge & Firmware
The Cypress EZ-USB FX3 firmware handling the bridging between the FPGA and the Host PC via USB 3.0.
- [[30_USB_FX3_Bridge]]

### 4. Host PC Software
The Python-based PC application utilizing **DearPyGui** for high-performance, GPU-accelerated visualization and control.
- [[40_Host_Software_Python]]

---

## Important Reference Documents
- [[BEDO-Scope Specifications]]
- [[BEDOSCOPE.xlsx]]
- [[Plugins used]]
