# System Architecture — Vedic-Multiplier CNN FPGA Accelerator

## 1. End-to-End Inference Pipeline (`cnn_top` & `cnn_axi_wrapper`)

The hardware accelerator executes a 5-layer fixed-point Convolutional Neural Network (28×28 input image → 10 digit logits) built on signed 8-bit **Urdhva Tiryagbhyam Vedic MAC** units (`mac8_rca`):

```text
  PS7 ARM Cortex-A9 (Zynq-7000)
        │  M_AXI_GP0 (0x4000_0000 – 0x4000_0FFF)
        ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ cnn_axi_wrapper (AXI4-Lite Slave)                                   │
  │   0x00 CONTROL  : [0]=start, [1]=reset img_ptr                      │
  │   0x04 STATUS   : [0]=digit_valid, [4:1]=digit                      │
  │   0x08 IMG_DATA : 8-bit pixel write (auto-increment addr 0..783)    │
  └───────────────────────────────┬─────────────────────────────────────┘
                                  │ img_wr_en / addr / data, start
                                  ▼
  ┌─────────────────────────────────────────────────────────────────────┐
  │ cnn_top                                                             │
  │                                                                     │
  │  28×28×1 Input RAM ──► conv1_engine_parallel (6 × mac8_rca, 5×5)    │
  │                               │ 24×24×6 (int32)                     │
  │                               ▼                                     │
  │                        conv1_pool_top (ReLU + 2×2 MaxPool)          │
  │                               │ 12×12×6 (int32)                     │
  │                               ▼                                     │
  │                        rescale_relu (SCALE_Q16 = 358) -> int8 [0..127]
  │                               │ 6×12×12 = 864 B (channel-major)     │
  │                               ▼                                     │
  │                        conv2 (16 × mac8_rca, 5×5×6)                 │
  │                               │ 8×8×16 (int32)                      │
  │                               ▼                                     │
  │                        ReLU + 2×2 MaxPool + rescale_relu (Q16=233)  │
  │                               │ 256-dim flattened feature vector    │
  │                               ▼                                     │
  │                        FC1 (256→120, 1 × mac8_rca) + rescale(205)   │
  │                               │ 120 × int8                          │
  │                               ▼                                     │
  │                        FC2 (120→84,  1 × mac8_rca) + rescale(315)   │
  │                               │ 84 × int8                           │
  │                               ▼                                     │
  │                        FC3 (84→10,   1 × mac8_rca) + argmax         │
  │                               │                                     │
  │                               ▼                                     │
  │                        digit_valid, digit[3:0] (0..9)               │
  └─────────────────────────────────────────────────────────────────────┘
```

## 2. Hierarchical Arithmetic Architecture (`rtl/arithmetic/`)

### 32×32 Vedic Multiplier Exploration (`vedic_32x32/`)
Built recursively via Urdhva Tiryagbhyam (`2×2 → 4×4 → 8×8 → 16×16 → 32×32`) with three partial-product combining adder variants:
- **RCA (`vedic_32_rca.v` + `vedic_32_rca_mac.v`)**: Native Xilinx fast carry-chain adders (`CARRY4`).
- **CLA (`vedic_32_cla.v`)**: Structural 4/8/16/32-bit Carry-Lookahead generate/propagate blocks.
- **CSA (`vedic_32_csa.v`)**: Carry-Save 3:2 reduction trees followed by final vector-merge RCA.

### 8×8 Signed Vedic MAC (`mac8/`)
Because the Urdhva Tiryagbhyam core performs unsigned `8×8 -> 16` multiplication (`vedic_8x8`), each clocked MAC unit (`mac8_rca`, `mac8_cla`, `mac8_csa`):
1. Registers signed inputs `A[7:0]`, `B[7:0]` and `en` on `posedge clk` (Stage 1).
2. Extracts magnitudes `|A|`, `|B|` and sign XOR `sign = A[7] ^ B[7]`.
3. Computes unsigned `16`-bit product via `vedic_8x8`.
4. Re-applies two's-complement sign and accumulates into a `32`-bit signed register `acc` (Stage 2).
