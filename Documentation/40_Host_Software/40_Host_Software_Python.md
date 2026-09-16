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
*   **EP `0x03` (OUT):** Transmits AWG waveform data (e.g., sine/cosine tables) down to the DAC908 / BRAM loopback.

## 3. Oscilloscope Display & Measurement Subsystem

### 3.1 Timebase & Horizontal Scaling (Time / Div)
* **Sampling Rate:** Physical ADC clock operates at 50 MHz ($T_s = 20\,\text{ns}$). The 4096-sample buffer represents an $81.92\,\mu\text{s}$ time window.
* **DAC Rate:** The DAC output buffer preview also runs at 50 MSPS ($81.92\,\mu\text{s}$ buffer), matching the FPGA BRAM loopback transfer rate.
* **Time / Div Selector:** An 8-position dropdown menu providing standard 10-division oscilloscope scales:
  - `50 ns / div` (500 ns window)
  - `100 ns / div` (1.0 µs window)
  - `200 ns / div` (2.0 µs window)
  - `500 ns / div` (5.0 µs window)
  - `1 µs / div` (10.0 µs window)
  - `2 µs / div` (20.0 µs window)
  - `5 µs / div` (50.0 µs window)
  - `8.192 µs / div` (Full 81.92 µs buffer)
* **Horizontal Pan Slider:** Enables scrolling the visible time window along the buffer when zoomed in.
* **Reset / Fit All:** Snaps the viewport back to the complete $81.92\,\mu\text{s}$ capture.

### 3.2 Live Frequency Measurement (Auto Mode)
* Implements a sub-sample zero-crossing algorithm with hysteresis:
  $$\Delta t_{\text{cross}} = t_i + \frac{V_{\text{mid}} - y_i}{y_{i+1} - y_i} \cdot \Delta t$$
* Continuously calculates and displays live frequencies for all 4 channels (`CH1` to `CH4`) above the ADC plot.
* Automatically filters noise and low-amplitude signals ($V_{\text{pp}} < 8$ LSBs) and marks disabled channels as `---`.

### 3.3 Oscilloscope Rollers (Manual Time Cursors)
* **Interactive Cursors:** Two draggable vertical lines (`R1` yellow, `R2` cyan) on the ADC plot.
* **Delta Measurement Readout:** Real-time calculation of:
  $$\Delta t = |t_2 - t_1| \quad\text{and}\quad f_{\text{roller}} = \frac{1}{\Delta t}$$
* Displayed dynamically in a high-contrast measurement readout bar.

### 3.4 AWG Signal Generator with Phase Difference Control
* **Arbitrary Channel Phase Shift:** Generates 16-bit packed words with user-defined phase angle ($0^\circ$ to $360^\circ$):
  - Lower 8-bit (Channel 1): $127.5 \cdot \sin(t) + 127.5$
  - Upper 8-bit (Channel 2): $127.5 \cdot \sin(t + \phi_{\text{rad}}) + 127.5$
* Controls include a slider ($0^\circ$ to $360^\circ$), double-spinbox ($0.1^\circ$ precision), and quick preset buttons (`0°`, `90°`, `180°`, `270°`).

### 3.5 Firmware & Bitstream Verification Logging
* During hardware initialization and recovery, `format_file_details()` prints full file metadata (file size, full path, and last modification timestamp) to the console to ensure precompiled and newly built binaries are explicitly tracked.

## 4. Pending Prototype 2 Upgrades
Based on the Prototype 2 hardware and FPGA specification, the host software will need the following expansions:
1.  **Hardware FSM Configuration (EP 0x04):** A new bulk OUT endpoint (`0x04`) needs to be bound in the `ep_dict`. The GUI will need to construct and send 16-bit control frames to this endpoint to set the PGA gains, Scope Offsets, and Sync Module routing.
