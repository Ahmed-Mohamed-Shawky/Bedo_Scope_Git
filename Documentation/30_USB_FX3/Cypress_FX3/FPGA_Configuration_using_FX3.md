
For more details about [[FX3 System-Level Application]]

# FX3 -> FPGA
> ([[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=1&selection=287,20,288,69&color=yellow|p.1]])
> FX3 can configure the Xilinx FPGA in two modes: Slave Parallel (SelectMAP) and Slave Serial.
> we are using Slave Serial Mode
## Xilinx Slave Serial Configuration Interface [Pin Mapping](CY-FX3_to_FPGA_Pin_Mapping)
![[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=2&rect=81,163,568,365&color=yellow|FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en, p.2]]

# Note
> [!PDF|note] [[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=2&selection=184,0,190,1&color=note|FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en, p.2]]
> PROGRAM_B, INIT_B, and DONE are open-drain signals.

### Xilinx Slave Serial Configuration Pin Description
![[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=3&rect=86,526,565,672&color=note|FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en, p.3]]

### Xilinx Slave Serial Configuration Clocking Sequence
![[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=3&rect=77,338,535,481&color=note|FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en, p.3]]

> ([[FPGA -Configuration-over-usb-using-usb-fx3-applicationnotes-en.pdf#page=3&selection=167,0,185,35&color=yellow|p.3]])
> FX3 starts the configuration by pulsing PROGRAM_B and monitoring the INIT_B pin. When the INIT_B pin goes HIGH, the FPGA is ready to receive data. The FX3 then starts supplying data and clock signals until either the DONE pin goes HIGH, indicating a successful configuration, or until the INIT_B pin goes LOW, indicating a configuration error.
