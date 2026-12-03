# Lab 08 – Image Transfer over UART with FIFO Back-Pressure

Joint project with **Yuval Zecharia**.

A 256×256 RGB image is stored in on-chip ROM (Block RAM) on a **Nexys A7-100T** and sent to the PC over UART.
An 8-word FIFO sits between the ROM and the UART TX, and **RTS/CTS hardware flow control** provides back-pressure in both directions, so no pixel is lost even when the PC cannot keep up.

![chip_top block diagram](images/lab8_chip_top.png)

## Features

- **UART 1 Mbps, 8N1** – RX path (`rx_phy` → `rx_mac` → `parser`) and TX path (`tx_mac` → `tx_phy`), baud rate set in the package.
- **Image ROM** – 3 inferred BRAM ROMs (R, G, B), 16,384 × 32-bit words each, 4 pixels per word, loaded with `$readmemh`.
- **Show-ahead FIFO** – 8 × 24-bit, programmable `almost_full` / `almost_empty` thresholds.
- **Sequencer** – handles register read/write commands from the PC, reads the ROM into the FIFO (stops on `almost_full`), and builds the pixel messages `{R row, C col, P RGB}` for the TX.
- **Back-pressure** – `cts` from the PC stops the TX between bytes; `rts` tells the PC not to send while an image or a read reply is being sent.
- **Two register files** on a shared RGF bus:
  - `IMG RGF` – image status, start, transfer monitor (`busy`, `complete`, `error`, `col_cnt`, `row_cnt`).
  - `FIFO RGF` – live flags, thresholds (with legal-value check), sticky R0C errors.
- **Reset synchronizer** (async assert, sync deassert) and 2-FF synchronizers on `rx` and `cts`.

## Verification

Six class-based SystemVerilog testbenches (interfaces with clocking blocks, driver / monitor / scoreboard, mailboxes, queues, SVA):

| Testbench | DUT | Environment | Result |
|---|---|---|---|
| `tb_fifo` | fifo | driver, monitor, mailbox, scoreboard (queue model) | Pass |
| `fifo_rgf_TB` | fifo_rgf | RGF bus driver + monitor, directed checks, 1 SVA | Pass |
| `tb_img_rgf` | img_rgf | RGF bus driver + monitor, side driver + monitor | Pass |
| `tx_mac_TB` | tx_mac | tx_phy model, queue of sent bytes, SVA | Pass |
| `sequencer_TB` | sequencer | parser driver, TX responder, FIFO model, 3 SVA | Pass |
| `tb_chip_top` | chip_top | UART driver, monitor, 2 mailboxes, scoreboard | Pass |

Each testbench was also checked with an intentional bug in the DUT, to make sure it catches it.

## Implementation (xc7a100tcsg324-1)

| | Result |
|---|---|
| Timing @ 100 MHz | WNS +1.072 ns, WHS +0.055 ns – met |
| LUT / FF | 497 / 947 |
| Block RAM (RAMB36) | 48 (35.6%) |
| Lint / DRC / Methodology | 0 violations / 0 / 0 |

## Board Test

The full image (65,536 pixels, 1,048,576 bytes) was received on the PC with **0 wrong pixels**:

![Received image](images/image.png)

| Baud | Flow control | Time | Result |
|---|---|---|---|
| 1 Mbps | off / RTS-CTS | 10.5 s | 5/5 pass |
| 5 Mbps | off | 2.1 s | 4/5 pass (bytes lost) |
| 5 Mbps | RTS-CTS | 2.1 s | 5/5 pass |
| 8 Mbps | off | 1.27 s | 2/6 pass (bytes lost) |
| 8 Mbps | RTS-CTS | 1.27 s | 5/5 pass |
| 12 Mbps | RTS-CTS | 0.85 s | 5/5 pass |

Without flow control the PC drops bytes at high baud rates; with RTS/CTS back-pressure the transfer is lossless up to 12 Mbps.

## Repository Structure

```
Lab08-Image-UART-FIFO-Back-Pressure/
├── lab_8.srcs/
│   ├── sources_1/new/   # RTL (SystemVerilog) + ROM .mem files
│   ├── sim_1/new/       # testbenches, one folder per DUT
│   └── constrs_1/new/   # Nexys A7-100T XDC
├── scripts/             # PC-side Python receiver (pyserial)
├── images/              # block diagram, received image
├── docs/                # full lab report (PDF), register map (xlsx)
└── build.tcl            # batch lint + synthesis + implementation + bitstream
```

## How to Run

- **Build:** in the Vivado Tcl console, `source build.tcl` (reports and bitstream go to `reports/`).
- **Board:** program the bitstream, then run the receiver script from `scripts/` with the board's COM port.

## Tools

Vivado 2025.1 · SystemVerilog · Python (pyserial) · Digilent Nexys A7-100T
