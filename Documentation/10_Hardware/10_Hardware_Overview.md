---
tags: [hardware, system, architecture, overview]
aliases: [System Architecture, Hardware Overview]
---

# System Hardware Architecture

> [!summary] Subsystem Role
> This document details the complete hardware data flow of the BEDO-Scope project. It maps the signal path from the physical analog inputs, through the conditioning circuits (PGA/Offset DACs), digitization (ADC/DAC), digital processing (FPGA), and finally the high-speed bridge to the Host PC (Cypress FX3). 
> 
> *It also maps the critical control signals, including the Cypress FX3's role as a master controller for AC/DC Coupling and specific Front-End power rails.*

## Complete System Data Flow

*(Note: While Excalidraw is great for free-hand sketches and custom PCB layout drawings, this auto-generated Mermaid diagram scales dynamically, is fully text-searchable, and renders beautifully in Obsidian for high-level block architectures.)*

```mermaid
flowchart TD
    %% Host PC Layer
    subgraph PC_Layer ["Host PC Software"]
        PC["Python GUI (DearPyGui)"]
    end

    %% USB Bridge Layer
    subgraph USB_Bridge ["Cypress EZ-USB FX3"]
        FX3["CYUSB3014 Controller"]
    end

    %% FPGA Layer
    subgraph FPGA_Core ["Xilinx FPGA (Vivado)"]
        FPGA["FPGA Core Logic & Buffers"]
        PLL["Internal PLL / Clock Gen"]
    end

    %% Analog Frontend - Scope
    subgraph Scope_AFE ["Oscilloscope Frontend (x4 Channels)"]
        AFE_In["Analog Input"] --> AC_DC["AC/DC Coupling & Scaling"]
        AC_DC --> PGA["LMH6518 PGA"]
        PGA -- "Differential Data" --> ADC["AD9288 ADC"]
        Offset_DAC_Scope["MCP4728 4-Ch I2C DAC"] -- "Offset Voltage" --> PGA
    end

    %% Analog Frontend - AWG
    subgraph AWG_AFE ["Arbitrary Waveform Gen (x1 Channel)"]
        DAC_AWG["DAC908 Parallel DAC"] --> AWG_Out["Analog Output"]
        Offset_DAC_AWG["MCP4725 1-Ch I2C DAC"] -- "Offset Voltage" --> DAC_AWG
    end

    %% System Connections
    PC <--"SuperSpeed USB 3.0"--> FX3
    FX3 <--"GPIF II (Slave FIFO, 32-bit)"--> FPGA
    
    %% FX3 Control Connections
    FX3 -- "Coupling Control (GPIO)" --> AC_DC
    FX3 -- "FE_EN & ACQ_EN (Power Control)" --> Scope_AFE
    FX3 -- "FE_EN (Power Control)" --> AWG_AFE
    
    %% FPGA Data Connections
    ADC -- "Parallel Data Bus" --> FPGA
    FPGA -- "8-bit Parallel Data" --> DAC_AWG
    
    %% FPGA Control Connections
    FPGA -- "I2C Control" --> Offset_DAC_Scope
    FPGA -- "I2C Control" --> Offset_DAC_AWG
    FPGA -- "SPI Control" --> PGA
    PLL -- "80 MHz Clock" --> ADC
```

## Hardware Component Details

### 1. Analog Frontend (AFE)
The AFE is responsible for signal conditioning and digitization.
- **`11_ADC_Subsystem.md`**: Dual **[[11_ADC_Subsystem|AD9288]]** 8-bit Analog-to-Digital Converters (4 channels total).
- **`12_DAC_AWG_Subsystem.md`**: **[[12_DAC_AWG_Subsystem|DAC908E_2K5]]** 8-bit Digital-to-Analog Converter for the Arbitrary Waveform Generator (AWG) channel.
- **`13_Digital_Amplifier.md`**: Quad **[[13_Digital_Amplifier|LMH6518]]** Variable Gain Amplifiers (SPI controlled) for the analog input front end.
- **`14_Offset_DAC.md`**: **[[14_Analog_Offset_DAC|MCP4728]]** (4-channel, I2C) and **[[16_AWG_Fine_Offset_Digital_Pot|MCP4725]]** (1-channel, I2C) for precise DC offset adjustments.
- **`15_Sync_Interface.md`**: **[[17_Sync_Interface|FIN1019MTCX]]** LVDS transceiver handling external BNC clock sync (In/Out).

### 2. Digital Core (FPGA)
The **[[20_FPGA_Architecture|FPGA]]** acts as the central brain for hardware timing and high-speed data routing. 
- It generates the high-speed clocks via internal PLLs.
- It interfaces with the high-speed ADCs and DACs using parallel buses.
- It controls the PGAs and Offset DACs via SPI and I2C buses.
- It buffers the massive influx of ADC data and pushes it to the FX3.
- *(Note: The FPGA Core power is always enabled directly from the USB VBUS).*

### 3. USB 3.0 Bridge & System Controller (Cypress FX3)
The **[[30_USB_FX3_Bridge|Cypress EZ-USB FX3]]** acts as the primary system controller and data pipeline to the PC.
- **Data Pipeline:** Connects to the FPGA via the **GPIF II** interface (operating as a Synchronous Slave FIFO) to package raw parallel data into USB 3.0 bulk transfers.
- **AC/DC Coupling Control:** Uses dedicated GPIO pins to switch the front-end analog coupling state (between AC and DC) for the oscilloscope channels.
- **Power Management (FE_EN & ACQ_EN):** Controls specific hardware blocks dynamically to manage power consumption and signal integrity:
  - **`FE_EN` (Front-End Enable):** Controls the `+5V` and `-5V` power rails. It actively enables and disables the operational amplifiers used in the analog inputs (Scope AFE) and the AWG output (AWG AFE).
  - **`ACQ_EN` (Acquisition Enable):** Specifically controls the power for the analog input buffers in the Scope AFE.

## KiCad Project
The KiCad schematic and PCB layout files for this entire system (Prototype 2) are located in the `HW/BEDO_SCOPE_KiCad/` directory. Reference `CYPRESS_CONNECTION.kicad_sch` and `POWER_CYPERSS.kicad_sch` for specific power routing and AC/DC coupling topologies.

---
**Parent Link:** [[00_BEDO-Scope_Home]]
