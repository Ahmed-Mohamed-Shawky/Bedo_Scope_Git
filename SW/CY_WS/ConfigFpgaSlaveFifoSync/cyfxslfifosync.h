/*
 ## Cypress USB 3.0 Platform header file (cyfxslfifosync.h)
 ## ===========================
 ##
 ##  Copyright Cypress Semiconductor Corporation, 2010-2011,
 ##  All Rights Reserved
 ##  UNPUBLISHED, LICENSED SOFTWARE.
 ##
 ##  CONFIDENTIAL AND PROPRIETARY INFORMATION
 ##  WHICH IS THE PROPERTY OF CYPRESS.
 ##
 ##  Use of this file is governed
 ##  by the license agreement included in the file
 ##
 ##     <install>/license/license.txt
 ##
 ##  where <install> is the Cypress software
 ##  installation root directory path.
 ##
 ## ===========================
*/


#ifndef _INCLUDED_CYFXSLFIFOASYNC_H_
#define _INCLUDED_CYFXSLFIFOASYNC_H_

#include "cyu3externcstart.h"
#include "cyu3types.h"
#include "cyu3usbconst.h"


/* --------------------------- Edited By Ahmed.Sahwky ---------------------------*/
// *********** Define GPIO Pins ***********
//Led Pins
#define Ch1_Led_pin 		33	//Ch1 Status Led GPIO[33] -> K2
#define Ch2_Led_pin 		35	//Ch2 Status Led GPIO[35] -> K1
#define Ch3_Led_pin 		39	//Ch1 Status Led GPIO[39] -> H2
#define Ch4_Led_pin 		42	//Ch2 Status Led GPIO[42] -> G2
//AC-DC Coupling pins
#define Ch1_Coupling_pin 	38	//Ch1 Status Led GPIO[38] -> J1
#define Ch2_Coupling_pin 	36	//Ch2 Status Led GPIO[36] -> J2
#define Ch3_Coupling_pin 	37	//Ch1 Status Led GPIO[37] -> J3
#define Ch4_Coupling_pin 	34	//Ch2 Status Led GPIO[34] -> J4

// Endpoint Enable pins
#define ADC1_EN_PIN         22
#define ADC2_EN_PIN         23
#define AWG_EN_PIN          25

// *********** Define Vendor Commands ***********
// Define Led Channels (wIndex)	"Channel Number"
#define	Ch1_Windex 		  1
#define	Ch2_Windex		  2
#define	Ch3_Windex		  3
#define	Ch4_Windex		  4

// Channels State Led Commands
#define VND_CMD_Chx_Ledstate		0xA5
	// Define Led states    	(wValue)
	#define Led_Off			  		0
	#define Led_On			  		1

// Channels Coupling State Commands
#define VND_CMD_Chx_AC_DC_Coupling	0x5A
	// Define Coupling states    (wValue)
	#define AC_Coupling		   		0
	#define DC_Coupling				1

// Endpoint Enable Command
#define VND_CMD_ENDPOINT_ENABLE     0xA6


/* -----------------------------------------------------------------------------*/

/* 16/32 bit GPIF Configuration select */
/* Set CY_FX_SLFIFO_GPIF_16_32BIT_CONF_SELECT = 0 for 16 bit GPIF data bus.
 * Set CY_FX_SLFIFO_GPIF_16_32BIT_CONF_SELECT = 1 for 32 bit GPIF data bus.
 */
#define CY_FX_SLFIFO_GPIF_16_32BIT_CONF_SELECT (0)
/* set up DMA channel for loopback/short packet/ZLP transfers */
#define LOOPBACK_SHRT_ZLP
//#define MANUAL
/* set up DMA channel for stream IN/OUT transfers */
//#define STREAM_IN_OUT

//#define USB_2_0
#ifdef LOOPBACK_SHRT_ZLP
#define DMA_BUF_SIZE						  (1)
#define CY_FX_SLFIFO_DMA_BUF_COUNT_P_2_U      (2)                       /* Slave FIFO P_2_U channel buffer count */
#define CY_FX_SLFIFO_DMA_BUF_COUNT_U_2_P 	  (2)						/* Slave FIFO U_2_P channel buffer count */
#endif

#ifdef STREAM_IN_OUT
#define DMA_BUF_SIZE						 (16)
/* Slave FIFO P_2_U channel buffer count */
#define CY_FX_SLFIFO_DMA_BUF_COUNT_P_2_U      (4)
/* Slave FIFO U_2_P channel buffer count */
#define CY_FX_SLFIFO_DMA_BUF_COUNT_U_2_P 	  (8)
#endif

#define CY_FX_SLFIFO_DMA_TX_SIZE        (0)	                  /* DMA transfer size is set to infinite */
#define CY_FX_SLFIFO_DMA_RX_SIZE        (0)	                  /* DMA transfer size is set to infinite */
#define CY_FX_SLFIFO_THREAD_STACK       (0x0400)              /* Slave FIFO application thread stack size */
#define CY_FX_SLFIFO_THREAD_PRIORITY    (8)                   /* Slave FIFO application thread priority */

/* Endpoint and socket definitions for the Slave FIFO application */

/* To change the Producer and Consumer EP enter the appropriate EP numbers for the #defines.
 * In the case of IN endpoints enter EP number along with the direction bit.
 * For eg. EP 6 IN endpoint is 0x86
 *     and EP 6 OUT endpoint is 0x06.
 * To change sockets mention the appropriate socket number in the #defines. */

/* Note: For USB 2.0 the endpoints and corresponding sockets are one-to-one mapped
         i.e. EP 1 is mapped to UIB socket 1 and EP 2 to socket 2 so on */

//#define CY_FX_EP_PRODUCER               0x01    /* EP 1 OUT */
//#define CY_FX_EP_CONSUMER               0x81    /* EP 1 IN */
//
//#define CY_FX_PRODUCER_USB_SOCKET    CY_U3P_UIB_SOCKET_PROD_1    /* USB Socket 1 is producer */
//#define CY_FX_CONSUMER_USB_SOCKET    CY_U3P_UIB_SOCKET_CONS_1    /* USB Socket 1 is consumer */
//
///* Used with FX3 Silicon. */
//#define CY_FX_PRODUCER_PPORT_SOCKET    CY_U3P_PIB_SOCKET_0    /* P-port Socket 0 is producer */
//#define CY_FX_CONSUMER_PPORT_SOCKET    CY_U3P_PIB_SOCKET_3    /* P-port Socket 3 is consumer */

/* --------------------------- Edited By Ahmed.Sahwky ---------------------------*/

/* My Custom Endpoints */

#define CY_FX_EP_PRODUCER               0x01    /* EP 1 OUT */

#define CY_FX_PRODUCER_USB_SOCKET    CY_U3P_UIB_SOCKET_PROD_1    /* USB Socket 1 is producer */


// --- Modify these definitions in cyfxslfifosync.h ---

// Keep Endpoints 1 & 2 as IN (FPGA -> PC)
#define CY_FX_EP_DATA_IN_1      0x81
#define CY_FX_EP_DATA_IN_2      0x82

// Change Endpoints 3 & 4 to OUT (PC -> FPGA)
#define CY_FX_EP_DATA_OUT_3     0x03  // Changed from 0x83
#define CY_FX_EP_DATA_OUT_4     0x04  // Changed from 0x84

// P-Port (GPIF) Sockets
#define CY_FX_PRODUCER_PPORT_0  CY_U3P_PIB_SOCKET_0 // FPGA writes here
#define CY_FX_PRODUCER_PPORT_1  CY_U3P_PIB_SOCKET_1 // FPGA writes here
#define CY_FX_CONSUMER_PPORT_2  CY_U3P_PIB_SOCKET_2 // FPGA reads from here
#define CY_FX_CONSUMER_PPORT_3  CY_U3P_PIB_SOCKET_3 // FPGA reads from here

// USB Sockets
#define CY_FX_CONSUMER_USB_1    CY_U3P_UIB_SOCKET_CONS_1 // USB reads to PC
#define CY_FX_CONSUMER_USB_2    CY_U3P_UIB_SOCKET_CONS_2 // USB reads to PC
#define CY_FX_PRODUCER_USB_3    CY_U3P_UIB_SOCKET_PROD_3 // USB writes from PC
#define CY_FX_PRODUCER_USB_4    CY_U3P_UIB_SOCKET_PROD_4 // USB writes from PC

/* -----------------------------------------------------------------------------*/

#ifdef STREAM_IN_OUT
#ifdef USB_2_0
#define BURST_LEN 1  //for USB2.0
#else
#define BURST_LEN 16 //for USB3.0
#endif
#endif
#ifdef LOOPBACK_SHRT_ZLP
#define BURST_LEN 1
#endif




/* Extern definitions for the USB Descriptors */
extern const uint8_t CyFxUSB20DeviceDscr[];
extern const uint8_t CyFxUSB30DeviceDscr[];
extern const uint8_t CyFxUSBDeviceQualDscr[];
extern const uint8_t CyFxUSBFSConfigDscr[];
extern const uint8_t CyFxUSBHSConfigDscr[];
extern const uint8_t CyFxUSBBOSDscr[];
extern const uint8_t CyFxUSBSSConfigDscr[];
extern const uint8_t CyFxUSBStringLangIDDscr[];
extern const uint8_t CyFxUSBManufactureDscr[];
extern const uint8_t CyFxUSBProductDscr[];

#include "cyu3externcend.h"

#endif /* _INCLUDED_CYFXSLFIFOASYNC_H_ */

/*[]*/
