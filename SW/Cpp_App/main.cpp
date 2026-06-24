#include <windows.h>
#include <iostream>
#include <vector>
#include <thread>
#include <mutex>
#include <queue>
#include "CyAPI.h"
#include "mongoose.h"

// The FX3 Vendor ID and Product ID
#define VENDOR_ID 0x04B4
#define PRODUCT_ID 0x00F1

// USB Endpoint for ADC A Stream
#define IN_ENDPOINT 0x81

// Configuration for Overlapped I/O
const int XFER_SIZE = 65536;    // 64 KB per transfer
const int QUEUE_SIZE = 32;      // 32 overlapping buffers

// Thread-safe data queue
std::mutex data_mutex;
std::queue<std::vector<uint8_t>> data_queue;
const size_t MAX_QUEUE_ELEMENTS = 100; 

// Track connected WebSocket clients
std::vector<struct mg_connection *> ws_clients;

// USB Acquisition Thread
void UsbThread() {
    CCyUSBDevice *USBDevice = new CCyUSBDevice(NULL, CYUSBDRV_GUID, true);
    
    if (USBDevice->DeviceCount() == 0) {
        std::cerr << "Error: No Cypress USB devices found.\n";
        delete USBDevice;
        return;
    }

    bool deviceFound = false;
    for (int i = 0; i < USBDevice->DeviceCount(); i++) {
        USBDevice->Open(i);
        if (USBDevice->VendorID == VENDOR_ID && USBDevice->ProductID == PRODUCT_ID) {
            deviceFound = true;
            break;
        }
    }

    if (!deviceFound) {
        std::cerr << "Error: Bedo Scope FX3 device not found.\n";
        delete USBDevice;
        return;
    }

    CCyUSBEndPoint *inEndPt = USBDevice->EndPointOf(IN_ENDPOINT);
    if (!inEndPt) {
        std::cerr << "Error: Endpoint 0x81 not found.\n";
        delete USBDevice;
        return;
    }

    inEndPt->TimeOut = 1000; 
    std::cout << "[USB] Streaming Engine Started. Connected to FX3.\n";

    PUCHAR *buffers = new PUCHAR[QUEUE_SIZE];
    OVERLAPPED *inOvLap = new OVERLAPPED[QUEUE_SIZE];
    PUCHAR *contexts = new PUCHAR[QUEUE_SIZE];

    for (int i = 0; i < QUEUE_SIZE; i++) {
        buffers[i] = new UCHAR[XFER_SIZE];
        memset(&inOvLap[i], 0, sizeof(OVERLAPPED));
        inOvLap[i].hEvent = CreateEvent(NULL, false, false, NULL);
        contexts[i] = inEndPt->BeginDataXfer(buffers[i], XFER_SIZE, &inOvLap[i]);
    }

    long long totalBytesRead = 0;
    DWORD lastTick = GetTickCount();

    while (true) {
        for (int i = 0; i < QUEUE_SIZE; i++) {
            LONG length = XFER_SIZE;
            if (inEndPt->WaitForXfer(&inOvLap[i], 1000)) {
                bool success = inEndPt->FinishDataXfer(buffers[i], length, &inOvLap[i], contexts[i]);
                if (success && length > 0) {
                    totalBytesRead += length;

                    // Decimation: To prevent killing the web browser, we don't send 100MB/s directly.
                    // We extract a small 4096-byte (2048 sample) chunk from this 64KB block to send to the UI.
                    std::vector<uint8_t> chunk(buffers[i], buffers[i] + 4096);
                    
                    {
                        std::lock_guard<std::mutex> lock(data_mutex);
                        // Prevent memory leak if UI is slow
                        if (data_queue.size() < MAX_QUEUE_ELEMENTS) {
                            data_queue.push(chunk);
                        }
                    }
                }
                contexts[i] = inEndPt->BeginDataXfer(buffers[i], XFER_SIZE, &inOvLap[i]);
            }
            else {
                inEndPt->FinishDataXfer(buffers[i], length, &inOvLap[i], contexts[i]);
                contexts[i] = inEndPt->BeginDataXfer(buffers[i], XFER_SIZE, &inOvLap[i]);
            }
        }

        DWORD now = GetTickCount();
        if (now - lastTick >= 1000) {
            std::cout << "[USB] Data Rate: " << (totalBytesRead / 1024 / 1024) << " MB/s\n";
            totalBytesRead = 0;
            lastTick = now;
        }
    }
}

// Mongoose Event Handler
static void ev_handler(struct mg_connection *c, int ev, void *ev_data, void *fn_data) {
    if (ev == MG_EV_WS_OPEN) {
        std::cout << "[WS] Client Connected\n";
        ws_clients.push_back(c);
    } else if (ev == MG_EV_CLOSE) {
        auto it = std::find(ws_clients.begin(), ws_clients.end(), c);
        if (it != ws_clients.end()) {
            std::cout << "[WS] Client Disconnected\n";
            ws_clients.erase(it);
        }
    } else if (ev == MG_EV_HTTP_MSG) {
        struct mg_http_message *hm = (struct mg_http_message *) ev_data;
        if (mg_http_match_uri(hm, "/ws")) {
            mg_ws_upgrade(c, hm, NULL);
        }
    }
}

int main() {
    std::cout << "==========================================\n";
    std::cout << " Bedo Scope - Full Stack C++ Backend      \n";
    std::cout << "==========================================\n\n";

    // Launch USB thread
    std::thread usb_thread(UsbThread);

    // Initialize Mongoose Server
    struct mg_mgr mgr;
    mg_mgr_init(&mgr);
    mg_http_listen(&mgr, "ws://localhost:8080", ev_handler, NULL);
    std::cout << "[SERVER] WebSocket running on ws://localhost:8080/ws\n";

    // Mongoose Event Loop
    while (true) {
        mg_mgr_poll(&mgr, 1);

        std::vector<uint8_t> chunk;
        bool has_data = false;

        {
            std::lock_guard<std::mutex> lock(data_mutex);
            if (!data_queue.empty()) {
                chunk = std::move(data_queue.front());
                data_queue.pop();
                has_data = true;
            }
        }

        // Send data to all connected clients
        if (has_data && !ws_clients.empty()) {
            for (struct mg_connection *c : ws_clients) {
                mg_ws_send(c, chunk.data(), chunk.size(), WEBSOCKET_OP_BINARY);
            }
        }
    }

    mg_mgr_free(&mgr);
    usb_thread.join();
    return 0;
}
