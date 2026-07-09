# USB Command Protocol

This document outlines the communication protocol used between the Host and the BEDO-Scope hardware (FX3/FPGA). It describes the standard USB Vendor Commands and the custom 16-bit hardware command protocol.

## 1. Standard USB Vendor Commands

These commands are sent via standard USB Control Transfers (typically over Endpoint 0). They are used for high-level system control and state toggling.

| Hex Code | Command Name / Purpose | Description |
| :--- | :--- | :--- |
| **`0xA5`** | **LED Status Control** | Turns the channel status LEDs on and off based on the channel activation state. Used to visually show the current channel status on the board LEDs. |
| **`0x5A`** | **AC/DC Coupling Control** | Enables or disables the AC-DC coupling relays for each channel. Used to switch the input coupling mode. |
| **`0xA6`** | **Endpoint Enable/Disable** | Sends an enable or disable control signal to the FPGA. This activates or deactivates the endpoint logic within the FPGA for data streaming (e.g., ADC/AWG endpoints). |

---

## 2. 16-Bit Hardware Commands (Endpoint 0x04)

These commands are sent directly to the FPGA through a dedicated command endpoint (**Endpoint `0x04`**). 
Each command is strictly **16 bits** long, structured as follows:

*   **Bits [15:12] (4 bits)**: Command Function / Opcode. This determines the action to be taken (allows up to 16 distinct opcodes).
*   **Bits [11:0] (12 bits)**: Data Payload. The contents of these bits depend on the specific opcode used.

### Command Structure Visualization

#### Type A: Fine Offset & Configuration (Opcodes `0x0` - `0x3`)
```wavedrom
{ "reg": [
  { "name": "I2C Fine Offset Value", "bits": 8, "type": 4 },
  { "name": "Res.", "bits": 2, "type": 2 },
  { "name": "Atten.", "bits": 1, "type": 6 },
  { "name": "Imp.", "bits": 1, "type": 3 },
  { "name": "Opcode", "bits": 4, "type": 5 }
], "config": {"bits": 16, "lanes": 1} }
```
### Type A Opcode Map

#### **`0000` (0x0) — CH1 Configuration & Fine Offset**
Sets the input impedance, attenuation, and fine offset control for **Channel 1**.
*   **Bit [11]**: Impedance Control (`0` = High Impedance, `1` = Low Impedance 50Ω)
*   **Bit [10]**: Attenuator (`0` = 50x Attenuation, `1` = 1x Unity Gain / No Attenuation)
*   **Bits [9:8]**: Reserved (N/A)
*   **Bits [7:0]**: 8-bit I2C fine offset digital potentiometer value

#### **`0001` (0x1) — CH2 Configuration & Fine Offset**
Sets the input impedance, attenuation, and fine offset control for **Channel 2**.
*   **Bit [11]**: Impedance Control (`0` = High Impedance, `1` = Low Impedance 50Ω)
*   **Bit [10]**: Attenuator (`0` = 50x Attenuation, `1` = 1x Unity Gain / No Attenuation)
*   **Bits [9:8]**: Reserved (N/A)
*   **Bits [7:0]**: 8-bit I2C fine offset digital potentiometer value

#### **`0010` (0x2) — CH3 Configuration & Fine Offset**
Sets the input impedance, attenuation, and fine offset control for **Channel 3**.
*   **Bit [11]**: Impedance Control (`0` = High Impedance, `1` = Low Impedance 50Ω)
*   **Bit [10]**: Attenuator (`0` = 50x Attenuation, `1` = 1x Unity Gain / No Attenuation)
*   **Bits [9:8]**: Reserved (N/A)
*   **Bits [7:0]**: 8-bit I2C fine offset digital potentiometer value

#### **`0011` (0x3) — CH4 Configuration & Fine Offset**
Sets the input impedance, attenuation, and fine offset control for **Channel 4**.
*   **Bit [11]**: Impedance Control (`0` = High Impedance, `1` = Low Impedance 50Ω)
*   **Bit [10]**: Attenuator (`0` = 50x Attenuation, `1` = 1x Unity Gain / No Attenuation)
*   **Bits [9:8]**: Reserved (N/A)
*   **Bits [7:0]**: 8-bit I2C fine offset digital potentiometer value

#### Type B: Coarse Offset (Opcodes `0x4` - `0x8`)
```wavedrom
{ "reg": [
  { "name": "12-bit Coarse Offset DAC Value", "bits": 12, "type": 4 },
  { "name": "Opcode", "bits": 4, "type": 5 }
], "config": {"bits": 16, "lanes": 1} }
```
### Type A Opcode Map
#### **`0100` (0x4) — CH1 Coarse Offset**
Sets the coarse offset control for **Channel 1**.
*   **Bits [11:0]**: 12-bit I2C coarse offset DAC value

#### **`0101` (0x5) — CH2 Coarse Offset**
Sets the coarse offset control for **Channel 2**.
*   **Bits [11:0]**: 12-bit I2C coarse offset DAC value

#### **`0110` (0x6) — CH3 Coarse Offset**
Sets the coarse offset control for **Channel 3**.
*   **Bits [11:0]**: 12-bit I2C coarse offset DAC value

#### **`0111` (0x7) — CH4 Coarse Offset**
Sets the coarse offset control for **Channel 4**.
*   **Bits [11:0]**: 12-bit I2C coarse offset DAC value

#### **`1000` (0x8) — AWG Coarse Offset**
Sets the coarse offset control for the **Arbitrary Waveform Generator (AWG)**.
*   **Bits [11:0]**: 12-bit I2C coarse offset DAC value

#### **`1001` to `1111` (0x9 - 0xF) — Reserved**
*   **Function**: Reserved for future designs or additional command expansions.
*   **Data [11:0]**: N/A
