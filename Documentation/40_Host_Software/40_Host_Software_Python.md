# 40. Host Software Architecture (Python)

The Host PC software serves as the graphical user interface (GUI) and the primary controller for the BEDO-Scope. It connects to the Cypress FX3 via USB 3.0, handles hardware initialization, streams high-speed data, and plots the results.

The application is written in **Python 3** and utilizes the following core technology stack:
1.  **GUI Framework:** `PySide6` (Qt for Python).
2.  **High-Speed Plotting:** `pyqtgraph` (hardware-accelerated plotting).
3.  **USB Communication:** The official Cypress `.NET` driver (`CyUSB.dll`) bridged to Python via the `pythonnet` (`clr`) package. This avoids issues with generic libusb/pyusb drivers on Windows.

## 1. Threading & Data Flow Architecture

The architecture currently relies heavily on the main GUI thread combined with asynchronous recovery workers.

### 1.1 The Main GUI Loop (`QTimer`)
Instead of a dedicated data-fetching thread, the application uses a Qt `QTimer` (`background_task_tick`) running every 50ms. 
*   During each tick, if "Continuous Read" is enabled, the GUI blocks briefly to pull exactly 8192 bytes (4096 samples × 2 bytes/sample) from both Endpoint `0x81` and `0x82` via `ep.XferData()`.
*   The raw data is immediately demultiplexed (e.g., separating the 16-bit word into `Ch1` [lower 8-bits] and `Ch2` [upper 8-bits]).
*   The `pyqtgraph` lines are immediately updated with the new arrays.

> [!WARNING]
> Because `XferData` is called synchronously inside the GUI thread's timer tick, a stalled USB transaction (e.g., if the FPGA stops asserting `SLRD_N`) will freeze the entire application until the endpoint timeout expires (currently set to 50ms).

### 1.2 Hardware Recovery Thread
To prevent the application from hanging when the FX3 is physically disconnected or rebooted, a separate `recovery_worker` background thread is spawned. This thread:
1.  Polls the USB bus for the FX3 Bootloader PID (`0x00F3`).
2.  If found, flashes the `ConfigFpgaSlaveFifoSync.img` RAM image.
3.  Waits for re-enumeration as the Application PID (`0x00F1`).
4.  Downloads the FPGA bitstream (`top_module.bin`) via a custom Vendor Command (`0xB2`).
5.  Hands control back to the GUI thread.

## 2. Hardware Control Implementation

### 2.1 Cypress Vendor Commands (Control Transfers)
Low-speed toggles (AC/DC coupling relays and Front Panel LEDs) are handled by sending USB Control Transfers (`ReqType = CyConst.REQ_VENDOR`) over Endpoint 0 directly to the FX3 CPU.
*   `CMD_LED_STATE (0xA5)`
*   `CMD_COUPLING_STATE (0x5A)`

### 2.2 Pending Prototype 2 Upgrades
Based on the Prototype 2 hardware and FPGA specification, the host software will need the following expansions:
1.  **FPGA Subsystem Enables:** New vendor commands must be added to toggle `GPIO[22]`, `GPIO[23]`, and `GPIO[25]` (ADC1, ADC2, and AWG enables).
2.  **Hardware FSM Configuration (EP 0x04):** A new bulk OUT endpoint (`0x04`) needs to be bound in the `ep_dict`. The GUI will need to construct and send 16-bit control frames to this endpoint to set the PGA gains, Scope Offsets, and Sync Module routing.
