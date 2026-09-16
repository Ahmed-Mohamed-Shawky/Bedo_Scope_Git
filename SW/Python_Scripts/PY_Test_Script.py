import sys
import os
import time
import datetime
import threading
import collections
import numpy as np

import pyqtgraph as pg
from PySide6 import QtCore, QtWidgets, QtGui

import clr
import System

# ==============================================================================
# Configuration Parameters
# ==============================================================================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

CYUSB_DLL_PATH = os.path.join(SCRIPT_DIR, "CyUSB.dll")
FPGA_BIN_PATH  = os.path.join(SCRIPT_DIR, "../Vivado_2022.1_WS/BEDO_Scope_FPGA/"   \
                                            "BEDO_Scope_FPGA.runs/impl_1/top_module.bin")

FX3_IMG_PATH   = os.path.join(SCRIPT_DIR, "../CY_WS/ConfigFpgaSlaveFifoSync/"      \
                                            "Debug/ConfigFpgaSlaveFifoSync.img")

TARGET_VID      = 0x04B4
BOOTLOADER_PID  = 0x00F3
APPLICATION_PID = 0x00F1

EP_FPGA_CONFIG_OUT = 0x01

# Active Endpoints
EP_DATA_IN_LIST    = [0x81, 0x82] 
EP_DAC_OUT         = 0x03
 
# Custom Vendor Commands
CMD_LED_STATE      = 0xA5
CMD_COUPLING_STATE = 0x5A
CMD_Endpoint_Control = 0xA6
# ==============================================================================

if not os.path.exists(CYUSB_DLL_PATH):
    print(f"Error: CyUSB.dll not found at {CYUSB_DLL_PATH}")
    sys.exit(1)

try:
    clr.AddReference(CYUSB_DLL_PATH)
    from CyUSB import (
        USBDeviceList, CyConst, CyBulkEndPoint, CyControlEndPoint,
        CyFX3Device, FX3_FWDWNLOAD_MEDIA_TYPE  
    ) 
except Exception as e:
    print(f"Failed to load CyUSB namespace: {e}")
    sys.exit(1)


def get_usb_device(target_pid):
    try:
        usb_devices = USBDeviceList(CyConst.DEVICES_CYUSB)
        for dev in usb_devices:
            if dev.VendorID == TARGET_VID and dev.ProductID == target_pid:
                return dev
    except Exception:
        pass
    return None


def reboot_fx3_to_bootloader(device):
    print("Forcing FX3 reboot to Bootloader...")
    try:
        ctrl_ep = device.ControlEndPt
        ctrl_ep.Target    = CyConst.TGT_DEVICE
        ctrl_ep.ReqType   = CyConst.REQ_VENDOR
        ctrl_ep.Direction = CyConst.DIR_TO_DEVICE
        ctrl_ep.ReqCode   = 0xE0  
        ctrl_ep.Value     = 0
        ctrl_ep.Index     = 0
        
        tx_ctrl_buf = System.Array[System.Byte](0)
        ctrl_ep.XferData(tx_ctrl_buf, 0)
    except Exception:
        pass 
        
    try:
        device.Dispose()
    except Exception:
        pass
        
    time.sleep(1.5)


def format_file_details(filepath, label):
    if not os.path.exists(filepath):
        return f"[ERROR] {label} not found at: {os.path.abspath(filepath)}"
    mtime = os.path.getmtime(filepath)
    dt_str = datetime.datetime.fromtimestamp(mtime).strftime("%Y-%m-%d %I:%M:%S %p")
    size_bytes = os.path.getsize(filepath)
    return (
        f"======================================================================\n"
        f"[FLASH] {label}: {os.path.basename(filepath)}\n"
        f"        * Last Modified: {dt_str}\n"
        f"        * File Size:     {size_bytes:,} bytes\n"
        f"        * File Location: {os.path.abspath(filepath)}\n"
        f"======================================================================"
    )


def flash_fx3_ram(device, img_path):
    if not os.path.exists(img_path):
        print(f"[ERROR] FX3 firmware image not found at: {os.path.abspath(img_path)}")
        return False
    
    print(format_file_details(img_path, "FX3 Firmware Image"))
    try:
        status = device.DownloadFw(img_path, FX3_FWDWNLOAD_MEDIA_TYPE.RAM)
        return int(status) == 0
    except Exception as e:
        print(f"[ERROR] Exception flashing FX3: {e}")
        return False


def configure_fpga(device, bin_path):
    if not os.path.exists(bin_path):
        print(f"[ERROR] FPGA bin file not found at: {os.path.abspath(bin_path)}")
        return False

    print(format_file_details(bin_path, "FPGA Bitstream (.bin)"))

    try:
        out_ep = device.EndPointOf(EP_FPGA_CONFIG_OUT)
        if out_ep is None:
            print(f"[ERROR] Bulk OUT endpoint 0x{EP_FPGA_CONFIG_OUT:02X} not found on FX3")
            return False

        with open(bin_path, 'rb') as f:
            bin_data = f.read()

        file_size = len(bin_data)
        print(f"[INFO] Configuring FPGA with {file_size:,} bytes...")
        
        ctrl_ep = device.ControlEndPt
        ctrl_ep.Target    = CyConst.TGT_DEVICE
        ctrl_ep.ReqType   = CyConst.REQ_VENDOR
        ctrl_ep.Direction = CyConst.DIR_TO_DEVICE
        ctrl_ep.ReqCode   = 0xB2
        ctrl_ep.Value     = 0
        ctrl_ep.Index     = 1
        
        buf = bytearray(16)
        buf[0] = (file_size & 0x000000FF)
        buf[1] = (file_size & 0x0000FF00) >> 8
        buf[2] = (file_size & 0x00FF0000) >> 16
        buf[3] = (file_size & 0xFF000000) >> 24
        
        tx_ctrl_buf = System.Array[System.Byte](buf)
        success, tx_ctrl_buf, _ = ctrl_ep.XferData(tx_ctrl_buf, 16)
        if not success:
            print("[ERROR] Vendor request 0xB2 (load initiate) failed")
            return False

        out_ep.TimeOut = 5000 
        chunk_size = 4096 
        
        for i in range(0, file_size, chunk_size):
            chunk = bin_data[i:i+chunk_size]
            tx_buf = System.Array[System.Byte](chunk)
            success, tx_buf, _ = out_ep.XferData(tx_buf, len(chunk))
            if not success:
                print(f"[ERROR] Bulk transfer failed at byte offset {i}")
                return False

        time.sleep(0.2) 

        ctrl_ep.Direction = CyConst.DIR_FROM_DEVICE
        ctrl_ep.ReqCode   = 0xB1
        rx_ctrl_buf = System.Array[System.Byte](16) 
        success, rx_ctrl_buf, _ = ctrl_ep.XferData(rx_ctrl_buf, 16)

        if not success:
            print("[ERROR] Vendor request 0xB1 (status read) failed")
            return False

        if rx_ctrl_buf[0] != 1:
            print(f"[ERROR] FX3 reported FPGA configuration failure! Status byte: {rx_ctrl_buf[0]}")
            return False

        print("[SUCCESS] FPGA configured successfully!")
        return True

    except Exception as e:
        print(f"[ERROR] Exception during FPGA configuration: {e}")
        return False


def generate_16bit_awg_wave(num_samples=4096, cycles=1):
    t = np.linspace(0, 2 * np.pi * cycles, num_samples, endpoint=False)
    sine_wave = (127.5 * np.sin(t) + 127.5).astype(np.uint16)
    cosine_wave = (127.5 * np.cos(t) + 127.5).astype(np.uint16)
    return (cosine_wave << 8) | sine_wave

# ==============================================================================
# Vendor Control Commands
# ==============================================================================
def set_fpga_led(device, channel, turn_on):
    if device is None: return False
    try:
        ctrl_ep = device.ControlEndPt
        ctrl_ep.Target    = CyConst.TGT_DEVICE
        ctrl_ep.ReqType   = CyConst.REQ_VENDOR
        ctrl_ep.Direction = CyConst.DIR_TO_DEVICE
        
        ctrl_ep.ReqCode   = CMD_LED_STATE    # 0xA5
        ctrl_ep.Value     = 1 if turn_on else 0 
        ctrl_ep.Index     = channel          
        
        tx_ctrl_buf = System.Array[System.Byte](0)
        ret = ctrl_ep.XferData(tx_ctrl_buf, 0)
        if isinstance(ret, tuple):
            return ret[0]
        return ret
    except Exception as e:
        print(f"LED Control Failed: {e}")
        return False

def set_fpga_coupling(device, channel, is_dc):
    if device is None: return False
    try:
        ctrl_ep = device.ControlEndPt
        ctrl_ep.Target    = CyConst.TGT_DEVICE
        ctrl_ep.ReqType   = CyConst.REQ_VENDOR
        ctrl_ep.Direction = CyConst.DIR_TO_DEVICE
        
        ctrl_ep.ReqCode   = CMD_COUPLING_STATE  # 0x5A
        ctrl_ep.Value     = 1 if is_dc else 0   # 1 = DC, 0 = AC
        ctrl_ep.Index     = channel          
        
        tx_ctrl_buf = System.Array[System.Byte](0)
        ret = ctrl_ep.XferData(tx_ctrl_buf, 0)
        if isinstance(ret, tuple):
            return ret[0]
        return ret
    except Exception as e:
        print(f"Coupling Control Failed: {e}")
        return False

# ==============================================================================
# MAIN GUI AND HARDWARE MANAGER (PyQtGraph)
# ==============================================================================
class DaqGui(QtWidgets.QMainWindow):
    def __init__(self, initial_device, samples_per_adc=4096):
        super().__init__()
        self.setWindowTitle("FX3 & FPGA DAQ Testing Suite (PyQtGraph)")
        self.resize(1200, 800)
        
        self.samples_per_adc = samples_per_adc
        self.dac_buffer_size = 4096
        self.bytes_to_read_total = self.samples_per_adc * 2
        
        self.state = {
            'device': initial_device,
            'ep_dict': {},
            'ep_dac': None,
            'ep_labels': [],
            'chunk_size': 1024,
            'num_chunks': 4,
            'rx_buf': None,
            'continuous_mode': False,
            'recovering': False,
            'recovery_msg': "",
            'new_device': None,
            'current_dac_wave': generate_16bit_awg_wave(self.dac_buffer_size, cycles=1),
            'lock': threading.Lock(),
            'worker_active': False,
            'stop_worker_event': threading.Event(),
            'last_status_msg': "",
            'data_history': {
                '81_L': collections.deque(maxlen=10),
                '81_U': collections.deque(maxlen=10),
                '82_L': collections.deque(maxlen=10),
                '82_U': collections.deque(maxlen=10)
            },
            'led1_on': False,
            'led2_on': False,
            'led3_on': False,
            'led4_on': False,
            'dc_couple_1': False,
            'dc_couple_2': False,
            'dc_couple_3': False,
            'dc_couple_4': False
        }

        # Arrays for plots
        self.x_adc = np.arange(self.samples_per_adc)
        self.x_dac = np.arange(self.dac_buffer_size)
        
        self.init_ui()
        self.bind_endpoints()
        
        # Start GUI background timer
        self.timer = QtCore.QTimer()
        self.timer.timeout.connect(self.background_task_tick)
        self.timer.start(50)

    def init_ui(self):
        central_widget = QtWidgets.QWidget()
        self.setCentralWidget(central_widget)
        main_layout = QtWidgets.QHBoxLayout(central_widget)
        
        # --- Left Panel: Controls ---
        control_panel = QtWidgets.QVBoxLayout()
        control_panel.setAlignment(QtCore.Qt.AlignTop)
        
        # Status Label
        self.status_lbl = QtWidgets.QLabel("System Ready")
        self.status_lbl.setStyleSheet("color: green; font-weight: bold; font-size: 14px;")
        control_panel.addWidget(self.status_lbl)
        
        # Read EPs Checkboxes
        control_panel.addWidget(QtWidgets.QLabel("<b>Active Endpoints</b>"))
        self.cb_read_81 = QtWidgets.QCheckBox("0x81 (ADC 1)")
        self.cb_read_81.setChecked(True)
        self.cb_read_82 = QtWidgets.QCheckBox("0x82 (ADC 2)")
        self.cb_read_82.setChecked(False)
        self.cb_write_03 = QtWidgets.QCheckBox("0x03 (DAC)")
        self.cb_write_03.setChecked(False)
        control_panel.addWidget(self.cb_read_81)
        control_panel.addWidget(self.cb_read_82)
        control_panel.addWidget(self.cb_write_03)
        
        self.cb_read_81.stateChanged.connect(self.update_active_endpoints)
        self.cb_read_82.stateChanged.connect(self.update_active_endpoints)
        self.cb_write_03.stateChanged.connect(self.update_active_endpoints)
        
        control_panel.addSpacing(10)
        
        # Plot Visibility
        control_panel.addWidget(QtWidgets.QLabel("<b>Plot Visibility</b>"))
        self.cb_vis_81_L = QtWidgets.QCheckBox("0x81_L (Ch 1)")
        self.cb_vis_81_L.setChecked(True)
        self.cb_vis_81_U = QtWidgets.QCheckBox("0x81_U (Ch 2)")
        self.cb_vis_81_U.setChecked(False)
        self.cb_vis_82_L = QtWidgets.QCheckBox("0x82_L (Ch 3)")
        self.cb_vis_82_L.setChecked(False)
        self.cb_vis_82_U = QtWidgets.QCheckBox("0x82_U (Ch 4)")
        self.cb_vis_82_U.setChecked(False)
        control_panel.addWidget(self.cb_vis_81_L)
        control_panel.addWidget(self.cb_vis_81_U)
        control_panel.addWidget(self.cb_vis_82_L)
        control_panel.addWidget(self.cb_vis_82_U)
        
        self.cb_vis_81_L.stateChanged.connect(self.update_plot_visibility)
        self.cb_vis_81_U.stateChanged.connect(self.update_plot_visibility)
        self.cb_vis_82_L.stateChanged.connect(self.update_plot_visibility)
        self.cb_vis_82_U.stateChanged.connect(self.update_plot_visibility)

        control_panel.addSpacing(10)
        
        # Action Buttons
        self.btn_single_read = QtWidgets.QPushButton("Single Read (ADC)")
        self.btn_single_read.clicked.connect(self.on_single_read_clicked)
        self.btn_cont_read = QtWidgets.QPushButton("Continuous Read")
        self.btn_cont_read.setStyleSheet("background-color: lightgreen; color: black;")
        self.btn_cont_read.clicked.connect(self.on_cont_clicked)
        self.btn_restart_hw = QtWidgets.QPushButton("Restart Hardware")
        self.btn_restart_hw.setStyleSheet("background-color: #ffcc00; color: black;")
        self.btn_restart_hw.clicked.connect(self.on_restart_hw_clicked)
        control_panel.addWidget(self.btn_single_read)
        control_panel.addWidget(self.btn_cont_read)
        control_panel.addWidget(self.btn_restart_hw)
        
        control_panel.addSpacing(10)
        
        # Frame History Viewer
        control_panel.addWidget(QtWidgets.QLabel("<b>Frame History Viewer</b>"))
        self.slider_history = QtWidgets.QSlider(QtCore.Qt.Horizontal)
        self.slider_history.setMinimum(0)
        self.slider_history.setMaximum(9)
        self.slider_history.setValue(9)
        self.slider_history.setEnabled(True)
        self.slider_history.valueChanged.connect(self.update_history_view)
        control_panel.addWidget(self.slider_history)
        
        self.lbl_history = QtWidgets.QLabel("Viewing Frame: Latest")
        control_panel.addWidget(self.lbl_history)
        
        control_panel.addWidget(QtWidgets.QLabel("<b>DC Coupling 1 & 2</b>"))
        self.cb_dc1 = QtWidgets.QCheckBox("Ch 1 (L)")
        self.cb_dc2 = QtWidgets.QCheckBox("Ch 2 (U)")
        control_panel.addWidget(self.cb_dc1)
        control_panel.addWidget(self.cb_dc2)
        self.cb_dc1.stateChanged.connect(self.sync_coupling_state)
        self.cb_dc2.stateChanged.connect(self.sync_coupling_state)
        
        control_panel.addWidget(QtWidgets.QLabel("<b>DC Coupling 3 & 4</b>"))
        self.cb_dc3 = QtWidgets.QCheckBox("Ch 3")
        self.cb_dc4 = QtWidgets.QCheckBox("Ch 4")
        control_panel.addWidget(self.cb_dc3)
        control_panel.addWidget(self.cb_dc4)
        self.cb_dc3.stateChanged.connect(self.sync_ch34_state)
        self.cb_dc4.stateChanged.connect(self.sync_ch34_state)
        
        control_panel.addSpacing(10)
        
        # DAC Controls Container
        self.dac_controls = QtWidgets.QWidget()
        dac_layout = QtWidgets.QVBoxLayout(self.dac_controls)
        dac_layout.setContentsMargins(0, 0, 0, 0)
        
        dac_layout.addWidget(QtWidgets.QLabel("<b>DAC Frequency Cycles</b>"))
        self.slider_freq = QtWidgets.QSlider(QtCore.Qt.Horizontal)
        self.slider_freq.setMinimum(1)
        self.slider_freq.setMaximum(50)
        self.slider_freq.setValue(1)
        self.slider_freq.valueChanged.connect(self.update_dac_preview)
        dac_layout.addWidget(self.slider_freq)
        
        self.btn_send_dac = QtWidgets.QPushButton("Send One-Shot DAC")
        self.btn_send_dac.setStyleSheet("background-color: lightblue; color: black;")
        self.btn_send_dac.clicked.connect(self.on_send_dac_clicked)
        dac_layout.addWidget(self.btn_send_dac)
        
        control_panel.addWidget(self.dac_controls)

        main_layout.addLayout(control_panel, stretch=1)
        
        # --- Right Panel: Plots ---
        plot_layout = QtWidgets.QVBoxLayout()
        pg.setConfigOptions(antialias=True)
        
        # ADC Plot
        self.adc_plot = pg.PlotWidget(title="ADC Input Stream (IN Endpoints)")
        self.adc_plot.showGrid(x=True, y=True, alpha=0.6)
        self.adc_plot.setYRange(0, 256)
        self.adc_plot.setMouseEnabled(x=True, y=False)
        self.adc_plot.addLegend(offset=(10, 10))
        
        self.line_81_L = self.adc_plot.plot(self.x_adc, np.zeros(self.samples_per_adc), pen=pg.mkPen('#1f77b4', width=2), name="EP 0x81 (Lower 8-bit)")
        self.line_81_U = self.adc_plot.plot(self.x_adc, np.zeros(self.samples_per_adc), pen=pg.mkPen('#ff7f0e', width=2), name="EP 0x81 (Upper 8-bit)")
        self.line_82_L = self.adc_plot.plot(self.x_adc, np.zeros(self.samples_per_adc), pen=pg.mkPen('#2ca02c', width=2), name="EP 0x82 (Lower 8-bit)")
        self.line_82_U = self.adc_plot.plot(self.x_adc, np.zeros(self.samples_per_adc), pen=pg.mkPen('#d62728', width=2), name="EP 0x82 (Upper 8-bit)")
        
        plot_layout.addWidget(self.adc_plot)
        
        # DAC Plot
        self.dac_plot = pg.PlotWidget(title="DAC Output Buffer Preview (OUT Endpoint 0x03)")
        self.dac_plot.showGrid(x=True, y=True, alpha=0.6)
        self.dac_plot.setYRange(-10, 270)
        self.dac_plot.setMouseEnabled(x=True, y=False)
        self.dac_plot.setLabel('bottom', 'Sample Number')
        self.dac_plot.setLabel('left', 'Amplitude (0-255)')
        self.dac_plot.addLegend(offset=(10, 10))
        
        init_dac_L = self.state['current_dac_wave'] & 0x00FF
        init_dac_U = self.state['current_dac_wave'] >> 8
        self.line_dac_L = self.dac_plot.plot(self.x_dac, init_dac_L, pen=pg.mkPen('#9467bd', width=2), name="DAC Sine (Lower 8-bit)")
        self.line_dac_U = self.dac_plot.plot(self.x_dac, init_dac_U, pen=pg.mkPen('#e377c2', width=2), name="DAC Cosine (Upper 8-bit)")
        
        plot_layout.addWidget(self.dac_plot)
        
        main_layout.addLayout(plot_layout, stretch=4)
        
        self.update_plot_visibility()
        
        # Send initial endpoints state
        self.update_active_endpoints()

    def update_active_endpoints(self):
        adc1_en = self.cb_read_81.isChecked()
        adc2_en = self.cb_read_82.isChecked()
        awg_en = self.cb_write_03.isChecked()
        
        # Update UI visibility for DAC
        self.dac_controls.setVisible(awg_en)
        self.dac_plot.setVisible(awg_en)
        
        # Send Vendor command to FX3 to physically toggle enables
        # Bit 0: ADC 1, Bit 1: ADC 2, Bit 2: AWG
        val = 0
        if adc1_en: val |= (1 << 0)
        if adc2_en: val |= (1 << 1)
        if awg_en: val |= (1 << 2)
        self.control_endpoint_state(val)
        
    def control_endpoint_state(self, value):
        device = self.state.get('device')
        if device is None:
            return
        try:
            ctrl_ep = device.ControlEndPt
            ctrl_ep.Target    = CyConst.TGT_DEVICE
            ctrl_ep.ReqType   = CyConst.REQ_VENDOR
            ctrl_ep.Direction = CyConst.DIR_TO_DEVICE
            
            ctrl_ep.ReqCode   = 0xA6
            ctrl_ep.Value     = value
            ctrl_ep.Index     = 0
            
            tx_ctrl_buf = System.Array[System.Byte](0)
            ctrl_ep.XferData(tx_ctrl_buf, 0)
        except Exception as e:
            print(f"Endpoint Control Failed: {e}")

    def bind_endpoints(self):
        self.state['ep_dict'].clear()
        self.state['ep_labels'].clear()
        self.state['ep_dac'] = None
        self.state['rx_buf'] = None

        if self.state['device'] is None:
            return

        if self.state['device'].bSuperSpeed:
            self.state['chunk_size'] = 1024
        elif self.state['device'].bHighSpeed:
            self.state['chunk_size'] = 512
        else:
            self.state['chunk_size'] = 64

        self.state['num_chunks'] = (self.bytes_to_read_total + self.state['chunk_size'] - 1) // self.state['chunk_size']
        self.state['rx_buf'] = System.Array[System.Byte](self.state['chunk_size'])

        for ep_addr in EP_DATA_IN_LIST:
            ep = self.state['device'].EndPointOf(ep_addr)
            if ep is not None:
                ep.TimeOut = 50 
                ep.Reset()
                label = f"0x{ep_addr:02X}"
                self.state['ep_dict'][label] = ep
                self.state['ep_labels'].append(label)

        self.state['ep_dac'] = self.state['device'].EndPointOf(EP_DAC_OUT)

    def sync_leds_with_channels(self):
        if not self.state['device']: return
        
        ch1_active = self.cb_vis_81_L.isChecked()
        ch2_active = self.cb_vis_81_U.isChecked()
        ch3_active = self.cb_vis_82_L.isChecked()
        ch4_active = self.cb_vis_82_U.isChecked()
        
        if self.state['led1_on'] != ch1_active:
            self.state['led1_on'] = ch1_active
            set_fpga_led(self.state['device'], 1, ch1_active)
            
        if self.state['led2_on'] != ch2_active:
            self.state['led2_on'] = ch2_active
            set_fpga_led(self.state['device'], 2, ch2_active)

        if self.state['led3_on'] != ch3_active:
            self.state['led3_on'] = ch3_active
            set_fpga_led(self.state['device'], 3, ch3_active)
            
        if self.state['led4_on'] != ch4_active:
            self.state['led4_on'] = ch4_active
            set_fpga_led(self.state['device'], 4, ch4_active)

    def sync_coupling_state(self):
        if not self.state['device']: return
            
        ch1_dc = self.cb_dc1.isChecked()
        ch2_dc = self.cb_dc2.isChecked()

        if self.state['dc_couple_1'] != ch1_dc:
            self.state['dc_couple_1'] = ch1_dc
            set_fpga_coupling(self.state['device'], 1, ch1_dc)
            
        if self.state['dc_couple_2'] != ch2_dc:
            self.state['dc_couple_2'] = ch2_dc
            set_fpga_coupling(self.state['device'], 2, ch2_dc)

    def sync_ch34_state(self):
        if not self.state['device']: return
            
        ch3_dc = self.cb_dc3.isChecked()
        ch4_dc = self.cb_dc4.isChecked()
        if self.state['dc_couple_3'] != ch3_dc:
            self.state['dc_couple_3'] = ch3_dc
            set_fpga_coupling(self.state['device'], 3, ch3_dc)
            
        if self.state['dc_couple_4'] != ch4_dc:
            self.state['dc_couple_4'] = ch4_dc
            set_fpga_coupling(self.state['device'], 4, ch4_dc)

    def update_plot_visibility(self):
        self.line_81_L.setVisible(self.cb_vis_81_L.isChecked())
        self.line_81_U.setVisible(self.cb_vis_81_U.isChecked())
        self.line_82_L.setVisible(self.cb_vis_82_L.isChecked())
        self.line_82_U.setVisible(self.cb_vis_82_U.isChecked())
        self.sync_leds_with_channels()

    def update_dac_preview(self, val):
        self.state['current_dac_wave'] = generate_16bit_awg_wave(self.dac_buffer_size, val)
        self.line_dac_L.setData(self.x_dac, self.state['current_dac_wave'] & 0x00FF)
        self.line_dac_U.setData(self.x_dac, self.state['current_dac_wave'] >> 8)

    def on_send_dac_clicked(self):
        with self.state['lock']:
            currently_recovering = self.state['recovering']
        if currently_recovering or self.state['ep_dac'] is None:
            return
        try:
            wave_bytes = self.state['current_dac_wave'].tobytes()
            tx_buf = System.Array[System.Byte](wave_bytes)
            self.state['ep_dac'].TimeOut = 1000
            
            success, tx_buf, bytes_sent = self.state['ep_dac'].XferData(tx_buf, len(wave_bytes))
            
            if success:
                self.status_lbl.setText(f"DAC Send: OK ({bytes_sent}B)")
                self.status_lbl.setStyleSheet("color: blue; font-weight: bold;")
                print(f"[DAC] Successfully sent {bytes_sent} bytes to EP 0x03.")
            else:
                self.status_lbl.setText("DAC Send: TIMEOUT (FPGA Stall)")
                self.status_lbl.setStyleSheet("color: orange; font-weight: bold;")
                print("[DAC ERROR] Transfer timed out. FPGA not asserting SLRD_N.")
                self.state['ep_dac'].Reset() 
                
        except Exception as e:
            print(f"[HARDWARE EXCEPTION] Connection lost during DAC send: {e}")
            self.trigger_recovery()

    def perform_usb_read(self):
        with self.state['lock']:
            currently_recovering = self.state['recovering']
        if currently_recovering:
            return

        if self.state['rx_buf'] is None:
            return

        active_labels = []
        if self.cb_read_81.isChecked(): active_labels.append("0x81")
        if self.cb_read_82.isChecked(): active_labels.append("0x82")
        
        status_msg = []
        for ep_label in self.state['ep_labels']:
            if ep_label not in active_labels:
                continue
            
            ep = self.state['ep_dict'].get(ep_label)
            if not ep:
                continue

            all_raw_data = []
            total_bytes_read = 0
            rx_buf = self.state['rx_buf']

            try:
                for _ in range(self.state['num_chunks']):
                    success, rx_buf_out, bytes_read = ep.XferData(rx_buf, self.state['chunk_size'])
                    if success and bytes_read > 0:
                        chunk_arr = np.fromiter(rx_buf_out, dtype=np.uint8, count=bytes_read)
                        all_raw_data.append(chunk_arr)
                        total_bytes_read += bytes_read
                        if bytes_read < self.state['chunk_size']:
                            break
                    else:
                        break 
            except Exception:
                self.trigger_recovery()
                return
            
            if total_bytes_read > 0:
                raw_data_8 = np.concatenate(all_raw_data)
                
                if total_bytes_read < self.bytes_to_read_total:
                    raw_data_8 = np.pad(raw_data_8, (0, self.bytes_to_read_total - total_bytes_read), constant_values=0)
                    
                raw_data_8 = raw_data_8[:self.bytes_to_read_total]
                
                raw_float = raw_data_8.astype(float)
                valid_bytes = total_bytes_read
                if valid_bytes < self.bytes_to_read_total:
                    raw_float[valid_bytes:] = np.nan

                # Thread-safe append to history queue
                with self.state['lock']:
                    if ep_label == '0x81':
                        self.state['data_history']['81_L'].append(raw_float[0::2])
                        self.state['data_history']['81_U'].append(raw_float[1::2])
                    elif ep_label == '0x82':
                        self.state['data_history']['82_L'].append(raw_float[0::2])
                        self.state['data_history']['82_U'].append(raw_float[1::2])
                    
                status_msg.append(f"{ep_label}: {total_bytes_read}B")
            else:
                status_msg.append(f"{ep_label}: Timeout")

        with self.state['lock']:
            currently_recovering = self.state['recovering']
            if status_msg and not currently_recovering:
                self.state['last_status_msg'] = " | ".join(status_msg)

    def usb_worker_thread(self):
        while not self.state['stop_worker_event'].is_set():
            with self.state['lock']:
                continuous_mode = self.state['continuous_mode']
                recovering = self.state['recovering']
            if continuous_mode and not recovering:
                self.perform_usb_read()
                time.sleep(0.005) # Yield GIL to prevent GUI freezing
            else:
                time.sleep(0.01)

    def on_single_read_clicked(self):
        if not self.state['continuous_mode']:
            self.perform_usb_read()

    def on_restart_hw_clicked(self):
        with self.state['lock']:
            if self.state['device'] is not None:
                reboot_fx3_to_bootloader(self.state['device'])
        self.trigger_recovery()

    def update_history_view(self, val):
        self.lbl_history.setText(f"Viewing Frame: {val+1}/10")
        with self.state['lock']:
            idx = val
            data_81_L = self.state['data_history']['81_L'][idx] if len(self.state['data_history']['81_L']) > idx else None
            data_81_U = self.state['data_history']['81_U'][idx] if len(self.state['data_history']['81_U']) > idx else None
            data_82_L = self.state['data_history']['82_L'][idx] if len(self.state['data_history']['82_L']) > idx else None
            data_82_U = self.state['data_history']['82_U'][idx] if len(self.state['data_history']['82_U']) > idx else None
            
        if data_81_L is not None: self.line_81_L.setData(self.x_adc, data_81_L)
        if data_81_U is not None: self.line_81_U.setData(self.x_adc, data_81_U)
        if data_82_L is not None: self.line_82_L.setData(self.x_adc, data_82_L)
        if data_82_U is not None: self.line_82_U.setData(self.x_adc, data_82_U)

    def on_cont_clicked(self):
        with self.state['lock']:
            currently_recovering = self.state['recovering']
        if currently_recovering:
            return
        
        self.state['continuous_mode'] = not self.state['continuous_mode']
        if self.state['continuous_mode']:
            self.btn_cont_read.setText('Stop Continuous')
            self.btn_cont_read.setStyleSheet("background-color: salmon; color: black;")
            self.slider_history.setEnabled(False)
            self.lbl_history.setText("Viewing Frame: Latest (Live)")
            
            # Start worker thread if not active
            with self.state['lock']:
                if not self.state['worker_active']:
                    self.state['stop_worker_event'].clear()
                    self.state['worker_active'] = True
                    threading.Thread(target=self.usb_worker_thread, daemon=True).start()
        else:
            self.btn_cont_read.setText('Continuous Read')
            self.btn_cont_read.setStyleSheet("background-color: lightgreen; color: black;")
            self.slider_history.setEnabled(True)
            with self.state['lock']:
                max_idx = max(0, len(self.state['data_history']['81_L']) - 1)
            self.slider_history.setMaximum(max_idx)
            self.slider_history.setValue(max_idx)

    def trigger_recovery(self):
        with self.state['lock']:
            if self.state['recovering']:
                return
            self.state['recovering'] = True
            self.state['recovery_msg'] = "HARDWARE DISCONNECTED. Searching..."
            self.state['continuous_mode'] = False
            self.state['stop_worker_event'].set()
            self.state['worker_active'] = False
            
            if self.state.get('device') is not None:
                try: self.state['device'].Dispose()
                except: pass
                self.state['device'] = None

        self.btn_cont_read.setText('Continuous Read')
        self.btn_cont_read.setStyleSheet("background-color: lightgreen; color: black;")
        
        self.status_lbl.setText("HARDWARE DISCONNECTED. Searching...")
        self.status_lbl.setStyleSheet("color: red; font-weight: bold;")
        
        threading.Thread(target=self.recovery_worker, daemon=True).start()

    def recovery_worker(self):
        while True:
            with self.state['lock']:
                still_recovering = self.state['recovering']
            if not still_recovering:
                return

            app_dev  = get_usb_device(APPLICATION_PID)
            boot_dev = get_usb_device(BOOTLOADER_PID)

            if app_dev:
                with self.state['lock']:
                    self.state['recovery_msg'] = "FX3 Detected. Configuring FPGA..."

                if configure_fpga(app_dev, FPGA_BIN_PATH):
                    with self.state['lock']:
                        self.state['new_device'] = app_dev
                        self.state['recovering'] = False
                    return
                else:
                    reboot_fx3_to_bootloader(app_dev)

            elif boot_dev:
                with self.state['lock']:
                    self.state['recovery_msg'] = "Bootloader Detected. Flashing FX3..."
                flash_fx3_ram(boot_dev, FX3_IMG_PATH)
                time.sleep(1.5)

            else:
                with self.state['lock']:
                    self.state['recovery_msg'] = "HARDWARE DISCONNECTED. Searching..."

            time.sleep(1)

    def background_task_tick(self):
        with self.state['lock']:
            currently_recovering = self.state['recovering']
            recovery_msg         = self.state['recovery_msg']
            new_device           = self.state['new_device']
            status_msg           = self.state['last_status_msg']
            
            # Fetch latest data for plotting
            data_81_L = self.state['data_history']['81_L'][-1] if self.state['data_history']['81_L'] else None
            data_81_U = self.state['data_history']['81_U'][-1] if self.state['data_history']['81_U'] else None
            data_82_L = self.state['data_history']['82_L'][-1] if self.state['data_history']['82_L'] else None
            data_82_U = self.state['data_history']['82_U'][-1] if self.state['data_history']['82_U'] else None

        if currently_recovering:
            if self.status_lbl.text() != recovery_msg:
                self.status_lbl.setText(recovery_msg)
                color = "red" if "Searching" in recovery_msg else "orange"
                self.status_lbl.setStyleSheet(f"color: {color}; font-weight: bold;")
            return

        if new_device is not None:
            with self.state['lock']:
                self.state['new_device'] = None
            self.state['device'] = new_device
            self.bind_endpoints()
            
            self.sync_leds_with_channels()
            self.sync_coupling_state()
            self.sync_ch34_state()
            self.update_active_endpoints()

            self.status_lbl.setText("System Ready")
            self.status_lbl.setStyleSheet("color: green; font-weight: bold;")

        # Update plots from the latest deque elements if in continuous mode
        if self.state['continuous_mode']:
            if data_81_L is not None: self.line_81_L.setData(self.x_adc, data_81_L)
            if data_81_U is not None: self.line_81_U.setData(self.x_adc, data_81_U)
            if data_82_L is not None: self.line_82_L.setData(self.x_adc, data_82_L)
            if data_82_U is not None: self.line_82_U.setData(self.x_adc, data_82_U)
        
        # Update status message label
        if status_msg and self.status_lbl.text() != status_msg:
            self.status_lbl.setText(status_msg)
            if "Timeout" in status_msg:
                self.status_lbl.setStyleSheet("color: red; font-weight: bold;")
            else:
                self.status_lbl.setStyleSheet("color: green; font-weight: bold;")


# ==============================================================================
# INITIAL STARTUP SCRIPT
# ==============================================================================
def block_until_hardware_ready():
    print("--- FX3 & FPGA DAQ Testing Suite ---")
    print("Waiting for Hardware connection...")
    
    # We can't block indefinitely because the GUI needs to load, 
    # but the existing script blocks until ready before showing the GUI.
    # To prevent GUI freezing if no hardware is connected, we will just 
    # try for a moment or return None, then rely on background recovery.
    
    # However, keeping the original logic:
    app_dev  = get_usb_device(APPLICATION_PID)
    boot_dev = get_usb_device(BOOTLOADER_PID)

    if app_dev:
        print(f"Detected FX3 App Mode. Configuring FPGA...")
        if configure_fpga(app_dev, FPGA_BIN_PATH):
            print("Hardware successfully initialized!")
            return app_dev
        else:
            print("FPGA Configuration failed. Rebooting to Bootloader...")
            reboot_fx3_to_bootloader(app_dev)
    elif boot_dev:
        print("Detected FX3 Bootloader. Flashing Firmware...")
        if flash_fx3_ram(boot_dev, FX3_IMG_PATH):
            print("Flash successful. Waiting for re-enumeration...")
            time.sleep(1.5)
        else:
            print("Flash failed. Retrying...")
    
    return None

def main():
    app = QtWidgets.QApplication(sys.argv)
    
    # Do an initial check, but don't block infinitely, so the GUI can show up.
    device = block_until_hardware_ready()
    
    gui = DaqGui(device, samples_per_adc=4096)
    
    # If device was None, immediately trigger the async recovery
    if device is None:
        gui.trigger_recovery()
        
    gui.show()
    sys.exit(app.exec())

if __name__ == "__main__":
    main()