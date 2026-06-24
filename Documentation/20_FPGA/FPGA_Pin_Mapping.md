# FPGA Pin Mapping

This document holds the physical pin assignments for the Spartan-7 FPGA, particularly its connections to the CY-FX3 bridge and other peripherals.

## FX3 to FPGA Interface

### Control Pins (Enables & Flags)

| Function | FX3 Pin Name / GPIO | FPGA Pin Name | FPGA Pin Num | Description |
| :--- | :--- | :--- | :--- | :--- |
| `PCLK` | `J6` / `GPIO[16]` | `PCLK` | `A10` | Slave FIFO Clock |
| `SLCS_N` | `K8` / `GPIO[17]` | `CTL[0]` | `E2` | Slave Chip Select (Active Low) |
| `SLWR_N` | `K7` / `GPIO[18]` | `CTL[1]` | `E4` | Slave Write Enable (Active Low) |
| `SLOE_N` | `J7` / `GPIO[19]` | `CTL[2]` | `F1` | Slave Output Enable (Active Low) |
| `SLRD_N` | `H7` / `GPIO[20]` | `CTL[3]` | `C3` | Slave Read Enable (Active Low) |
| `FLAG_A` | `G7` / `GPIO[21]` | `CTL[4]` | `C1` | Current Thread DMA Ready |
| `ADC1_EN` | `G6` / `GPIO[22]` | `CTL[5]` | `F2` | **Active Low Enable for ADC1 / Endpoint 0x81** |
| `ADC2_EN` | `K6` / `GPIO[23]` | `CTL[6]` | `G1` | **Active Low Enable for ADC2 / Endpoint 0x82** |
| `PKTEND_N` | `H8` / `GPIO[24]` | `CTL[7]` | `C4` | Packet End (Active Low) |
| `AWG_EN` | `G5` / `GPIO[25]` | `CTL[8]` | `J1` | **Active Low Enable for AWG / Endpoint 0x03** |
| `A1` | `J5` / `GPIO[28]` | `CTL[11]` | `F3` | Thread Address 1 |
| `A0` | `H5` / `GPIO[29]` | `CTL[12]` | `J2` | Thread Address 0 |

### Data Pins

| FX3 Pin Name | GPIO Num | FPGA Pin Num |
| :--- | :--- | :--- |
| `DQ0` | `GPIO[0]` | `A3` |
| `DQ1` | `GPIO[1]` | `A2` |
| `DQ2` | `GPIO[2]` | `C11` |
| `DQ3` | `GPIO[3]` | `B2` |
| `DQ4` | `GPIO[4]` | `D1` |
| `DQ5` | `GPIO[5]` | `B1` |
| `DQ6` | `GPIO[6]` | `B3` |
| `DQ7` | `GPIO[7]` | `B5` |
| `DQ8` | `GPIO[8]` | `D2` |
| `DQ9` | `GPIO[9]` | `D3` |
| `DQ10` | `GPIO[10]` | `A4` |
| `DQ11` | `GPIO[11]` | `C5` |
| `DQ12` | `GPIO[12]` | `D4` |
| `DQ13` | `GPIO[13]` | `A5` |
| `DQ14` | `GPIO[14]` | `B6` |
| `DQ15` | `GPIO[15]` | `C10` |
