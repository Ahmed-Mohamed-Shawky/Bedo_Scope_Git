# Configuring a Xilinx FPGA Over USB Using Cypress EZ-USB FX3

**Source:** AN84868 Application Note by Cypress Semiconductor [cite: 3, 5]
**Tags:** #FPGA #USB #Cypress #FX3 #Xilinx #Hardware

## Overview
This application note details how to configure a Xilinx FPGA over a Slave Serial interface using the Cypress EZ-USB FX3 controller [cite: 9]. This method allows for downloading configuration files directly into a Xilinx FPGA over USB 2.0 or 3.0, replacing the need for dedicated configuration chips (like PROMs or processors) and eliminating the need for JTAG connectors on the board [cite: 10, 25, 26]. 

---

## [[Hardware Interface]]
The system relies on the **Xilinx Slave Serial Configuration Interface** [cite: 64]. The FX3 acts as the master to configure the FPGA [cite: 29].

### Key Pin Connections
The FX3's SPI hardware block is used to serialize configuration data received from the PC [cite: 119].
- **PROGRAM_B:** Connected to FX3 `SPI_SSN` [cite: 120]. Asserting this LOW resets the FPGA configuration process [cite: 96].
- **INIT_B:** Connected to FX3 `GPIO[52]` [cite: 121]. FX3 monitors this pin; it goes HIGH when the FPGA is ready to receive data [cite: 108, 109].
- **CCLK:** Connected to FX3 `SPI_CLOCK` [cite: 120]. The configuration clock signal [cite: 96].
- **DIN:** Connected to FX3 `SPI_MOSI` [cite: 120]. Serial data input for the configuration bitstream [cite: 96].
- **DONE:** Connected to FX3 `GPIO[50]` [cite: 121]. Goes HIGH when configuration is successfully completed [cite: 96, 337].

*Note: `PROGRAM_B`, `INIT_B`, and `DONE` are open-drain signals requiring pull-up resistors in the final design [cite: 83, 85].*

---

## [[Firmware Implementation]]
The FX3 firmware manages the initialization, data transfer, and post-configuration interface switching [cite: 133].

### 1. Initialization and SPI/GPIO Setup
- The I/O matrix is configured to enable the 16-bit GPIF II interface to support SPI [cite: 167].
- `GPIO[50]` and `GPIO[52]` are set as inputs to monitor the FPGA's `DONE` and `INIT_B` signals [cite: 168, 225].
- The SPI module is initialized to operate at a 25-MHz clock frequency [cite: 196].

### 2. DMA and Data Transfer
- A DMA Manual channel is established between the USB producer socket and CPU consumer socket [cite: 252]. This manually directs configuration data received on the Bulk OUT endpoint (0x01) to the SPI module [cite: 252].

### 3. Vendor Commands
The firmware responds to PC application vendor commands:
- **`0xB2` (`VND_CMD_SLAVESER_CFGLOAD`):** Triggers the start of the FPGA configuration sequence [cite: 274].
- **`0xB1` (`VND_CMD_SLAVESER_CFGSTAT`):** Sent automatically after data transmission; prompts the FX3 to switch interfaces if successful [cite: 275, 403, 404].

### 4. Interface Switch (Post-Configuration)
If the configuration succeeds (`DONE` goes HIGH), the SPI and GPIO modules are de-initialized [cite: 336, 337, 408, 409]. The firmware then reconfigures the I/O matrix to a 32-bit Slave FIFO interface to support high-bandwidth USB 3.0 data transfers for the final application [cite: 407, 410, 446].

---

## [[Software Utility]]
A PC-side host application named the **FPGA Configuration Utility** drives the process [cite: 499]. It is written in C# and utilizes Cypress's `CyUSB.dll` library [cite: 502].

### Key Features
- Detects Cypress USB devices (`VID 0x04B4`, `PID 0x00F1`) [cite: 135].
- Loads the FX3 firmware image (`.img` file) into FX3 RAM [cite: 505, 551].
- Allows selection of the FPGA configuration bitstream (`.bin` file) [cite: 505]. *(If only a `.bit` file is present, tools like PromGen must be used to convert it to `.bin`) [cite: 622].*
- Manages the download sequence and provides visual status updates for each step [cite: 506].

---

## [[Operating Instructions]]
To execute the configuration demo using a Xilinx SP601 Evaluation Kit and an FX3 SuperSpeed Explorer Kit [cite: 531]:

1. **Physical Connections:** Interconnect the boards using a Samtec-to-FMC connector and run wires for the 5 configuration pins as detailed in the hardware section [cite: 534, 535].
2. **Connect Device:** Plug the FX3 kit into the PC via USB. The utility will indicate the "Bootloader Device" is connected [cite: 549, 550].
3. **Download Firmware:** Use the utility to load `ConfigFpgaSlaveFifoSync.img` [cite: 551].
4. **Select Bitstream:** Choose the FPGA configuration file, `fpga_master.bin` [cite: 615, 625].
5. **Configure:** Press the "Configure" button. If successful, the `DS9` LED on the SP601 board will illuminate, and the FX3 will switch to the Slave FIFO interface [cite: 652, 693].
6. **Verify Loopback:** Use the Cypress USB Control Center to verify data transfer. Send `TEST.txt` to the Bulk OUT endpoint (0x01) and retrieve it from the Bulk IN endpoint (0x81) to ensure the data matches [cite: 709, 710, 739].
