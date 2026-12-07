# Chip Design & Verification Labs

Lab projects from the **Google x NVIDIA Chip Design & Verification** program at Reichman University (AI Tech School). Each lab is designed top-down, written in Verilog / SystemVerilog, simulated in Vivado, and tested on a **Digilent Nexys A7** board.

| Lab | Topic | Key concepts |
|-----|-------|--------------|
| [Lab02](Lab02-8bit-Adder-Beh-vs-Str) | 8-bit adder | Behavioral vs. structural modeling, hierarchical design |
| [Lab03](Lab03-7Segment-Controller) | 7-segment display controller | Time-multiplexed display, decoder, refresh counter |
| [Lab04](Lab04-UART-TX-Controller) | UART transmitter | FSM, baud-rate generation, serial framing (start / data / stop bits) |
| [Lab05](Lab05-UART-TRX-Controller) | UART transceiver (TX + RX) | RX 16x oversampling, PHY/MAC split, message parsing, SystemVerilog, self-checking testbenches |
| [Lab07](Lab07-Register-Files-and-DDS-PWM) | Control register files + DDS for PWM | Register files over UART (read / write), address decode, counters, sw reset and enable, DDS patterns, joint project |
| [Lab08](Lab08-Image-UART-FIFO-Back-Pressure) | Image transfer over UART with FIFO back-pressure | ROM image in Block RAM, show-ahead FIFO with programmable thresholds, RTS/CTS flow control, sequencer, class-based SV testbenches with SVA, board test up to 12 Mbps, joint project |
| [Lab09](Lab09-Async-FIFO-Flow-Control-Back-Pressure) | Async FIFO with flow-control back-pressure | Gray-code async FIFO, CDC (2-FF synchronizers, 4-phase handshake, reset sync per domain), FIFO depth and threshold calculation, write-path hysteresis, parser / classifier split, SVA and coverage, joint project |

## Tools

Verilog · SystemVerilog · Vivado (synthesis, implementation, xsim) · TraceSim SPV · Python (pyserial) · Nexys A7-100T

## Structure

Each lab folder contains its RTL sources, testbenches, constraints file, and (where available) simulation screenshots and a lab report.
