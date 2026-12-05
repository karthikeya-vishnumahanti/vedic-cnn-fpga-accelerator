# Vedic-Multiplier CNN FPGA Accelerator (AXI4-Lite / Zynq-7000)

[![Verify](https://github.com/karthikeya-vishnumahanti/vedic-cnn-fpga-accelerator/actions/workflows/verify.yml/badge.svg)](https://github.com/karthikeya-vishnumahanti/vedic-cnn-fpga-accelerator/actions/workflows/verify.yml)
[![Language: Verilog](https://img.shields.io/badge/HDL-Verilog--2001-blue.svg)](rtl/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

An end-to-end **8-bit fixed-point Convolutional Neural Network (CNN) hardware accelerator** in Verilog HDL powered by hierarchical **Urdhva Tiryagbhyam Vedic multipliers** and integrated as an **AXI4-Lite IP peripheral for Xilinx Zynq-7000 / Virtex-7 FPGAs**.

---

## Project Highlights

1. **Phase 1 — 32×32 Vedic Multiplier Adder Benchmark (`rtl/arithmetic/vedic_32x32/`)**  
   Evaluated Ripple-Carry (**RCA**), Carry-Lookahead (**CLA**), and Carry-Save (**CSA**) combining adders for recursively built `2×2 → 4×4 → 8×8 → 16×16 → 32×32` Urdhva Tiryagbhyam multipliers on Virtex-7 (`xc7vx485tffg1157-1`, Vivado 2019.2). **RCA achieved the best area (870 LUTs), best total delay (17.455 ns), and lowest power** due to FPGA carry-chain routing dominance.
2. **Phase 2 — Signed 8×8 Vedic MAC Units (`rtl/arithmetic/mac8/`)**  
   Two-stage pipelined signed `8×8 → 32`-bit MAC units (`mac8_rca`, `mac8_cla`, `mac8_csa`) constrained at **100 MHz** (`constraints/mac8_timing.xdc`).
3. **Phase 3 — Fused Fixed-Point CNN Inference Pipeline (`rtl/layers/`, `rtl/pipelines/`)**  
   Full `28×28` MNIST digit classifier (`Conv1 → ReLU → Pool1 → Rescale → Conv2 → ReLU → Pool2 → Rescale → FC1 → Rescale → FC2 → Rescale → FC3 → Argmax`) verified bit-for-bit against golden hardware vectors.
4. **Phase 4 — AXI4-Lite Slave Wrapper & Zynq-7000 SoC (`rtl/axi/`, `ip/`, `soc/`)**  
   Packaged IP (`cnn_axi_wrapper`, `component.xml`) with auto-incrementing pixel streaming (`0x08 IMG_DATA`), start/reset control (`0x00`), and sticky prediction readout (`0x04`), integrated into Zynq PS7 `M_AXI_GP0` (`0x4000_0000`).

---

## Repository Structure

```text
vedic-cnn-fpga-accelerator/
├── .github/workflows/
│   └── verify.yml                     # CI: pytest golden verification + Icarus Verilog sims
├── constraints/
│   └── mac8_timing.xdc                # 100 MHz synchronous clock & I/O constraints
├── docs/
│   ├── architecture.md                # Block diagram, MAC pipeline & layer hierarchy
│   ├── axi_register_map.md            # AXI4-Lite register specification & C driver snippet
│   ├── quantization_and_scaling.md    # Fixed-point int8/int32 & Q16 rescaling math
│   └── vedic_adder_benchmark.md       # Virtex-7 RCA vs CLA vs CSA benchmark report
├── ip/
│   └── cnn_axi_wrapper/               # Vivado IP-XACT package (component.xml, xgui Tcl)
├── reports/
│   ├── Vedic_Adder_Comparison_Report.pdf
│   └── vivado/                        # Vivado utilization & power reports (.rpt)
├── rtl/
│   ├── arithmetic/
│   │   ├── vedic_32x32/               # 32x32 RCA, CLA, CSA multipliers + 32-bit MAC
│   │   └── mac8/                      # Signed 8x8 Vedic MAC variants (RCA, CLA, CSA)
│   ├── layers/                        # Conv1, Conv2, Pool, FC, Rescale+ReLU, Argmax10
│   ├── pipelines/                     # conv1_conv2_top, conv1_to_fc1_top, cnn_top
│   └── axi/                           # cnn_axi_wrapper (AXI4-Lite slave)
├── scripts/
│   ├── golden_inference_check.py      # Pure-Python bit-exact fixed-point CNN verifier
│   ├── verify_repo.py                 # Validates .mem dimensions, $readmemh links & goldens
│   ├── sim_iverilog.ps1               # PowerShell Icarus Verilog simulation runner
│   ├── sim_iverilog.sh                # Bash Icarus Verilog simulation runner
│   └── vivado_build_axi.tcl           # Non-project Vivado Tcl build script
├── soc/
│   └── zynq_bd/                       # Zynq-7000 block design (system.bd, .bda, wrapper)
├── tb/
│   ├── arithmetic/                    # Vedic 32x32 & MAC8 testbenches
│   ├── layers/                        # Per-layer golden-checked testbenches
│   └── integration/                   # Multi-stage, cnn_top & AXI4-Lite testbenches
├── tests/
│   └── test_hardware_golden.py        # Automated pytest verification suite
└── weights/
    ├── scales.txt                     # Layer quantization scales
    ├── trained/                       # Pre-trained int8 weights & int32 biases (.mem)
    └── test_vectors/                  # Quantized test image (digit 7) & golden outputs
```

---

## CNN Layer Architecture & Parameters

| Stage | Input Shape | Kernel / Operation | Output Shape | MAC Units | Q16 Scale |
|---|---|---|---|---:|---:|
| **Conv1** | `28×28×1` (`int8`) | `6 × (5×5)` | `24×24×6` (`int32`) | 6 × `mac8_rca` | — |
| **Pool1 + Rescale** | `24×24×6` | ReLU + `2×2` MaxPool + Q16 | `12×12×6` (`int8`) | — | `358` |
| **Conv2** | `12×12×6` (`int8`) | `16 × (6×5×5)` | `8×8×16` (`int32`) | 16 × `mac8_rca` | — |
| **Pool2 + Rescale** | `8×8×16` | ReLU + `2×2` MaxPool + Q16 | `4×4×16 = 256` (`int8`) | — | `233` |
| **FC1 + Rescale** | `256` (`int8`) | `256 → 120` + ReLU + Q16 | `120` (`int8`) | 1 × `mac8_rca` | `205` |
| **FC2 + Rescale** | `120` (`int8`) | `120 → 84` + ReLU + Q16 | `84` (`int8`) | 1 × `mac8_rca` | `315` |
| **FC3 + Argmax** | `84` (`int8`) | `84 → 10` + max index | `digit[3:0]` (`0..9`) | 1 × `mac8_rca` | — |

---

## Phase 1 Benchmark Summary (Virtex-7 `xc7vx485tffg1157-1`)

| Metric | RCA (`vedic_32_rca`) | CLA (`vedic_32_cla`) | CSA (`vedic_32_csa`) |
|---|---:|---:|---:|
| **Slice LUTs** | **870** | 1,987 | 2,118 |
| **Occupied Slices** | **279** | 576 | 605 |
| **Logic Delay** | 6.584 ns | 5.819 ns | **5.267 ns** |
| **Routing Delay** | **10.871 ns** (62%) | 20.028 ns (77%) | 24.558 ns (82%) |
| **Total Critical Path** | **17.455 ns** | 25.847 ns | 29.825 ns |

See [`docs/vedic_adder_benchmark.md`](docs/vedic_adder_benchmark.md) and [`reports/Vedic_Adder_Comparison_Report.pdf`](reports/Vedic_Adder_Comparison_Report.pdf) for the full analysis.

---

## Quickstart & Verification

### 1. Run Python Bit-Exact Golden Verification (No EDA Tool Required)

```bash
python scripts/verify_repo.py
# Or via pytest:
pytest -v
```

### 2. Run RTL Simulation via Icarus Verilog

```powershell
# Windows (PowerShell)
.\scripts\sim_iverilog.ps1 -Target cnn_axi
.\scripts\sim_iverilog.ps1 -Target all
```

```bash
# Linux / macOS
bash scripts/sim_iverilog.sh
```

### 3. Build in Xilinx Vivado

```bash
vivado -mode batch -source scripts/vivado_build_axi.tcl
```

---

## License

Released under the [MIT License](LICENSE).
