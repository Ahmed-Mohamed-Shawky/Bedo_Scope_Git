# FPGA FLAG_A Stuck — Root Cause Analysis

## Your Observed Symptoms

| Symptom | FLAG_A State | `faddr[1:0]` Behavior |
|---------|-------------|----------------------|
| **Failure Mode A** | Stuck LOW (0) | Keeps cycling `00 → 01 → 10 → 00…` but no data transfers |
| **Failure Mode B** | Stuck HIGH (1) | Locked at `00`, never advances |

---

## Root Cause #1 — GPIF II FLAG_A Configuration (MOST LIKELY)

> [!CAUTION]
> **CTL[4] (FLAG_A) may NOT be reflecting the "Current Thread" DMA status.**

In [cyfxgpif2config.h](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/CY_WS/ConfigFpgaSlaveFifoSync/cyfxgpif2config.h), the CTRL_BUS_SELECT registers are:

```
Line 98:   0x00000000,  // CTL[0] — unassigned
Line 99:   0x00000000,  // CTL[1] — unassigned
Line 100:  0x00000000,  // CTL[2] — unassigned
Line 101:  0x00000000,  // CTL[3] — unassigned
Line 102:  0x00000018,  // CTL[4] — Function 0x18 (24)  ← This is FLAG_A
Line 103:  0x00000019,  // CTL[5] — Function 0x19 (25)
```

In the Cypress GPIF II function code table:
- `0x10`–`0x13` (16–19) = `DMA_RDY_TH0` through `DMA_RDY_TH3` (Thread-specific flags)
- `0x14`–`0x17` (20–23) = `DMA_WM_TH0` through `DMA_WM_TH3` (Thread-specific watermarks)
- **`0x18` (24) = `PARTIAL_FLAG`** — This is the **current-thread** partial flag (based on address lines)
- **`0x19` (25) = `FULL_FLAG`** — This is the **current-thread** full/empty flag

**Function 0x18 SHOULD be "current thread" aware**, meaning it should dynamically switch when `faddr` changes. However, there is a critical timing dependency:

### Why FLAG_A Gets "Stuck" Even With Current-Thread Mapping

The FX3's internal DMA engine has **pipeline latency** when switching threads. When the FPGA changes `faddr[1:0]`:

1. The FPGA asserts new address on the bus
2. The FX3 GPIF II state machine reads the new address
3. The FX3 internal DMA crossbar switches to the new socket
4. The DMA engine evaluates the new socket's buffer occupancy
5. The flag output updates on CTL[4]

**This entire chain takes 3–5 GPIF clock cycles** (at ~200MHz GPIF clock = 15–25ns). Your FSM waits 8 × 10ns = 80ns in `ST_WAIT_FLG`, which should be enough. **But there's a catch:**

If the DMA engine is mid-transfer on the previous socket (e.g., committing a buffer to USB), the flag update for the new socket can be **delayed beyond 8 PCLK cycles**. This is especially likely under heavy USB traffic.

### How This Explains Both Failure Modes

**Failure Mode A (FLAG_A stuck LOW, faddr cycling):**
1. The USB host falls behind on reading EP 0x81 (Socket 0 buffers fill up)
2. FLAG_A goes LOW when faddr=00 (correct — Socket 0 is full)
3. FSM switches to faddr=01, but the DMA engine is still "thinking" about Socket 0
4. FLAG_A hasn't updated yet, still shows LOW even though Socket 1 may have space
5. FSM sees LOW → switches to faddr=10, same problem
6. All three addresses see LOW → infinite cycling with no work done
7. Eventually the USB host reads and frees a Socket 0 buffer, but by that time all sockets are starved

**Failure Mode B (FLAG_A stuck HIGH, faddr stuck at 00):**
1. Socket 0 (EP 0x81) has buffer space — FLAG_A = HIGH
2. ADC FIFO 1 continuously fills (50MHz ADC → never empty)
3. FSM enters `ST_WRITE` for faddr=00
4. Both exit conditions fail indefinitely:
   - `!flag_ready` → Socket 0 is being drained by USB, stays HIGH
   - `fifo1_empty` → ADC keeps filling it, never empty
5. **FSM is permanently trapped in `ST_WRITE` at faddr=00**
6. EP 0x82 and EP 0x03 are completely starved

---

## Root Cause #2 — FPGA FSM Starvation (NO WRITE BUDGET)

> [!WARNING]
> **The `ST_WRITE` state has no maximum write count. It will monopolize a single endpoint indefinitely.**

Looking at [fx3_fifo_controller.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v) lines 176–192:

```verilog
ST_WRITE: begin
    if (do_read_1 || do_read_2) wrote_data <= 1'b1;

    if (faddr == 2'b00) begin
        if (!flag_ready)        state <= ST_SWITCH;     // Buffer full → switch
        else if (fifo1_empty)   state <= wrote_data ? ST_PKTEND : ST_SWITCH;
        // PROBLEM: If flag_ready=1 AND fifo1 not empty → stays here FOREVER
    end else if (faddr == 2'b01) begin
        if (!flag_ready)        state <= ST_SWITCH;
        else if (!bram_valid)   state <= wrote_data ? ST_PKTEND : ST_SWITCH;
        // PROBLEM: Once bram_valid=1, it NEVER goes false → stays here FOREVER
    end
end
```

**For faddr=00:** At 50MHz ADC rate, `fifo1_empty` is almost never true while FLAG_A stays HIGH. The FSM can write thousands of words continuously without ever giving faddr=01 or faddr=10 a turn.

**For faddr=01:** Once `bram_valid` is set (after the first DAC write fills the BRAM), the only exit is `!flag_ready`. If the USB host is actively reading EP 0x82, `flag_ready` stays HIGH, and the FSM is trapped here too.

**Fix:** Add a `write_budget` counter that limits each endpoint to a maximum number of writes (e.g., 512 words = 1024 bytes = one DMA buffer) before forcing a `ST_SWITCH`.

---

## Root Cause #3 — SLWR_N Race Condition (DMA Engine Crash)

> [!IMPORTANT]
> **The `slwr_n` signal is driven combinatorially from `flag_ready`, creating a 1-cycle race window where the FPGA can write into a FULL buffer.**

From [fx3_fifo_controller.v](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Vivado_2022.1_WS/BEDO_Scope_FPGA/BEDO_Scope_FPGA.srcs/sources_1/new/fx3_fifo_controller.v) line 132:

```verilog
slwr_n <= ~(do_read_1 | do_read_2);
// where do_read_1 = (flag_ready) && (state == ST_WRITE) && (faddr == 2'b00) && (!fifo1_empty)
```

**The race:**
1. Clock cycle N: FPGA writes word that fills the **last slot** in the FX3 DMA buffer
2. Clock cycle N+1: The FX3 detects its buffer is now full → starts updating FLAG_A to LOW
3. Clock cycle N+1: But the FPGA samples `flag_ready` BEFORE the physical pin changes (propagation delay)
4. Clock cycle N+1: FPGA sees `flag_ready` still HIGH → asserts `slwr_n` LOW → writes into a **FULL buffer**
5. **DMA Engine Error** → FX3 DMA channel may stall permanently → FLAG_A never updates again

This is the classic "write-after-full" race that crashes the FX3 DMA engine. Once crashed, FLAG_A becomes permanently stuck until a full USB reset.

---

## Root Cause #4 — Python USB Read Inefficiency (Contributing)

> [!NOTE]
> This doesn't directly cause the lockup but dramatically increases the probability of hitting Root Causes #1–#3.

From [PY_Test_Script.py](file:///c:/Shawky_Projects/Bedo_Scope_Git/SW/Python_Scripts/PY_Test_Script.py) lines 234–235:

```python
'chunk_size': 64,    # Only 64 bytes per XferData call!
'num_chunks': 32,    # 32 calls × 64B = only 2048B per endpoint per iteration
```

**Problems:**
- **64-byte chunks** require 32 system calls to read 2KB, each with kernel-mode overhead
- Total throughput is far below the ADC's data rate (50MHz × 2B = 100MB/s)
- The USB host's receive buffers fill up, causing the FX3 DMA buffers to back up
- This makes FLAG_A go LOW more frequently, triggering the starvation and race bugs

**Additionally**, the FX3 DMA buffer config is very thin:
```c
dmaCfg.size  = 1024;  // Only 1024 bytes per buffer
dmaCfg.count = 4;     // Only 4 buffers per channel = 4KB total
```

At 100MB/s ADC rate, 4KB fills in **~40 microseconds**. If the Python app can't drain data that fast, the buffers overflow.

---

## Summary — Interaction of All Root Causes

```mermaid
graph TD
    A["Python reads 64B chunks<br/>slow USB drain"] --> B["FX3 DMA buffers fill up<br/>(only 4KB per channel)"]
    B --> C["FLAG_A goes LOW<br/>for Socket 0"]
    C --> D{"FPGA sees FLAG_A=0"}
    D -->|"RC#1: Flag not<br/>current-thread"| E["FLAG_A shows Socket 0<br/>status for ALL faddr values"]
    E --> F["Failure Mode A:<br/>faddr cycles, no work done"]
    
    G["Socket 0 being drained<br/>by USB host"] --> H["FLAG_A stays HIGH"]
    H --> I{"FPGA at faddr=00<br/>in ST_WRITE"}
    I -->|"RC#2: No write<br/>budget limit"| J["ADC FIFO never empty +<br/>FLAG_A always HIGH"]
    J --> K["Failure Mode B:<br/>faddr stuck at 00"]
    
    L["RC#3: slwr_n race"] --> M["Write into full buffer"] --> N["FX3 DMA engine crash"] --> O["FLAG_A stuck permanently"]
```

---

## Recommended Fix Priority

| Priority | Fix | Where | Effort |
|----------|-----|-------|--------|
| **P0** | Add `write_budget` counter to `ST_WRITE` (max 512 words per slot) | `fx3_fifo_controller.v` | Small |
| **P0** | Register `flag_ready` through a 2-stage synchronizer before using it | `fx3_fifo_controller.v` | Small |
| **P1** | Verify GPIF II FLAG_A is "current thread" in GPIF Designer, re-export | `cyfxgpif2config.h` | Medium |
| **P1** | Increase Python `chunk_size` from 64 to 1024+ bytes | `PY_Test_Script.py` | Small |
| **P2** | Increase FX3 DMA buffer count from 4 to 8+ | `cyfxslfifosync.c` | Small |
| **P2** | Increase FX3 DMA buffer size from 1024 to 4096+ | `cyfxslfifosync.c` | Small |
