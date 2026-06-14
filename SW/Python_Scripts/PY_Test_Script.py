import sys
import os
import time
import threading
import numpy as np
import matplotlib.pyplot as plt
from matplotlib.widgets import Button, CheckButtons, Slider

import clr
import System

# ==============================================================================
# Configuration Parameters
# ==============================================================================
SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))

CYUSB_DLL_PATH = os.path.join(SCRIPT_DIR, "CyUSB.dll")
FPGA_BIN_PATH  = os.path.join(SCRIPT_DIR, "C:/Shawky_Projects/Bedo_Scope_Git/SW/"    \
                                            "Vivado_2022.1_WS/BEDO_Scope_FPGA/"   \
                                            "BEDO_Scope_FPGA.runs/impl_1/"        \
                                            "top_module.bin")

FX3_IMG_PATH   = os.path.join(SCRIPT_DIR, "C:/Shawky_Projects/Bedo_Scope_Git/"    \
                                            "SW/CY_WS/ConfigFpgaSlaveFifoSync/"      \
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
    time.sleep(1.5)


def flash_fx3_ram(device, img_path):
    if not os.path.exists(img_path):
        return False
    try:
        status = device.DownloadFw(img_path, FX3_FWDWNLOAD_MEDIA_TYPE.RAM)
        return int(status) == 0
    except Exception:
        return False


def configure_fpga(device, bin_path):
    if not os.path.exists(bin_path):
        return False

    try:
        out_ep = device.EndPointOf(EP_FPGA_CONFIG_OUT)
        if out_ep is None: return False

        with open(bin_path, 'rb') as f:
            bin_data = f.read()

        file_size = len(bin_data)
        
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
        if not success: return False

        out_ep.TimeOut = 5000 
        chunk_size = 4096 
        
        for i in range(0, file_size, chunk_size):
            chunk = bin_data[i:i+chunk_size]
            tx_buf = System.Array[System.Byte](chunk)
            success, tx_buf, _ = out_ep.XferData(tx_buf, len(chunk))
            if not success: return False

        time.sleep(0.2) 

        ctrl_ep.Direction = CyConst.DIR_FROM_DEVICE
        ctrl_ep.ReqCode   = 0xB1
        rx_ctrl_buf = System.Array[System.Byte](16) 
        success, rx_ctrl_buf, _ = ctrl_ep.XferData(rx_ctrl_buf, 16)

        return success and rx_ctrl_buf[0] == 1
    except Exception:
        return False


def generate_12bit_sine_wave(num_samples=4096, cycles=1):
    t = np.linspace(0, 2 * np.pi * cycles, num_samples, endpoint=False)
    sine_wave = 2047.5 * np.sin(t) + 2047.5
    return sine_wave.astype(np.uint16)


# ==============================================================================
# MAIN GUI AND HARDWARE MANAGER
# ==============================================================================
def interactive_hybrid_read(initial_device, samples_per_adc=4096):
    dac_buffer_size = 4096
    bytes_to_read_total = samples_per_adc * 2 
    
    state = {
        'device': initial_device,
        'ep_dict': {},
        'ep_dac': None,
        'ep_labels': [],
        'chunk_size': 64,
        'num_chunks': 32,
        'rx_buf': None,             
        'continuous_mode': False,
        'recovering': False,
        'recovery_msg': "",
        'new_device': None,
        'current_dac_wave': generate_12bit_sine_wave(dac_buffer_size, cycles=1),
        'lock': threading.Lock(),
        'led1_on': False,
        'led2_on': False,
        'led3_on': False,
        'led4_on': False,
        'dc_couple_1': False,
        'dc_couple_2': False,
        'dc_couple_3': False,
        'dc_couple_4': False
    }

    def bind_endpoints():
        state['ep_dict'].clear()
        state['ep_labels'].clear()
        state['ep_dac'] = None
        state['rx_buf'] = None

        if state['device'] is None:
            return

        if state['device'].bSuperSpeed:
            state['chunk_size'] = 1024
        elif state['device'].bHighSpeed:
            state['chunk_size'] = 512
        else:
            state['chunk_size'] = 64

        state['num_chunks'] = (bytes_to_read_total + state['chunk_size'] - 1) // state['chunk_size']
        state['rx_buf'] = System.Array[System.Byte](state['chunk_size'])

        for ep_addr in EP_DATA_IN_LIST:
            ep = state['device'].EndPointOf(ep_addr)
            if ep is not None:
                ep.TimeOut = 50 
                ep.Reset()
                label = f"0x{ep_addr:02X}"
                state['ep_dict'][label] = ep
                state['ep_labels'].append(label)

        state['ep_dac'] = state['device'].EndPointOf(EP_DAC_OUT)

    bind_endpoints()

    # ---------------------------------------------------------
    # GUI Setup
    # ---------------------------------------------------------
    fig = plt.figure(figsize=(14, 8))
    plt.subplots_adjust(bottom=0.35, hspace=0.3) 

    ax_adc = fig.add_subplot(2, 1, 1)
    ax_adc.set_title('ADC Input Stream (IN Endpoints)', fontsize=12)
    
    ax_adc.set_ylabel('Amplitude (EP 0x82: 0-4095)', color='#d62728')
    ax_adc.set_ylim(-100, 4200)
    ax_adc.grid(True, linestyle='--', alpha=0.6)
    
    ax_adc_8bit = ax_adc.twinx()
    ax_adc_8bit.set_ylabel('Amplitude (EP 0x81: 0-255)', color='#1f77b4')
    ax_adc_8bit.set_ylim(-10, 270)
    
    status_text = ax_adc.text(0.01, 0.98, 'System Ready', transform=ax_adc.transAxes, 
                              fontsize=10, color='green', verticalalignment='top', 
                              bbox=dict(facecolor='white', alpha=0.8, edgecolor='none'), zorder=10)

    ax_dac = fig.add_subplot(2, 1, 2)
    ax_dac.set_title('DAC Output Buffer Preview (OUT Endpoint 0x03)', fontsize=12)
    ax_dac.set_ylabel('Amplitude (0-4095)')
    ax_dac.set_xlabel('Sample Number')
    ax_dac.set_ylim(-100, 4200)
    ax_dac.grid(True, linestyle='--', alpha=0.6)

    x_adc = np.arange(samples_per_adc)
    lines = {}
    
    lines['0x81_L'], = ax_adc_8bit.plot(x_adc, np.zeros(samples_per_adc), color='#1f77b4', label='EP 0x81 (Lower 8-bit)', alpha=0.85)
    lines['0x81_U'], = ax_adc_8bit.plot(x_adc, np.zeros(samples_per_adc), color='#ff7f0e', label='EP 0x81 (Upper 8-bit)', alpha=0.85)
    lines['0x82'],   = ax_adc.plot(x_adc, np.zeros(samples_per_adc), color='#d62728', label='EP 0x82 (16-bit Loopback)', alpha=0.85)
    
    lines_list = [lines['0x81_L'], lines['0x81_U'], lines['0x82']]
    labels_list = [l.get_label() for l in lines_list]
    ax_adc.legend(lines_list, labels_list, loc='upper right')

    x_dac = np.arange(dac_buffer_size)
    dac_line, = ax_dac.plot(x_dac, state['current_dac_wave'], color='purple', label='DAC Waveform (12-bit)')
    ax_dac.legend(loc='upper right')

    # Widgets
    ax_hw_toggles = plt.axes([0.05, 0.10, 0.10, 0.12]) 
    ax_hw_toggles.set_title('Read EPs', fontsize=9)
    hw_checkboxes = CheckButtons(ax_hw_toggles, [f"0x{ep:02X}" for ep in EP_DATA_IN_LIST], [True, True])

    line_labels = list(lines.keys())
    ax_sw_toggles = plt.axes([0.16, 0.10, 0.15, 0.12])
    ax_sw_toggles.set_title('Plot Visibility', fontsize=9)
    sw_checkboxes = CheckButtons(ax=ax_sw_toggles, labels=line_labels, actives=[True]*len(line_labels))

    ax_read_btn = plt.axes([0.33, 0.16, 0.15, 0.06]) 
    read_btn = Button(ax_read_btn, 'Single Read (ADC)')
    
    ax_cont_btn = plt.axes([0.33, 0.10, 0.15, 0.06]) 
    cont_btn = Button(ax_cont_btn, 'Continuous Read')
    cont_btn.color = 'lightgreen'

    ax_freq_slider = plt.axes([0.50, 0.18, 0.16, 0.04])
    freq_slider = Slider(ax=ax_freq_slider, label='Cycles', valmin=1, valmax=50, valinit=1, valstep=1, color='purple')

    ax_send_dac_btn = plt.axes([0.50, 0.10, 0.16, 0.06])
    send_dac_btn = Button(ax_send_dac_btn, 'Send One-Shot DAC')
    send_dac_btn.color = 'lightblue'

    # ---------------------------------------------------------
    # Test Blocks (Ch 3 & 4) AND AC/DC Coupling
    # ---------------------------------------------------------
    ax_ch34_leds = plt.axes([0.68, 0.10, 0.08, 0.12])
    ax_ch34_leds.set_title('LEDs 3 & 4', fontsize=9)
    ch34_led_checkboxes = CheckButtons(ax_ch34_leds, ['Ch 3', 'Ch 4'], [False, False])

    ax_ch34_coup = plt.axes([0.78, 0.10, 0.08, 0.12])
    ax_ch34_coup.set_title('DC Coup 3/4', fontsize=9)
    ch34_coup_checkboxes = CheckButtons(ax_ch34_coup, ['Ch 3', 'Ch 4'], [False, False])

    ax_coupling = plt.axes([0.88, 0.10, 0.10, 0.12])
    ax_coupling.set_title('DC Coup 1/2', fontsize=9)
    coupling_checkboxes = CheckButtons(ax_coupling, ['Ch 1 (L)', 'Ch 2 (U)'], [False, False])

    # ---------------------------------------------------------
    # Automated Hardware Synchronization
    # ---------------------------------------------------------
    def sync_leds_with_channels(*args):
        if not state['device']: 
            return
        
        ch1_active = lines['0x81_L'].get_visible()
        ch2_active = lines['0x81_U'].get_visible()
        
        if state['led1_on'] != ch1_active:
            state['led1_on'] = ch1_active
            set_fpga_led(state['device'], 1, ch1_active)
            
        if state['led2_on'] != ch2_active:
            state['led2_on'] = ch2_active
            set_fpga_led(state['device'], 2, ch2_active)

    def sync_coupling_state(*args):
        if not state['device']:
            return
            
        active_couplings = [
            lbl.get_text() for lbl, act in zip(coupling_checkboxes.labels, coupling_checkboxes.get_status()) if act
        ]
        
        ch1_dc = 'Ch 1 (L)' in active_couplings
        ch2_dc = 'Ch 2 (U)' in active_couplings

        if state['dc_couple_1'] != ch1_dc:
            state['dc_couple_1'] = ch1_dc
            set_fpga_coupling(state['device'], 1, ch1_dc)
            
        if state['dc_couple_2'] != ch2_dc:
            state['dc_couple_2'] = ch2_dc
            set_fpga_coupling(state['device'], 2, ch2_dc)

    def sync_ch34_state(*args):
        if not state['device']:
            return
            
        # Update LEDs 3 & 4
        led_active = [lbl.get_text() for lbl, act in zip(ch34_led_checkboxes.labels, ch34_led_checkboxes.get_status()) if act]
        ch3_led = 'Ch 3' in led_active
        ch4_led = 'Ch 4' in led_active
        
        if state['led3_on'] != ch3_led:
            state['led3_on'] = ch3_led
            set_fpga_led(state['device'], 3, ch3_led)
            
        if state['led4_on'] != ch4_led:
            state['led4_on'] = ch4_led
            set_fpga_led(state['device'], 4, ch4_led)
            
        # Update Coupling 3 & 4
        coup_active = [lbl.get_text() for lbl, act in zip(ch34_coup_checkboxes.labels, ch34_coup_checkboxes.get_status()) if act]
        ch3_dc = 'Ch 3' in coup_active
        ch4_dc = 'Ch 4' in coup_active
        
        if state['dc_couple_3'] != ch3_dc:
            state['dc_couple_3'] = ch3_dc
            set_fpga_coupling(state['device'], 3, ch3_dc)
            
        if state['dc_couple_4'] != ch4_dc:
            state['dc_couple_4'] = ch4_dc
            set_fpga_coupling(state['device'], 4, ch4_dc)

    # Bind the sync functions
    sw_checkboxes.on_clicked(sync_leds_with_channels)
    coupling_checkboxes.on_clicked(sync_coupling_state)
    ch34_led_checkboxes.on_clicked(sync_ch34_state)
    ch34_coup_checkboxes.on_clicked(sync_ch34_state)

    # ---------------------------------------------------------
    # Threading: Async Recovery Worker
    # ---------------------------------------------------------
    def recovery_worker():
        while True:
            with state['lock']:
                still_recovering = state['recovering']
            if not still_recovering:
                return

            app_dev  = get_usb_device(APPLICATION_PID)
            boot_dev = get_usb_device(BOOTLOADER_PID)

            if app_dev:
                with state['lock']:
                    state['recovery_msg'] = "FX3 Detected. Configuring FPGA..."

                if configure_fpga(app_dev, FPGA_BIN_PATH):
                    with state['lock']:
                        state['new_device'] = app_dev
                        state['recovering'] = False
                    return
                else:
                    reboot_fx3_to_bootloader(app_dev)

            elif boot_dev:
                with state['lock']:
                    state['recovery_msg'] = "Bootloader Detected. Flashing FX3..."
                flash_fx3_ram(boot_dev, FX3_IMG_PATH)
                time.sleep(1.5)

            else:
                with state['lock']:
                    state['recovery_msg'] = "HARDWARE DISCONNECTED. Searching..."

            time.sleep(1)

    def trigger_recovery():
        with state['lock']:
            if state['recovering']:
                return
            state['recovering'] = True
            state['recovery_msg'] = "HARDWARE DISCONNECTED. Searching..."

        state['continuous_mode'] = False
        cont_btn.label.set_text('Continuous Read')
        cont_btn.color = 'lightgreen'
        
        status_text.set_text("HARDWARE DISCONNECTED. Searching...")
        status_text.set_color("red")
        fig.canvas.draw_idle()
        
        threading.Thread(target=recovery_worker, daemon=True).start()

    # ---------------------------------------------------------
    # Callbacks
    # ---------------------------------------------------------
    def set_line_visibility(label):
        lines[label].set_visible(not lines[label].get_visible())
        sync_leds_with_channels()
        fig.canvas.draw_idle()
        
    sw_checkboxes.on_clicked(set_line_visibility)

    def update_dac_preview(val):
        state['current_dac_wave'] = generate_12bit_sine_wave(dac_buffer_size, int(freq_slider.val))
        dac_line.set_ydata(state['current_dac_wave'])
        fig.canvas.draw_idle()
    freq_slider.on_changed(update_dac_preview)

    def on_send_dac_clicked(event):
        with state['lock']:
            currently_recovering = state['recovering']
        if currently_recovering or state['ep_dac'] is None:
            return
        try:
            wave_bytes = state['current_dac_wave'].tobytes()
            tx_buf = System.Array[System.Byte](wave_bytes)
            state['ep_dac'].TimeOut = 1000
            
            success, tx_buf, bytes_sent = state['ep_dac'].XferData(tx_buf, len(wave_bytes))
            
            if success:
                status_text.set_text(f"DAC Send: OK ({bytes_sent}B)")
                status_text.set_color("blue")
                print(f"[DAC] Successfully sent {bytes_sent} bytes to EP 0x03.")
            else:
                status_text.set_text("DAC Send: TIMEOUT (FPGA Stall)")
                status_text.set_color("orange")
                print("[DAC ERROR] Transfer timed out. FPGA not asserting SLRD_N.")
                state['ep_dac'].Reset() 
                
        except Exception as e:
            print(f"[HARDWARE EXCEPTION] Connection lost during DAC send: {e}")
            trigger_recovery()
            
        fig.canvas.draw_idle()

    send_dac_btn.on_clicked(on_send_dac_clicked)

    def perform_usb_read():
        with state['lock']:
            currently_recovering = state['recovering']
        if currently_recovering:
            return

        if state['rx_buf'] is None:
            return

        active_labels = [
            label.get_text()
            for label, active in zip(hw_checkboxes.labels, hw_checkboxes.get_status())
            if active
        ]
        
        status_msg = []
        for ep_label in state['ep_labels']:
            if ep_label not in active_labels:
                continue
            
            ep = state['ep_dict'].get(ep_label)
            if not ep:
                continue

            all_raw_data = []
            total_bytes_read = 0
            rx_buf = state['rx_buf']

            try:
                for _ in range(state['num_chunks']):
                    success, rx_buf_out, bytes_read = ep.XferData(rx_buf, state['chunk_size'])
                    if success and bytes_read > 0:
                        chunk_arr = np.fromiter(rx_buf_out, dtype=np.uint8, count=bytes_read)
                        all_raw_data.append(chunk_arr)
                        total_bytes_read += bytes_read
                        if bytes_read < state['chunk_size']:
                            break
                    else:
                        break 
            except Exception:
                trigger_recovery()
                return
            
            if total_bytes_read > 0:
                raw_data_8 = np.concatenate(all_raw_data)
                
                if total_bytes_read < bytes_to_read_total:
                    raw_data_8 = np.pad(raw_data_8, (0, bytes_to_read_total - total_bytes_read), constant_values=0)
                    
                raw_data_8 = raw_data_8[:bytes_to_read_total]
                
                if ep_label == '0x81':
                    raw_float = raw_data_8.astype(float)
                    
                    valid_bytes = total_bytes_read
                    if valid_bytes < bytes_to_read_total:
                        raw_float[valid_bytes:] = np.nan
                    
                    if '0x81_L' in lines:
                        lines['0x81_L'].set_ydata(raw_float[0::2])
                    if '0x81_U' in lines:
                        lines['0x81_U'].set_ydata(raw_float[1::2])
                        
                elif ep_label == '0x82':
                    data_16bit = raw_data_8.view(np.uint16).astype(float)
                    
                    valid_words = total_bytes_read // 2
                    if valid_words < samples_per_adc:
                        data_16bit[valid_words:] = np.nan
                    
                    if '0x82' in lines:
                        lines['0x82'].set_ydata(data_16bit)
                    
                status_msg.append(f"{ep_label}: {total_bytes_read}B")
            else:
                status_msg.append(f"{ep_label}: Timeout")

        with state['lock']:
            currently_recovering = state['recovering']
        if status_msg and not currently_recovering:
            status_text.set_text(" | ".join(status_msg))
            status_text.set_color("red" if "Timeout" in status_text.get_text() else "green")
            fig.canvas.draw_idle()


    def on_single_read_clicked(event):
        if not state['continuous_mode']:
            perform_usb_read()

    def on_cont_clicked(event):
        with state['lock']:
            currently_recovering = state['recovering']
        if currently_recovering:
            return
        
        state['continuous_mode'] = not state['continuous_mode']
        if state['continuous_mode']:
            cont_btn.label.set_text('Stop Continuous')
            cont_btn.color = 'salmon'
        else:
            cont_btn.label.set_text('Continuous Read')
            cont_btn.color = 'lightgreen'
        fig.canvas.draw_idle()

    read_btn.on_clicked(on_single_read_clicked)
    cont_btn.on_clicked(on_cont_clicked)

    def background_task_tick():
        with state['lock']:
            currently_recovering = state['recovering']
            recovery_msg         = state['recovery_msg']
            new_device           = state['new_device']

        if currently_recovering:
            if status_text.get_text() != recovery_msg:
                status_text.set_text(recovery_msg)
                color = "red" if "Searching" in recovery_msg else "orange"
                status_text.set_color(color)
                fig.canvas.draw_idle()
            return

        if new_device is not None:
            with state['lock']:
                state['new_device'] = None
            state['device'] = new_device
            bind_endpoints()
            
            # Instantly sync LEDs and Coupling to match GUI state upon connection
            sync_leds_with_channels()
            sync_coupling_state()
            sync_ch34_state()

            status_text.set_text("System Ready")
            status_text.set_color("green")
            fig.canvas.draw_idle()

        if state['continuous_mode']: 
            perform_usb_read()

    bg_timer = fig.canvas.new_timer(interval=50)
    bg_timer.add_callback(background_task_tick)
    bg_timer.start()

    print("\n>>> GUI launched. Disconnects are handled entirely in the background. <<<")
    plt.show()

# ==============================================================================
# INITIAL STARTUP SCRIPT
# ==============================================================================
def block_until_hardware_ready():
    print("--- FX3 & FPGA DAQ Testing Suite ---")
    print("Waiting for Hardware connection...")
    
    while True:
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
        
        time.sleep(1)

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
        success, _, _ = ctrl_ep.XferData(tx_ctrl_buf, 0)
        return success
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
        success, _, _ = ctrl_ep.XferData(tx_ctrl_buf, 0)
        return success
    except Exception as e:
        print(f"Coupling Control Failed: {e}")
        return False


def main():
    device = block_until_hardware_ready()
    # 4096 words requested!
    interactive_hybrid_read(device, samples_per_adc=4096) 

if __name__ == "__main__":
    main()