# Lab 09 – Async FIFO with Flow-Control Back-Pressure

Joint project with **Yuval Zecharia**.

This lab continues Lab 08: a 256×256 RGB image is stored in on-chip ROM (Block RAM) on a **Nexys A7-100T** and sent to the PC over UART with **RTS/CTS flow control**.
The synchronous FIFO between the ROM and the UART TX is replaced by an **asynchronous FIFO**, so the write side (ROM) and the read side (UART) can run on two independent clocks. All clock-domain crossings are made safe, and the FIFO depth and thresholds are derived from the burst size and the synchronizer latency.

![chip_top block diagram](images/lab9_chip_top.png)

## Features

- **Async FIFO** – 8 × 24-bit, LUT RAM, Gray-coded pointers with a 2-FF synchronizer per bit; `full`, `empty`, `almost_full`, `almost_empty`; separate `w_internal_err` / `r_internal_err`.
- **Depth and thresholds by calculation** – burst of 4 pixels per ROM word, read side 1 pixel per 4 cycles, worst-case `almost_empty` round trip of 10 cycles → `DEPTH = 8`, `ae_level = 3`, `af_thresh = 5`.
- **Clock-domain crossings** – `comb_synchronizer` (source FF + 2 FF) for the flags, a **4-phase handshake** for the FIFO `clear`, and a `reset_sync` per domain (asynchronous assert, synchronous release).
- **Write path** – ROM counter, `buffer_control` and `pixel_buffer` in one block; loads from `almost_empty` until `almost_full` (LOAD / WAIT hysteresis).
- **Parser / classifier split** – a combinational parser that flags illegal packets (`parser_err` in `IMG RGF`) and a sampled classifier that holds the last valid message.
- **UART RX** – `rx_phy` rolled back to the 16-slots-per-bit version, sampling in the middle of the bit.
- **Register files** – `IMG RGF` (status, start, transfer monitor, errors) and `FIFO RGF` (live flags, thresholds, sticky errors).

## Verification

Simulated in **TraceSim SPV** with the `SIM` define (32 clocks per bit, 4×4 image). Each new testbench was also run against an intentional bug in its DUT, to make sure it catches it.

| Testbench | DUT | Environment | Result |
|---|---|---|---|
| `tb_async_fifo` | async_fifo_top | 2 interfaces, 2 drivers, 2 monitors, scoreboard (queue), 2 covergroups, SVA (bind) | Pass |
| `tb_handshake` | handshake | tasks, counters, 2 SVA, 4 clock ratios | Pass |
| `tb_reset_sync` | reset_sync | directed checks, 1 SVA | Pass |
| `synchronizer_TB` | synchronizer, comb_synchronizer | directed latency checks, 1 SVA, coverage | Pass |
| `pulse_sync_TB` | pulse_sync | pulse counters in both directions, 2 SVA, coverage | Pass |
| `write_path_TB` | write_path | FIFO level model, expected pixels from the `.mem` files, 3 SVA, coverage | Pass |
| `tb_bin2grey` / `tb_grey2bin` | bin2grey / grey2bin | all 32 codes against a reference function | Pass |
| `tb_rx_phy` | rx_phy | frame tasks, 2 SVA | Pass |
| `tb_chip_top` | chip_top | UART driver, monitor, 2 mailboxes, scoreboard | Pass |

The Lab 08 testbenches (`tb_parser`, `tb_img_rgf`, `tx_mac_TB`, `sequencer_TB`, `fifo_rgf_TB`, …) were updated for the new interfaces and pass.

## Implementation (xc7a100tcsg324-1)

| | Result |
|---|---|
| Timing @ 100 MHz | WNS +1.022 ns, WHS +0.035 ns – met |
| LUT / FF | 535 / 545 |
| Block RAM (RAMB36) | 48 (35.6%) |
| LUT RAM (FIFO storage) | 16 |
| Lint | 0 violations |
| DRC | 20 × REQP-1839, 1 × CHECK-3 – explained in the report (the BRAM is a ROM) |

## Board Test

The full image (65,536 pixels, 1,048,576 bytes) was received on the PC at **1 Mbps** in **10.5 s** (10.497 s calculated) with **0 wrong pixels**.

![Received image](images/image.png)

## Repository Structure

```
Lab09-Async-FIFO-Flow-Control-Back-Pressure/
├── lab_9_async_fifo.srcs/
│   ├── sources_1/new/   # RTL (SystemVerilog), CDC/ and async_fifo/ blocks, ROM .mem files
│   ├── sim_1/new/       # testbenches
│   └── constrs_1/new/   # Nexys A7-100T XDC
├── scripts/             # PC-side Python receiver (pyserial)
├── images/              # block diagram, received image
└── docs/                # full lab report (PDF), register map (xlsx)
```

## How to Run

- **Simulation:** compile with `+define+SIM`, and run from a folder that has the `*_sim.mem` files.
- **Build:** add the sources and the XDC to a Vivado project for `xc7a100tcsg324-1`, top module `chip_top`.
- **Board:** program the bitstream, then run `scripts/uart_img.py` with the board's COM port.

## Tools

Vivado 2025.1 · TraceSim SPV · SystemVerilog · Python (pyserial) · Digilent Nexys A7-100T
