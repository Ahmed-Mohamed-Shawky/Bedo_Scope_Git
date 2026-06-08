---

---

---

> ([[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=4&selection=134,0,137,43&color=yellow|p.4]])
> Table 2. Description of FX3 Firmware Source Files
## cyfx_gcc_startup.S
Cypress FX3 firmware startup code

---

## cyfxconfigfpga.c
This file illustrates the configuration of FPGA in a Slave Serial mode example. It contains the following functions:
- **Main:** Initializes the FX3 device, sets up caches, configures the FX3 I/Os, and starts the RTOS kernel.
- **CyFxConfigFpgaApplnInit:** Initializes the FX3 GPIO and SPI modules. Configure GPIO[50] and GPIO[52] as input signals. Initializes the FX3 USB block for enumeration.
- **CyFxConfigFpgaApplnStart:** Endpoint configuration for USB transfers and DMA channel configuration for data transfers from USB block to SPI block of FX3.
- **CyFxConfigFpgaApplnStop:** De-initializes the FX3 GPIO and SPI modules to allow reconfiguration of the I/O matrix.
- **CyFxConfigFpga:** Writes configuration data to the Xilinx FPGA over the Slave Serial interface.

---

## cyfxconfigfpga.h
This file contains the constants and definitions used by the Configure FPGA application example.

---

## cyfxslifosync.c
This file illustrates the Slave FIFO Synchronous mode example. It contains the following functions:
- **CyFxApplicationDefine:** Creates an application thread to perform data transfers over the Slave FIFO interface.
- **SlFifoAppThread_Entry:** Application thread function that calls initialization functions for internal blocks of FX3. Waits for the events to configure FPGA and switches to the Slave FIFO interface once the FPGA configuration is successful.
- **CyFxSwitchtoslFifo:** Reconfigures the FX3 I/O matrix per the Slave FIFO interface requirement.
- **CyFxSlFifoApplnInit:** Initializes the processor interface block, loads the GPIF configuration for the Slave FIFO interface, and starts the GPIF state machine.
- **CyFxSlFifoApplnStart:** Endpoint configuration for USB transfers and DMA channel configuration for data transfers between the USB block and the GPIF II block of FX3.
- **CyFxSlFifoApplnStop:** This function stops the Slave FIFO application. This is called whenever a RESET or DISCONNECT event is received from the USB host. The endpoints are disabled, and the DMA channel is destroyed by this function.
- **CyFxSlFifoApplnUSBEventCB:** Handles USB events such as suspend, cable disconnect, reset, and resume.
- **CyFxSlFifoApplnUSBSetupCB:** Callback to handle the USB setup requests.
- **CyFxSlFifoApplnDebugInit:** Initializes the FX3 UART block for printing debug messages. The debug prints are routed to the UART and can be seen using a UART console running at 115200 baud.

---

## cyfxslifosync.h
This file contains the constants and definitions used by the Slave FIFO application.

---

## cyfxslifousbdscr.c
This file contains the USB descriptors needed for the Slave FIFO example.

---

## cyfxtx.c
This file defines the porting required for the ThreadX RTOS. It is provided in source form and must be compiled with the application source code.

---

## cyfxgpif2config.h
This file contains the GPIF II descriptors for the 16-bit and 32-bit Slave FIFO interface.