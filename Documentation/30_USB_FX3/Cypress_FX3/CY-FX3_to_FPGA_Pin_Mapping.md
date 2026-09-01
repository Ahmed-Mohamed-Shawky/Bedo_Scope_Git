GPI## *FPGA Configuration Pin Mapping

| CY-FX3 Pin Num | CY-FX3 Pin Name | GPIO Num   | FPGA Pin Name | FPGA Pin Num | Schematic Track Name |
| :------------- | :-------------- | :--------- | :------------ | :----------- | :------------------- |
| `D1`           | `I2S_CLK`       | `GPIO[50]` | `DONE_0`      | `P9`         | `SPI_50`             |
| `D3`           | `I2S_WS`        | `GPIO[52]` | `INIT_B_0`    | `P8`         | `SPI_52`             |
| `D4`           | `UART_RTS`      | `GPIO[53]` | `CCLK_0`      | `A8`         | `SPI_53`             |
| `C1`           | `UART_CTS`      | `GPIO[54]` | `PROGRAM_B_0` | `L7`         | `SPI_54`             |
| `D5`           | `UART_TX`       | `GPIO[56]` | `DIN_14`      | `B12`        | `SPI_56`             |

## *FX3 -> FPGA FIFO Pin Mapping

#### *FIFO-Control Pins Mappin

| CY-FX3 Pin Num | CY-FX3 Slave FIFO Interface | GPIO Num   | FPGA Pin Name | FPGA Pin Num | Schematic Track Name |
| :------------- | :-------------------------- | :--------- | :------------ | :----------- | :------------------- |
| `J6`           | `CLK` , `PCLK`              | `GPIO[16]` |               | `A10`        | `PCLK`               |
| `K8`           | `SLCS#` , `CTL[0]`          | `GPIO[17]` |               | `E2`         | `CTL[0]`             |
| `K7`           | `SLWR#` , `CTL[1]`          | `GPIO[18]` |               | `E4`         | `CTL[1]`             |
| `J7`           | `SLOE#` , `CTL[2]`          | `GPIO[19]` |               | `F1`         | `CTL[2]`             |
| `H7`           | `SLRD#` , `CTL[3]`          | `GPIO[20]` |               | `C3`         | `CTL[3]`             |
| `G7`           | `Flag_A` , `CTL[4]`         | `GPIO[21]` |               | `C1`         | `CTL[4]`             |
| `G6`           | `Flag_B` , `CTL[5]`         | `GPIO[22]` |               | `F2`         | `CTL[5]`             |
| `K6`           | `Flag_C#` , `CTL[6]`        | `GPIO[23]` |               | `G1`         | `CTL[6]`             |
| `H8`           | `PKTEND#` , `CTL[7]`        | `GPIO[24]` |               | `C4`         | `CTL[7]`             |
| `G5`           | `Flag_D` , `CTL[8]`         | `GPIO[25]` |               | `J1`         | `CTL[8]`             |
| `J5`           | `A1`  , `CTL[11]`           | `GPIO[28]` |               | `F3`         | `CTL[11]`            |
| `H5`           | `A0`  , `CTL[12]`           | `GPIO[29]` |               | `J2`         | `CTL[12]`            |
#### *FIFO-Data Pins Mappin

| CY-FX3 Pin Num | CY-FX3 Pin Name | GPIO Num   | FPGA Pin Name | FPGA Pin Num | Schematic Track Name |
| :------------- | :-------------- | :--------- | :------------ | :----------- | :------------------- |
| `F10`          | `DQ0`           | `GPIO[0]`  |               | `A3`         | `DQ0`                |
| `F9`           | `DQ1`           | `GPIO[1]`  |               | `A2`         | `DQ1`                |
| `F7`           | `DQ2`           | `GPIO[2]`  |               | `C11`        | `DQ2`                |
| `G10`          | `DQ3`           | `GPIO[3]`  |               | `B2`         | `DQ3`                |
| `G9`           | `DQ4`           | `GPIO[4]`  |               | `D1`         | `DQ4`                |
| `F8`           | `DQ5`           | `GPIO[5]`  |               | `B1`         | `DQ5`                |
| `H10`          | `DQ6`           | `GPIO[6]`  |               | `B3`         | `DQ6`                |
| `H9`           | `DQ7`           | `GPIO[7]`  |               | `B5`         | `DQ7`                |
| `J10`          | `DQ8`           | `GPIO[8]`  |               | `D2`         | `DQ8`                |
| `J9`           | `DQ9`           | `GPIO[9]`  |               | `D3`         | `DQ9`                |
| `K11`          | `DQ10`          | `GPIO[10]` |               | `A4`         | `DQ10`               |
| `L10`          | `DQ11`          | `GPIO[11]` |               | `C5`         | `DQ11`               |
| `K10`          | `DQ12`          | `GPIO[12]` |               | `D4`         | `DQ12`               |
| `K9`           | `DQ13`          | `GPIO[13]` |               | `A5`         | `DQ13`               |
| `J8`           | `DQ14`          | `GPIO[14]` |               | `B6`         | `DQ14`               |
| `G8`           | `DQ15`          | `GPIO[15]` |               | `C10`        | `DQ15`               |
## *FX3 -> STATE LED Pins Mappin

| CY-FX3 Pin Num | CY-FX3 Pin Name | GPIO Num   | Schematic Track Name |
| :------------- | :-------------- | :--------- | :------------------- |
| `K2`           | `DQ16`          | `GPIO[33]` | `LED1`               |
| `K1`           | `DQ18`          | `GPIO[35]` | `LED2`               |
| `H2`           | `DQ22`          | `GPIO[39]` | `LED3`               |
| `G2`           | `DQ25`          | `GPIO[42]` | `LED4`               |
## * AC-DC Coupling Pins Mappin

| CY-FX3 Pin Num | CY-FX3 Pin Name | GPIO Num   | Schematic Track Name |
| :------------- | :-------------- | :--------- | :------------------- |
| `J1`           | `DQ21`          | `GPIO[38]` | `SELECTOR_DC_AC1`    |
| `J2`           | `DQ19`          | `GPIO[36]` | `SELECTOR_DC_AC2`    |
| `J3`           | `DQ20`          | `GPIO[37]` | `SELECTOR_DC_AC3`    |
| `J4`           | `DQ17`          | `GPIO[34]` | `SELECTOR_DC_AC4`    |

## FX3 ->*Power Control Pins Mappin

| CY-FX3 Pin Num | CY-FX3 Pin Name | GPIO Num   | Schematic Track Name | Pin Function                |
| :------------- | :-------------- | :--------- | :------------------- | --------------------------- |
| `E1`           | `DQ29`          | `GPIO[47]` | `FE_PG`              | 5v Power Good Flag ->FX3    |
| `E4`           | `DQ31`          | `GPIO[49]` | `FE_EN`              | 5v Power Enable <- FX3      |
| `C4`           | `I2S_MCLK`      | `GPIO[57]` | `ACQ_EN`             | 3.3v ACQ Power Enable <-FX3 |


