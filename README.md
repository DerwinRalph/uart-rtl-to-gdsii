# UART Controller: RTL to GDSII

A configurable UART controller written in Verilog and taken through the full open-source
OpenROAD flow to a routed GDSII layout on the Nangate45 PDK.

Built as my VLSI Design Laboratory project (21ECCC311L) at SRM IST. The design reached GDSII;
it was not fabricated.

![Final layout](images/layout.png)

## Design

- **Transmitter and receiver** with a programmable baud divisor (16-bit)
- **Configurable frame:** 5 to 8 data bits, even/odd/no parity, 1 or 2 stop bits
- **16-entry FIFOs** on both TX and RX (`uart_fifo`, 8 bits wide)
- **Error flags:** parity error, framing error, TX and RX FIFO overrun

| File | What it holds |
|---|---|
| `rtl/uart.v` | Top level: wires TX, RX and both FIFOs together |
| `rtl/uart_tx.v` | Transmitter state machine |
| `rtl/uart_rx.v` | Receiver state machine with parity and framing checks |
| `rtl/uart_fifo.v` | Parameterised synchronous FIFO |

## Results

| Metric | Result |
|---|---|
| Platform | Nangate45 |
| Clock | 20 ns (50 MHz) |
| Worst setup slack | +15.10 ns |
| Setup / hold violations | 0 / 0 |
| Slew, fanout, capacitance violations | 0 |
| Synthesized cell area | 4,233 µm² (2,083 cells) |
| Core area | 10,342 µm² |
| Final utilization | ~54% |
| Total power | 0.87 mW |
| Detailed-route DRC | Clean (0 violations) |

Full reports are in `reports/`, and the flow logs are in `logs/`.

## Verification

Four self-checking testbenches in `tb/`, all passing in Icarus Verilog:

| Testbench | Checks |
|---|---|
| `tb_uart_loopback.v` | TX to RX loopback across data, parity, stop-bit and baud settings |
| `tb_uart_fifo.v` | FIFO order, pointer wraparound, full and empty handling |
| `tb_uart_overrun.v` | TX and RX overrun detection, RX data kept in order |
| `tb_uart_errors.v` | Injected parity and framing errors are flagged |

```sh
iverilog -g2012 -o loopback.vvp rtl/*.v tb/tb_uart_loopback.v
vvp loopback.vvp
```

## Physical design flow

Run with [OpenROAD-flow-scripts](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts):
synthesis (Yosys), floorplan, placement, clock tree synthesis, global and detailed routing, and finishing.

Settings (`flow/config.mk`, `flow/constraint.sdc`):

- Core utilization target 40%, aspect ratio 1, placement density 0.60
- Clock uncertainty 0.2 ns, input and output delays 4 ns
- Hold slack margin 0.001 ns
- One change to the stock scripts: CTS `repair_timing_helper` buffer limit set to `-max_buffer_percent 100`

To rerun, copy `rtl/*.v` to `designs/src/uart/` and the two `flow/` files to
`designs/nangate45/uart/` inside OpenROAD-flow-scripts, then run
`make DESIGN_CONFIG=./designs/nangate45/uart/config.mk`.

| Placement | Clock tree | Routing |
|---|---|---|
| ![Placement](images/placement.png) | ![Clock tree](images/clock_tree.png) | ![Routing](images/routing.png) |

## Repository layout

```
rtl/      Verilog source
tb/       Testbenches
flow/     OpenROAD config and SDC constraints
reports/  Area, timing, CTS, routing and DRC reports
logs/     Flow logs
images/   Layout screenshots
gds/      Final GDSII (uart.gds)
```
