# 40. Host Software Architecture (Python)

The Host PC software serves as the graphical user interface (GUI) and the primary controller for the BEDO-Scope. It connects to the Cypress FX3 via USB 3.0, handles hardware initialization, streams high-speed data, and plots the results.

The application is written in **Python 3** and utilizes the following core technology stack:
1.  **GUI Framework:** `PySide6` (Qt for Python).
2.  **High-Speed Plotting:** `pyqtgraph` (hardware-accelerated plotting).
3.  **USB Communication:** The official Cypress `.NET` driver (`CyUSB.dll`) bridged to Python via the `pythonnet` (`clr`) package. This avoids issues with generic libusb/pyusb drivers on Windows.

## 1. Threading & Data Flow Architecture

The architecture separates the GUI rendering, USB data fetching, and hardware recovery into dedicated threads to ensure the application remains responsive.

### 1.1 USB Worker Thread (`usb_worker_thread`)
To prevent the application from hanging on stalled USB transactions, high-speed data acquisition is handled by a dedicated background thread.
*   When "Continuous Read" is enabled, this thread pulls chunks of data (typically 8192 bytes for 4096 samples × 2 bytes/sample) from Endpoints `0x81` and `0x82` via `ep.XferData()`.
*   The raw data is demultiplexed (e.g., separating the 16-bit word into `Ch1` [lower 8-bits] and `Ch2` [upper 8-bits]) and safely appended to thread-safe `collections.deque` history queues using a threading lock.

### 1.2 The Main GUI Loop (`QTimer`)
The application uses a Qt `QTimer` (`background_task_tick`) running every 50ms on the main thread to update the UI.
*   During each tick, it retrieves the latest arrays from the data history queues and updates the `pyqtgraph` plots without blocking on USB transfers.
*   This ensures smooth interaction even if the FPGA stops asserting `SLRD_N`.

### 1.3 Hardware Recovery Thread
To prevent the application from hanging when the FX3 is physically disconnected or rebooted, a separate `recovery_worker` background thread is spawned. This thread:
1.  Polls the USB bus for the FX3 Bootloader PID (`0x00F3`).
2.  If found, flashes the `ConfigFpgaSlaveFifoSync.img` RAM image.
3.  Waits for re-enumeration as the Application PID (`0x00F1`).
4.  Downloads the FPGA bitstream (`top_module.bin`) via a custom Vendor Command (`0xB2`).
5.  Hands control back to the GUI thread.

## 2. Hardware Control Implementation

### 2.1 Cypress Vendor Commands (Control Transfers)
Low-speed toggles and state configurations are handled by sending USB Control Transfers (`ReqType = CyConst.REQ_VENDOR`) over Endpoint 0 directly to the FX3 CPU.
*   `CMD_LED_STATE (0xA5)`: Front Panel LEDs
*   `CMD_COUPLING_STATE (0x5A)`: AC/DC coupling relays
*   `CMD_FPGA_ENABLES (0xA6)`: Toggles FPGA subsystem enables (ADC1, ADC2, and AWG enables) based on the active endpoints checkboxes in the GUI.

### 2.2 Bulk Transfers
High-speed data uses Bulk endpoints:
*   **EP `0x81`, `0x82` (IN):** Receives demultiplexed ADC data.
*   **EP `0x03` (OUT):** Transmits AWG waveform data (e.g., sine/cosine tables) down to the DAC908.

### 2.3 Pending Prototype 2 Upgrades
Based on the Prototype 2 hardware and FPGA specification, the host software will need the following expansions:
1.  **Hardware FSM Configuration (EP 0x04):** A new bulk OUT endpoint (`0x04`) needs to be bound in the `ep_dict`. The GUI will need to construct and send 16-bit control frames to this endpoint to set the PGA gains, Scope Offsets, and Sync Module routing.
