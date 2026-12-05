# Vedic Multiplier Adder-Architecture Benchmark

**Target Device:** Xilinx Virtex-7 `xc7vx485tffg1157-1`  
**Toolchain:** Vivado 2019.2 (Implemented Design Reports + Unconstrained Timing Analysis)

## 1. Executive Summary

Three recursively constructed (`2×2 → 4×4 → 8×8 → 16×16 → 32×32`) Urdhva Tiryagbhyam Vedic multipliers differing solely in their partial-product combining adders—**Ripple-Carry (RCA)**, **Carry-Lookahead (CLA)**, and **Carry-Save (CSA)**—were synthesized and implemented in Vivado.

Contrary to textbook ASIC expectations where CLA/CSA outperform RCA, **RCA is simultaneously the smallest, fastest, and lowest-power implementation on this FPGA fabric** because dedicated Xilinx carry-chain routing dominates LUT-spread lookahead/carry-save logic.

| Winner Category | Variant | Result |
|---|---|---|
| **Best Area** | RCA | **870 Slice LUTs** |
| **Best Timing** | RCA | **17.455 ns** total critical path |
| **Best Power** | RCA | **56.361 W** (vectorless relative estimate) |

## 2. Full Comparison Table

| Metric | RCA | CLA | CSA |
|---|---:|---:|---:|
| **Slice LUTs** | **870** | 1,987 | 2,118 |
| **Occupied Slices** | **279** | 576 | 605 |
| **Flip-Flops / DSP48** | 0 / 0 | 0 / 0 | 0 / 0 |
| **F7 / F8 Muxes** | 68 / 2 | — / — | — / — |
| **Bonded IOBs** | 128 | 128 | 128 |
| **Logic Delay** | 6.584 ns | 5.819 ns | **5.267 ns** |
| **Routing Delay** | **10.871 ns** (62%) | 20.028 ns (77%) | 24.558 ns (82%) |
| **Total Data Path Delay** | **17.455 ns** | 25.847 ns | 29.825 ns |
| **Total On-Chip Power** | **56.361 W** | 122.158 W | 138.264 W |
| **Dynamic Power** | **52.894 W** | 115.526 W | 131.632 W |
| **Static Power** | **3.467 W** | 6.632 W | 6.632 W |
| **Logic / Signal Power** | **5.097 W / 5.712 W** | 29.170 W / 28.744 W | 37.335 W / 36.601 W |

## 3. Why RCA Wins on FPGA Fabric

1. **Logic Delay vs. Routing Delay**: Logic delay decreases monotonically (`6.584 ns → 5.819 ns → 5.267 ns`), confirming adder theory. However, routing delay more than doubles (`10.871 ns → 20.028 ns → 24.558 ns`) due to extra LUTs in CLA generate/propagate trees and CSA carry-save + final merge stages.
2. **Design Consequence for the CNN Accelerator**: Based on this benchmark, all convolution and fully-connected engines (`conv1_engine_parallel`, `conv2_engine_parallel`, `fc_engine`, `cnn_top`) instantiate `mac8_rca` (`mult8x8_rca.v`).
3. **Methodology Note**: Unconstrained combinational timing (`report_timing -from [all_inputs] -to [all_outputs]`) shows `WNS = inf`; synchronous timing constraints for the clocked 8×8 MAC units are provided in [`constraints/mac8_timing.xdc`](../constraints/mac8_timing.xdc) (`100 MHz` / `10.000 ns` target clock).
