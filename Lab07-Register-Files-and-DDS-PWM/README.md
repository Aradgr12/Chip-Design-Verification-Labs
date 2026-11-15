# Lab 07 - Control Register Files and a DDS for PWM

Extends the Lab 06 RGB PWM controller (Nexys A7-100T) with **four register files (RGF)** that the PC writes and reads over UART at **57600 bps**, and a **DDS** that drives the RGB LEDs with animated patterns. Written in **SystemVerilog** (packages, structs, generate).

Joint project with **Yuval Zecharia**. My part: the **CNT RGF** (packet and message counters), the **SYS RGF** (software reset and chip enable) and their integration in `chip_top`.

## Messages

| Message | Format | Direction |
|---|---|---|
| Write | `{W A2 A1 A0 , V 00 D3 D2 , V 00 D1 D0}` - 24-bit address, 32-bit data | PC -> FPGA |
| Read request | `{R A2 A1 A0}` | PC -> FPGA |
| Read response | `{R A2 A1 A0 , V 00 D3 D2 , V 00 D1 D0}` | FPGA -> PC |
| Pixel | `{Rddd,Gddd,Bddd}` - sRGB, 0..255 | PC -> FPGA |
| LED select | `{L016}` / `{L017}` | PC -> FPGA |

The upper address byte `A2` selects the RGF, the two lower bytes are the register offset.

## Register map

| A2 | RGF | Registers (offset) |
|---|---|---|
| 0x00 | `led_rgf` | `led_ctrl` (0x0) - select, power, CIE per LED; `led_pattern` (0x4) - static / breath / rainbow; `led16_value`, `led17_value` (0x8, 0xC); `led_status` (0x10, R0C) |
| 0x01 | `pwm_rgf` | `pwm_cfg` (0x0) - sweep_time, time_slots; `red/green/blue_pwm_ctrl` (0x4..0xC) - DDS freq, magnitude, phase; `pwm_status` (0x10, R0C) |
| 0x02 | `cnt_rgf` | `rx_packet`, `tx_packet`, `color_msg`, `config_msg` (0x0..0xC, RO, 32 bit); `cnt_status` (0x10, R0C) |
| 0x03 | `sys_rgf` | `sys_ctrl` (0x0) - `reset` (WO, one-clock pulse), `en` (RW, default 1); `sys_status` (0x4, R0C) - `msb_addr_err`, `addr_err` |

Every RGF has a status register whose `addr_err` flag is set by an access to an offset with no register and cleared when the status is read. An `A2` with no RGF sets `sys_status.msb_addr_err` and gets no answer.

## Architecture

![block diagram](images/block_diagram.png)

| Block | Role |
|---|---|
| `rx_phy`, `rx_mac`, `parser` | UART RX: bits -> bytes -> one decoded message (type, address, data) |
| `reg_interconnect` | message -> RGF bus (`wen`, `ren`, `addr`, `wdata`, `cs_one_hot`); selects `rdata` for the read response |
| `led_rgf`, `pwm_rgf`, `cnt_rgf`, `sys_rgf` | the four register files |
| `tx_mac`, `tx_phy` | read response, 16 bytes, back to the PC |
| `selector`, `display_ctrl` | buttons edit the pixel, 8-digit display shows the selected LED and pixel |
| `led_src_mux` | per LED: off, gamma, gamma + CIE, or the DDS output |
| `dds_cluster` | three DDS channels (R, G, B), 512-entry wave table |
| `scale_cluster`, `pwm_cluster` | scale to the PWM window and drive the six RGB pins |

## Design decisions

- **Software reset:** `chip_top` combines the button reset with the `sw_rst` pulse for every block except `sys_rgf` and the debouncers. `sys_rgf` stays on the button reset, so the pulse lasts a full clock and `en` survives the reset.
- **Chip enable:** `en = 0` gates the LEDs, the display and the buttons in `chip_top`. RX, parser, the RGFs and TX keep running, so the PC can always read registers and turn the chip back on.
- **Counters:** every valid packet is counted by `rx_packet` and by exactly one of `color_msg` / `config_msg`, so the two always add up to `rx_packet`. `tx_packet` counts completed read responses (`tx_msg_sent` from `tx_mac`).
- **PWM window:** `sweep_time` slots of `time_slots` clocks each. Default 1024 x 1 -> 10.24 us, 97.66 kHz.
- **DDS:** 17-bit phase accumulator (9-bit table index + 8-bit fraction), incremented by `freq` once per PWM period. Breath uses the red settings on all three channels, rainbow uses the red frequency with phases 0 / 171 / 341.
- **RX sampling:** one counter per bit (0..1735) sampled in the middle; the start bit is checked at three points and `done` rises only with a stop bit of 1.

## Simulation

25 self-checking testbenches, all passing (`TEST PASSED`, no `Error` in the log). Each one was also run once with a deliberate bug in the DUT to make sure the checks fail.

| Area | Testbenches |
|---|---|
| UART RX | `tb_rx_phy`, `tb_rx_mac`, `tb_parser` |
| Register files | `tb_reg_interconnect`, `tb_led_rgf`, `tb_pwm_rgf`, `tb_cnt_rgf`, `tb_sys_rgf` |
| LED path | `tb_gemma_correction`, `tb_cie_scailing`, `tb_dds_single_ch`, `tb_dds_cluster`, `tb_led_src_mux`, `tb_scaler`, `tb_pwm`, `tb_pwm_cluster` |
| UART TX | `tb_tx_mac`, `tb_tx_phy`, `tb_baud_gen` |
| Buttons / display | `tb_debounce`, `tb_debounce_cluster`, `tb_selector`, `tb_display_ctrl`, `tb_seven_segment` |
| Top level | `tb_chip_top` - writes and reads registers over UART, counters, address errors, enable, sw reset |

**Counters RGF**

![cnt_rgf](images/sim/tb_cnt_rgf.png)

**System RGF - enable and the one-clock sw reset pulse**

![sys_rgf](images/sim/tb_sys_rgf.png)

**Top level - en = 0 turns the outputs off while a read is still answered on TX**

![enable](images/sim/tb_chip_top_enable.png)

**Top level - sw reset clears the counters and the other RGFs, en stays 1**

![sw reset](images/sim/tb_chip_top_sw_reset.png)

More waveforms are in [`images/sim`](images/sim).

## Synthesis and implementation

| Item | Result |
|---|---|
| Lint / Elaborated DRC | 0 violations |
| Timing @ 100 MHz | setup WNS +0.254 ns, hold WHS +0.148 ns - met |
| Flip-flops | 1044 (0.82%) |
| LUTs | 1898 (2.99%) |
| DSP48E1 | 6 (scalers) |
| Bitstream | 0 errors, 0 critical warnings |

## Board test

Messages were sent with `scripts/uart_demo.py`, and every write was checked by reading the register back.

| # | Sent from the PC | Result |
|---|---|---|
| 1-3 | pixels to LED16 / LED17, `{L016}` / `{L017}` | each pixel changes only the selected LED |
| 4-5 | white on both, `LED_CTRL` CIE bits | CIE changes the colour balance per LED |
| 6-7 | dim white, orange / purple | gamma + CIE on both LEDs |
| 8 | `LED_CTRL` power bits | each LED turns off on its own |
| 9 | `LED_PATTERN = 1` (breath) | both LEDs breathe, about 2 s per cycle |
| 10-11 | `LED_PATTERN = 2` (rainbow), LED16 power off | colours cycle, the power bit beats the pattern |
| 12 | `LED_PATTERN = 0` | back to the static colours |

| Static colours | CIE on / off |
|---|---|
| ![](images/board/02_static_colors.png) | ![](images/board/03_white_cie.png) |

| Breath | Rainbow |
|---|---|
| ![](images/board/06_breath.png) | ![](images/board/07_rainbow_and_static.png) |

All board photos are in [`images/board`](images/board). The full report (Hebrew) is in [`docs/Lab7_Report.pdf`](docs/Lab7_Report.pdf).

## Folder structure

```
rtl/          design sources, packages (lab7_pkg, led/pwm/cnt/sys_rgf_pkg), lab7_definitions.svh, wave tables
tb/           self-checking testbenches (define SIM for the short simulation constants)
constraints/  NexysA7-100T_Master.xdc
scripts/      uart_demo.py (board test), gen_sin_values.py (wave table)
images/       block diagram, simulation waveforms, board photos
reports/      bitstream and the Vivado report summary
docs/         full lab report
```

## Tools
Vivado 2025.2, Nexys A7-100T (xc7a100tcsg324-1), Python + pyserial at 57600 8N1.
