# 30. Cypress FX3 USB Bridge (Prototype 2)

The Cypress EZ-USB FX3 serves as the high-speed bridge between the Host PC (USB 3.0) and the FPGA (16-bit Slave FIFO). It handles massive data streaming via direct memory access (DMA) while using its internal ARM9 CPU to manage slower, low-level hardware control signals via USB Control Transfers.

## 1. Data Streaming (Auto DMA)

To maximize USB 3.0 bandwidth, the FX3 firmware configures **four Auto DMA Channels**. In Auto mode, data flows directly between the USB endpoints and the GPIF II (General Programmable Interface) sockets without passing through the FX3's internal CPU.

| Endpoint Address | Direction (USB Perspective) | FPGA Target | Payload Description |
| :--- | :--- | :--- | :--- |
| **`0x81`** | **IN** (FPGA to PC) | `FIFO 1` | **ADC 1 Data:** Packed 16-bit word containing samples from Scope Ch1 & Ch2. |
| **`0x82`** | **IN** (FPGA to PC) | `FIFO 2` | **ADC 2 Data:** Packed 16-bit word containing samples from Scope Ch3 & Ch4. |
| **`0x03`** | **OUT** (PC to FPGA) | `FIFO 3` | **AWG Data:** High-speed streaming waveform data for the DAC908. |
| **`0x04`** | **OUT** (PC to FPGA) | `FIFO 4` | **Hardware Commands:** 16-bit frames defining FPGA control operations (e.g., gain, offset). |

> [!NOTE]
> Unlike Prototype 1 which relied on multiple FX3 flags (FLAGB, FLAGC, etc.) for round-robin polling, Prototype 2 utilizes a unified **FLAG_A** (`Current_Thread_DMA_Ready`) design for the GPIF interface.

## 2. Hardware Control (Vendor Commands)

While high-speed data (like AWG waveforms and PGA SPI commands) flows through the Auto DMA channels to the FPGA, the FX3 CPU intercepts standard USB Control Transfers (Vendor Requests) to drive physical GPIO pins on the BEDO-Scope PCB.

### 2.1 Native FX3 Controls
These features are controlled entirely by the FX3, bypassing the FPGA:
*   **AC/DC Coupling Relays:** Custom vendor commands toggle FX3 GPIOs to switch the physical relays at the front of each analog input channel.
*   **LED States:** Custom vendor commands toggle FX3 GPIOs to provide visual feedback on the front panel.

### 2.2 FPGA Subsystem Enables (New for Prototype 2)
To save FPGA logic and allow the Host PC to power down or isolate data paths, the FX3 uses three repurposed GPIO pins as **Active Low Enables** for the FPGA Bridge FSM. 

*   **`GPIO[22]`**: Controls `ADC1_EN` (Analog Input Channels 1 & 2)
*   **`GPIO[23]`**: Controls `ADC2_EN` (Analog Input Channels 3 & 4)
*   **`GPIO[25]`**: Controls `AWG_EN` (Arbitrary Waveform Generator)

When the Host PC sends a vendor command to enable one of these subsystems, the FX3 drives the respective GPIO low. The FPGA's internal FSM monitors these pins and will only open its internal FIFOs to the active GPIF addresses.
