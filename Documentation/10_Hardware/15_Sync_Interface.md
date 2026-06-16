# 15. Synchronization Interface (FIN1019)

The BEDO-Scope is equipped with a dedicated synchronization interface to lock its sample rate and operations to external equipment (Sync In), or to provide a master clock to external systems (Sync Out).

## 1. Hardware Overview

The physical sync interface consists of a standard **BNC connector** on the PCB. Because the BNC interface is single-ended (typically 50-ohm LVCMOS/LVTTL) and the FPGA requires high-speed differential signals for clocking to minimize jitter, an intermediate transceiver IC is used.

### The FIN1019MTCX LVDS Transceiver
The system uses the **onsemi FIN1019MTCX**, a 3.3V LVDS high-speed differential driver and receiver. 

*   **Direction Control:** The IC is half-duplex. Its direction (Transmit vs. Receive) is selected by the FPGA to determine whether the BNC port acts as a `Sync Out` or `Sync In`.
*   **Sync In Mode:** The FIN1019 receives a single-ended external clock from the BNC connector and converts it into a clean differential LVDS pair (`SYNC_IN_P` / `SYNC_IN_N`). This pair is routed directly into the FPGA's MMCM (Mixed-Mode Clock Manager) for global clock distribution.
*   **Sync Out Mode:** The FPGA generates a differential clock pair (`SYNC_OUT_P` / `SYNC_OUT_N`) which the FIN1019 converts into a single-ended signal to drive the BNC connector.

## 2. Pin Connections & Functions

| Pin/Signal Name | Source/Destination | Function Description |
| :--- | :--- | :--- |
| **BNC_IN/OUT** | BNC Connector | The single-ended physical interface for the external sync clock. Connected to the single-ended side of the FIN1019. |
| **SYNC_IN_P** | FPGA | Positive differential LVDS clock input to the FPGA (from FIN1019). Feeds the FPGA MMCM. |
| **SYNC_IN_N** | FPGA | Negative differential LVDS clock input to the FPGA (from FIN1019). Feeds the FPGA MMCM. |
| **SYNC_OUT_P** | FPGA | Positive differential LVDS clock output from the FPGA (to FIN1019). |
| **SYNC_OUT_N** | FPGA | Negative differential LVDS clock output from the FPGA (to FIN1019). |
| **SYNC_REn** | FPGA | Receiver Enable / Direction Control pin. The FPGA asserts this to swap the FIN1019 between driver (Sync Out) and receiver (Sync In) modes. |

## 3. Usage Context
This hardware acts entirely under the control of the **FPGA Hardware Control Module** (configured via USB Endpoint 0x04). The Host PC sends a command frame specifying the synchronization mode, and the FPGA toggles `SYNC_REn` and updates its internal MMCM multiplexers accordingly.
