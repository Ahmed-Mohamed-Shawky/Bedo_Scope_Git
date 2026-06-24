# 20. FPGA Architecture (Prototype 2)

The FPGA acts as the central data router and hardware controller for the BEDO-Scope. It bridges the high-speed data converters (ADCs and DAC) to the USB interface (Cypress FX3) while also managing the slow-speed communication interfaces (SPI, I2C) for the Analog Front End (AFE).

## 1. System Overview

For Prototype 2, the FPGA communicates with the Cypress FX3 over a 16-bit Slave FIFO interface. The architecture is built around **four dedicated USB endpoints**, each mapped to an internal FIFO buffer within the FPGA.

*   **Endpoint 0x81 (IN):** ADC 1 Data (Analog Channels 1 & 2)
*   **Endpoint 0x82 (IN):** ADC 2 Data (Analog Channels 3 & 4)
*   **Endpoint 0x03 (OUT):** AWG Waveform Data
*   **Endpoint 0x04 (OUT):** Hardware Control Commands (Gain, Offset, etc.)

## 2. Block Diagram

```mermaid
graph TD
    %% External Interfaces
    subgraph FX3 ["Cypress FX3"]
        EP81[EP 0x81 IN]
        EP82[EP 0x82 IN]
        EP03[EP 0x03 OUT]
        EP04[EP 0x04 OUT]
        CTRL[Enable Pins: AWG, ADC1, ADC2]
    end

    subgraph ADCS_DAC ["ADCs & DAC"]
        ADC1[ADC 1: Ch1 & Ch2]
        ADC2[ADC 2: Ch3 & Ch4]
        AWG_DAC[AWG DAC: DAC908]
    end

    subgraph AFE_CTRL ["AFE Control & Sync"]
        PGA_SPI[PGA: LMH6518]
        OFFSET_I2C[Offset DACs: MCP4728 & MCP4725]
        SYNC_IO[External Sync I/O]
    end

    %% FPGA Modules
    subgraph FPGA_ARCH ["FPGA Architecture"]
        FSM[Bridge FSM Module]
        
        FIFO1[FIFO 1]
        FIFO2[FIFO 2]
        FIFO3[FIFO 3]
        FIFO4[FIFO 4]

        ADC_RDR[ADC Reader Module]
        AWG_MOD[AWG Channel Module]
        HW_CTRL[Hardware Control Module]
        SYNC_MOD[Synchronization Module]
        
        SPI_CTRL[SPI Controller]
        I2C_CTRL[I2C Controller]
    end

    %% Data Flow
    ADC1 --> ADC_RDR
    ADC2 --> ADC_RDR
    ADC_RDR --> FIFO1
    ADC_RDR --> FIFO2

    FIFO1 <--> FSM
    FIFO2 <--> FSM
    FSM <--> FIFO3
    FSM <--> FIFO4

    FIFO3 --> AWG_MOD
    AWG_MOD --> AWG_DAC

    FIFO4 --> HW_CTRL
    HW_CTRL --> SPI_CTRL
    HW_CTRL --> I2C_CTRL
    HW_CTRL -.-> SYNC_MOD

    SPI_CTRL --> PGA_SPI
    I2C_CTRL --> OFFSET_I2C
    SYNC_MOD <--> SYNC_IO

    %% FX3 Connections
    FSM <-->|16-bit Data Bus| EP81
    FSM <-->|16-bit Data Bus| EP82
    FSM <-->|16-bit Data Bus| EP03
    FSM <-->|16-bit Data Bus| EP04
    CTRL -.->|Active Low| FSM
    CTRL -.->|Active Low| AWG_MOD

    classDef external fill:#2d2d2d,stroke:#555,stroke-width:2px;
    classDef internal fill:#1a4d2e,stroke:#4caf50,stroke-width:2px;
    class FX3,ADCS_DAC,AFE_CTRL external;
    class FPGA_ARCH internal;
```

## 3. Core Modules

### 3.1 Bridge FSM Module (FX3 Interface)
This module is the master traffic controller for the Slave FIFO bus. It is responsible for reading data from the outgoing FIFOs (1 & 2) and writing it to the FX3, as well as reading data from the FX3 and writing it to the incoming FIFOs (3 & 4).

*   **Dynamic Polling:** The FSM monitors three Active Low enable pins sent directly from the FX3 (`AWG_EN`, `ADC1_EN`, `ADC2_EN`). The FSM **only** serves the endpoints that are currently active, ensuring maximum bus bandwidth is allocated to active streams.

### 3.2 ADC Reader Module
This module runs continuously to capture data from both dual-channel ADCs (AD9288).
*   It reads the 8-bit parallel buses from the ADCs.
*   It packs the dual 8-bit channels into single 16-bit words.
*   It pushes the packed data into `FIFO 1` (for ADC 1) and `FIFO 2` (for ADC 2).

### 3.3 AWG Channel Module
This module is responsible for arbitrary waveform generation.
*   It pulls waveform data out of `FIFO 3`.
*   It stores the waveform in an internal buffer/BRAM.
*   It continuously streams this data to the external **DAC908E_2K5**.
*   Since the DAC908 is an 8-bit DAC, only the lower 8 bits of the 16-bit word from `FIFO 3` are used. The upper 8 bits are reserved for future expansion (e.g., a second AWG channel).
*   The module only drives the DAC if the `AWG_EN` pin from the FX3 is active.

### 3.4 Hardware Control Module
This module decodes commands sent from the Host PC Python application via `Endpoint 0x04`.
*   It pulls 16-bit command frames from `FIFO 4`.
*   **Frame Structure (Example):** The upper bits (e.g., 3 MSB) define the command target (AWG Offset, Channel 1 Gain, etc.), while the lower bits (e.g., 12 LSB) contain the payload data.
*   Once a command is decoded, it triggers the appropriate sub-module (SPI or I2C) to physically update the hardware.

### 3.5 SPI & I2C Controllers
*   **SPI Controller:** Talks to the four LMH6518 PGAs to set input coupling/bandwidth/gain.
*   **I2C Controller:** Talks to the MCP4728 (4-channel DAC for scope offset) and the MCP4725 (1-channel DAC for AWG offset).

### 3.6 Synchronization Module
This module handles system-level timing and synchronization for integrating the BEDO-Scope with other external equipment.
*   **Sync IN:** Accepts an external clock signal to drive the internal sampling logic, allowing the BEDO-Scope to lock its sample rate to an external master.
*   **Sync OUT:** Exports the internal system clock to allow external systems to synchronize their operations with the BEDO-Scope.
*   The selection between Internal Clock, Sync IN, and Sync OUT is managed by the Hardware Control Module.
