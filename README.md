# MAC Engine for Edge AI — Parameterized 16-bit MAC with 3×3 Convolution FSM

A synthesizable Verilog **Multiply-Accumulate (MAC) accelerator** that performs
**3×3 spatial convolution** — the core inner loop of CNN feature extraction and
classic image filtering. The datapath is parameterized by operand width, and a
custom **Finite State Machine** sequences the nine memory reads required for one
output pixel.

> Designed as a self-contained, directly-simulatable RTL project for edge-AI /
> DSP hardware acceleration.

---

## Features

- **Parameterized 16-bit signed MAC unit** (`DATA_WIDTH`, `ACC_WIDTH` configurable — same RTL serves 8/16/32-bit datapaths).
- **Full-precision accumulator with guard bits** so all nine partial products sum without overflow.
- **Custom 3-state FSM** (`IDLE → LOAD → DONE`) that drives one pixel/weight read per cycle for exactly nine taps, then pulses `done`.
- **Self-checking testbench** with a software-computed golden reference, covering signed/negative kernels (e.g. Sobel), the identity kernel, and reset behaviour.
- **Single-cycle-per-tap throughput** — one full 3×3 convolution completes in 9 accumulate cycles.

---

## Repository Structure

| File | Description |
|------|-------------|
| `mac_engine.v` | Parameterized signed MAC datapath (`acc += a*b`). |
| `conv_fsm.v` | FSM that sequences the 9 reads for one 3×3 window. |
| `mac_conv_top.v` | Top-level integration: FSM + MAC + 3×3 pixel/kernel memories. |
| `mac_test.v` | Self-checking testbench with golden-model comparison. |
| `LICENSE` | MIT license. |

---

## Architecture

```
                 start
                   │
            ┌──────▼───────┐   pix_addr / wt_addr   ┌─────────────┐
            │   conv_fsm   ├───────────────────────▶│  3x3  ROMs  │
            │ IDLE→LOAD→DONE│                        │ pixel + kern│
            └──────┬───────┘                         └──────┬──────┘
                   │ mac_en / mac_clr          a, b        │
                   │                                       ▼
                   │                              ┌─────────────────┐
                   └─────────────────────────────▶│   mac_engine    │
                                                  │  acc += a * b   │
                                                  └────────┬────────┘
                                                           ▼
                                                       conv_out
```

The FSM walks a tap counter `0…8`. On each `LOAD` cycle it presents the tap
index as both the pixel and kernel address, asserts `mac_en`, and asserts
`mac_clr` on tap 0 to start a fresh accumulation. After the ninth tap it enters
`DONE` and pulses `done`; `conv_out` then holds the convolved result.

---

## Getting Started

Requires [Icarus Verilog](http://iverilog.icarus.com/) and (optionally)
[GTKWave](http://gtkwave.sourceforge.net/).

```bash
# Compile
iverilog -o mac_sim mac_engine.v conv_fsm.v mac_conv_top.v mac_test.v

# Run
vvp mac_sim

# View waveforms (optional)
gtkwave mac.vcd
```

Expected output:

```
PASS [reset]: accumulator cleared
PASS [sobel_gy]: conv_out = ...
PASS [identity]: conv_out = 42
PASS [all_negative]: conv_out = ...

==== ALL TESTS PASSED ====
```

---

## Parameterization

Override widths at instantiation to retarget the datapath:

```verilog
mac_conv_top #(
    .DATA_WIDTH (8),     // 8-bit operands (e.g. quantized INT8 inference)
    .ACC_WIDTH  (24)
) u_dut ( ... );
```

---

## Possible Extensions

- Replace the pixel ROM with a **line-buffer / sliding-window** front end to stream a full image.
- Add a **pipelined multiplier** stage to raise clock frequency.
- Vectorize to a **MAC array (systolic)** for multi-channel convolution.
- Add **saturating / rounding** logic on the accumulator output.

---

## License

Released under the MIT License — see [`LICENSE`](LICENSE).
