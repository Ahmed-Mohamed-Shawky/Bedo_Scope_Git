## Clock Definition (Assume 100MHz input)
#create_clock -period 10.000 -name sys_clk [get_ports sys_clk_p]

set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

#set_property -dict { PACKAGE_PIN H11    IOSTANDARD SSTL135 } [get_ports { sys_clk_p }]; #IO_L12P_T1_MRCC_34 Sch=ddr3_clk[200]
set_property -dict { PACKAGE_PIN H11    IOSTANDARD LVCMOS33 } [get_ports { sys_clk_p }]; #IO_L12P_T1_MRCC_34 Sch=ddr3_clk[200]
create_clock -add -name sys_clk -period 10.000 -waveform {0 5.000}  [get_ports { sys_clk_p }];

## IO Standards - Update "LVCMOS33" to match your FX3 VIO voltage
set_property IOSTANDARD LVCMOS33 [get_ports {fx3_fdata[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports {fx3_faddr[*]}]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_pclk]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_slcs_n]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_sloe_n]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_slrd_n]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_slwr_n]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_pktend_n]
set_property IOSTANDARD LVCMOS33 [get_ports fx3_flagA]
#set_property IOSTANDARD LVCMOS33 [get_ports fx3_flag_empty_n]
# ... set for all other FX3 ports ...

## FX3 Pins
set_property PACKAGE_PIN A2  [get_ports {fx3_fdata[0]}]
set_property PACKAGE_PIN A3  [get_ports {fx3_fdata[1]}]
set_property PACKAGE_PIN A4  [get_ports {fx3_fdata[2]}]
set_property PACKAGE_PIN A5  [get_ports {fx3_fdata[3]}]
set_property PACKAGE_PIN A12 [get_ports {fx3_fdata[4]}]
set_property PACKAGE_PIN A13 [get_ports {fx3_fdata[5]}]
set_property PACKAGE_PIN B1  [get_ports {fx3_fdata[6]}]
set_property PACKAGE_PIN B2  [get_ports {fx3_fdata[7]}]

set_property PACKAGE_PIN C10 [get_ports {fx3_fdata[8]}]
set_property PACKAGE_PIN C11 [get_ports {fx3_fdata[9]}]
set_property PACKAGE_PIN C12 [get_ports {fx3_fdata[10]}]
set_property PACKAGE_PIN C14 [get_ports {fx3_fdata[11]}]
set_property PACKAGE_PIN D1  [get_ports {fx3_fdata[12]}]
set_property PACKAGE_PIN D2  [get_ports {fx3_fdata[13]}]
set_property PACKAGE_PIN D3  [get_ports {fx3_fdata[14]}]
set_property PACKAGE_PIN D4  [get_ports {fx3_fdata[15]}]

set_property PACKAGE_PIN C4 [get_ports {fx3_faddr[0]}]
set_property PACKAGE_PIN C3 [get_ports {fx3_faddr[1]}]

set_property PACKAGE_PIN A10 [get_ports fx3_pclk]
set_property PACKAGE_PIN F3  [get_ports fx3_slcs_n]
set_property PACKAGE_PIN F2  [get_ports fx3_sloe_n]
set_property PACKAGE_PIN D13 [get_ports fx3_slwr_n]
set_property PACKAGE_PIN D12 [get_ports fx3_slrd_n]
set_property PACKAGE_PIN B11 [get_ports fx3_pktend_n]
set_property PACKAGE_PIN B5  [get_ports fx3_flagA]
#set_property PACKAGE_PIN B13 [get_ports fx3_flag_empty_n]


## Timing Constraints (Output delay relative to PCLK)
# FX3 setup time is typically 2ns. We tell Vivado to ensure data is ready.
set_output_delay -clock [get_clocks sys_clk] -max 2.000 [get_ports {fx3_fdata[*] fx3_slwr_n}]
set_output_delay -clock [get_clocks sys_clk] -min 0.000 [get_ports {fx3_fdata[*] fx3_slwr_n}]


### ADC_B Input
#set_property -dict { PACKAGE_PIN F11   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_Clk }]; #IO_L8N_T1_D12_14 Sch= ENCB1_1


## ---------------------  SPI 12-Bit DAC ---------------------

set_property -dict { PACKAGE_PIN J4    IOSTANDARD LVCMOS33 } [get_ports { dac_sdi  }]; #IO_L17P_T2_34             Sch= SDI_DAC1     
set_property -dict { PACKAGE_PIN J11   IOSTANDARD LVCMOS33 } [get_ports { dac_sck  }]; #IO_L17P_T2_D30_14         Sch= SCK_DAC1     
set_property -dict { PACKAGE_PIN C5    IOSTANDARD LVCMOS33 } [get_ports { dac_cs_n }]; #IO_L6P_T0_34              Sch= CS_DAC1 

## --------------------- ADC CH_A & CH_B ---------------------

# ------------- CH_A Pin Connection -------------
set_property IOSTANDARD LVCMOS33 [get_ports ADC_A_Clk]
set_property PACKAGE_PIN F4 [get_ports ADC_A_Clk]
set_property DRIVE 12 [get_ports ADC_A_Clk]
set_property SLEW SLOW [get_ports ADC_A_Clk]

create_generated_clock -name adc_A_forward_clk \
                       -source [get_ports sys_clk_p] \
                       -divide_by 20 \
                       [get_ports ADC_A_Clk]

set_property -dict { PACKAGE_PIN P13   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[0] }]; #IO_L2P_T0_D02_14          Sch= D0B_1     ///////
set_property -dict { PACKAGE_PIN P12   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[1] }]; #IO_L7N_T1_D10_14          Sch= D1B_1     
set_property -dict { PACKAGE_PIN P11   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[2] }]; #IO_L10N_T1_D15_14         Sch= D2B_1     
set_property -dict { PACKAGE_PIN P10   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[3] }]; #IO_L9N_T1_DQS_34          Sch= D3B_1     
set_property -dict { PACKAGE_PIN P5    IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[4] }]; #IO_L14N_T2_SRCC_34        Sch= D4B_1     
set_property -dict { PACKAGE_PIN P4    IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[5] }]; #IO_L14P_T2_SRCC_34        Sch= D5B_1     
set_property -dict { PACKAGE_PIN P3    IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[6] }]; #IO_L13N_T2_MRCC_34        Sch= D6B_1     
set_property -dict { PACKAGE_PIN P2    IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[7] }]; #IO_L13P_T2_MRCC_34        Sch= D7B_MSB1_1


# ------------- CH_B Pin Connection -------------
set_property IOSTANDARD LVCMOS33 [get_ports ADC_B_Clk]
set_property PACKAGE_PIN F11 [get_ports ADC_B_Clk]
set_property DRIVE 12 [get_ports ADC_B_Clk]
set_property SLEW SLOW [get_ports ADC_B_Clk]

create_generated_clock -name adc_B_forward_clk \
                       -source [get_ports sys_clk_p] \
                       -divide_by 20 \
                       [get_ports ADC_B_Clk]

set_property -dict { PACKAGE_PIN D10   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[0] }]; #IO_L2P_T0_D02_14          Sch= D0B_1     ///////
set_property -dict { PACKAGE_PIN E12   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[1] }]; #IO_L7N_T1_D10_14          Sch= D1B_1     
set_property -dict { PACKAGE_PIN E13   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[2] }]; #IO_L10N_T1_D15_14         Sch= D2B_1     
set_property -dict { PACKAGE_PIN F1    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[3] }]; #IO_L9N_T1_DQS_34          Sch= D3B_1     
set_property -dict { PACKAGE_PIN H1    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[4] }]; #IO_L14N_T2_SRCC_34        Sch= D4B_1     
set_property -dict { PACKAGE_PIN H2    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[5] }]; #IO_L14P_T2_SRCC_34        Sch= D5B_1     
set_property -dict { PACKAGE_PIN H3    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[6] }]; #IO_L13N_T2_MRCC_34        Sch= D6B_1     
set_property -dict { PACKAGE_PIN H4    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[7] }]; #IO_L13P_T2_MRCC_34        Sch= D7B_MSB1_1



### This file is a general .xdc for the Arty S7-50 Rev. E
### To use it in a project:
### - uncomment the lines corresponding to used pins
### - rename the used ports (in each line, after get_ports) according to the top level signal names in the project

### Clock Signals
##set_property -dict { PACKAGE_PIN F14   IOSTANDARD LVCMOS33 } [get_ports { CLK12MHZ }]; #IO_L13P_T2_MRCC_15 Sch=uclk
##create_clock -add -name sys_clk_pin -period 83.333 -waveform {0 41.667} [get_ports { CLK12MHZ }];
##set_property -dict { PACKAGE_PIN R2    IOSTANDARD SSTL135 } [get_ports { clk }]; #IO_L12P_T1_MRCC_34 Sch=ddr3_clk[200]
##create_clock -add -name sys_clk_pin -period 10.000 -waveform {0 5.000}  [get_ports { clk }];
#set_property -dict { PACKAGE_PIN H11    IOSTANDARD SSTL135 } [get_ports { clk }]; #IO_L12P_T1_MRCC_34 Sch=ddr3_clk[200]
#create_clock -add -name sys_clk_pin -period 10.000 -waveform {0 5.000}  [get_ports { clk }];

### ---------------------------- Relays ------------------------------
### Channel 1
set_property -dict { PACKAGE_PIN H14  IOSTANDARD LVCMOS33 } [get_ports { Relay1 }]; #IO_L14N_T2_SRCC_14  Sch= Relay1_1
set_property -dict { PACKAGE_PIN J1   IOSTANDARD LVCMOS33 } [get_ports { Relay2 }]; #IO_L15N_T1_DQS_34   Sch= Relay2_1

### Channel 2
set_property -dict { PACKAGE_PIN J3   IOSTANDARD LVCMOS33 } [get_ports { Relay3 }]; #IO_L17N_T2_34       Sch= Relay3_1
set_property -dict { PACKAGE_PIN J2   IOSTANDARD LVCMOS33 } [get_ports { Relay4 }]; #IO_L15P_T2_DQS_34   Sch= Relay4_1

### Select Channel
##set_property -dict { PACKAGE_PIN H12  IOSTANDARD LVCMOS33 } [get_ports { Relay5 }]; #IO_L13N_T2_MRCC_14  Sch= Relay5_1

### ---------------------------- Muxs ------------------------------
### Channel 1
set_property -dict { PACKAGE_PIN N4   IOSTANDARD LVCMOS33 } [get_ports { Mux_1_S0 }];   #IO_L24N_T3_34              Sch= Mux_1_S0_1
set_property -dict { PACKAGE_PIN N10  IOSTANDARD LVCMOS33 } [get_ports { Mux_1_S1 }];   #IO_L23P_T3_D19_14          Sch= Mux_1_S1_1
set_property -dict { PACKAGE_PIN N11  IOSTANDARD LVCMOS33 } [get_ports { Mux_1_1_S0 }]; #IO_L23N_T3_D18_14          Sch= Mux_1_1_S0_1
set_property -dict { PACKAGE_PIN N14  IOSTANDARD LVCMOS33 } [get_ports { Mux_1_1_S1 }]; #IO_L21P_T3_DQS_14          Sch= Mux_1_1_S1_1

###Channel 2
set_property -dict { PACKAGE_PIN N1   IOSTANDARD LVCMOS33 } [get_ports { Mux_2_S0 }];   #IO_L20N_T3_34               Sch= Mux_2_S0_1
set_property -dict { PACKAGE_PIN M14  IOSTANDARD LVCMOS33 } [get_ports { Mux_2_S1 }];   #IO_L21N_T3_DQS_D22_14       Sch= Mux_2_S1_1
set_property -dict { PACKAGE_PIN M13  IOSTANDARD LVCMOS33 } [get_ports { Mux_2_1_S0 }]; #IO_L15P_T2_DQS_RDWR_B_14    Sch= Mux_2_1_S0_1
set_property -dict { PACKAGE_PIN M12  IOSTANDARD LVCMOS33 } [get_ports { Mux_2_1_S1 }]; #IO_L20N_T3_D23_14           Sch= Mux_2_1_S1_1

### -------------------------- ADC to FPGA ----------------------------

### ADC Mode Selection
#set_property -dict { PACKAGE_PIN H13   IOSTANDARD LVCMOS33 } [get_ports { ADC_Mode }]; #IO_L14P_T2_SRCC_14 Sch= ADC_S2

### ADC_A Input
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_Clk[0] }]; #IO_L8P_T1_D11_14 Sch= ENCA1_1

##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[0] }]; #IO_L22N_T3_D20_14 Sch= D0A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[1] }]; #IO_L22P_T3_D21_14 Sch= D1A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[2] }]; #IO_L24N_T3_D16_14 Sch= D2A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[3] }]; #IO_L24P_T3_D17_14 Sch= D3A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[4] }]; #IO_L24P_T3_34     Sch= D4A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[5] }]; #IO_L21P_T3_DQS_34 Sch= D5A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[6] }]; #IO_L21N_T3_DQS_34 Sch= D6A_1
##set_property -dict { PACKAGE_PIN pinx0(ex H14)   IOSTANDARD LVCMOS33 } [get_ports { ADC_A_In[7] }]; #IO_L20P_T3_34     Sch= D7A_MSB1_1


##create_generated_clock -name adc_forward_clk \
##                       -source [get_pins u_pll/clk_out1] \
##                       [get_ports ADC_ENCODE_PIN]
                       
### Define the Generated Clock
### We use -filter to find the clock pin automatically inside your u_pll instance
## 1. First, find the very first clock entry (the crystal)
## Ensure this name 'clk' matches your top-level port name
##create_clock -period 10.000 -name sys_clk_pin [get_ports clk]

## 2. Define the Forwarded Clock using the crystal pin as the source
## This tells Vivado: "This clock comes from the PLL, which is fed by 'clk'"
#create_generated_clock -name adc_forward_clk \
#                       -source [get_ports clk] \
#                       -divide_by 1 \
#                       [get_ports ADC_B_Clk]
                       
##ADC_B_Clk_OBUF_inst/O                       

## 2. Define Input Delays (Based on AD9288 Datasheet)
## Assuming 2ns setup and 1ns hold required by FPGA, 
## and the ADC provides data roughly in the middle.
#set_input_delay -clock adc_forward_clk -max 3.0 [get_ports {ADC_B_In[*]}]
#set_input_delay -clock adc_forward_clk -min 0.5 [get_ports {ADC_B_In[*]}]

#set_property -dict { PACKAGE_PIN C11   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[0] }]; #IO_L2P_T0_D02_14          Sch= D0B_1
#set_property -dict { PACKAGE_PIN E12   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[1] }]; #IO_L7N_T1_D10_14          Sch= D1B_1
#set_property -dict { PACKAGE_PIN E13   IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[2] }]; #IO_L10N_T1_D15_14         Sch= D2B_1
#set_property -dict { PACKAGE_PIN F1    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[3] }]; #IO_L9N_T1_DQS_34          Sch= D3B_1
#set_property -dict { PACKAGE_PIN H1    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[4] }]; #IO_L14N_T2_SRCC_34        Sch= D4B_1
#set_property -dict { PACKAGE_PIN H2    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[5] }]; #IO_L14P_T2_SRCC_34        Sch= D5B_1
#set_property -dict { PACKAGE_PIN H3    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[6] }]; #IO_L13N_T2_MRCC_34        Sch= D6B_1
#set_property -dict { PACKAGE_PIN H4    IOSTANDARD LVCMOS33 } [get_ports { ADC_B_In[7] }]; #IO_L13P_T2_MRCC_34        Sch= D7B_MSB1_1

### ------------------------- FPGA to CY_FX3 --------------------------
#set_property -dict { PACKAGE_PIN B11   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[0] }]; #IO_L1P_T0_D00_MOSI_14 Sch= MM_FD0
#set_property -dict { PACKAGE_PIN B12   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[1] }]; #IO_L1N_T0_D01_DIN_14  Sch= MM_FD1
#set_property -dict { PACKAGE_PIN D10   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[2] }]; #IO_L2P_T0_D02_14      Sch= MM_FD2
#set_property -dict { PACKAGE_PIN C10   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[3] }]; #IO_L2N_T0_D03_14      Sch= MM_FD3
#set_property -dict { PACKAGE_PIN A12   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[4] }]; #IO_L4N_T0_D04_14      Sch= MM_FD4
#set_property -dict { PACKAGE_PIN A13   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[5] }]; #IO_L4N_T0_D05_14      Sch= MM_FD5
#set_property -dict { PACKAGE_PIN B13   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[6] }]; #IO_L5P_T0_D06_14      Sch= MM_FD6
#set_property -dict { PACKAGE_PIN B14   IOSTANDARD LVCMOS33 } [get_ports { FPGA_FX3_Out[7] }]; #IO_L5N_T0_D07_14      Sch= MM_FD7












#set_property -dict { PACKAGE_PIN A2   IOSTANDARD LVCMOS33 } [get_ports { rst_n }]; #IO_L3N_T0_DQS_34


### Configuration options, can be used for all designs
#set_property BITSTREAM.CONFIG.CONFIGRATE 50 [current_design]
#set_property CONFIG_VOLTAGE 3.3 [current_design]
#set_property CFGBVS VCCO [current_design]
#set_property BITSTREAM.CONFIG.SPI_BUSWIDTH 4 [current_design]
#set_property CONFIG_MODE SPIx4 [current_design]

### SW3 is assigned to a pin M5 in the 1.35v bank. This pin can also be used as
### the VREF for BANK 34. To ensure that SW3 does not define the reference voltage
### and to be able to use this pin as an ordinary I/O the following property must
### be set to enable an internal VREF for BANK 34. Since a 1.35v supply is being
### used the internal reference is set to half that value (i.e. 0.675v). Note that
### this property must be set even if SW3 is not used in the design.
#set_property INTERNAL_VREF 0.675 [get_iobanks 34]
