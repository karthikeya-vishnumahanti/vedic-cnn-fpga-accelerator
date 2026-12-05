# AXI4-Lite Register Map & Zynq-7000 Integration

`cnn_axi_wrapper` exposes a 32-bit AXI4-Lite slave interface (`C_S_AXI_ADDR_WIDTH = 5`, `C_S_AXI_DATA_WIDTH = 32`) mapped at `0x4000_0000`–`0x4000_0FFF` on Zynq PS7 `M_AXI_GP0` (see [`soc/zynq_bd/system.bda`](../soc/zynq_bd/system.bda)).

## Register Specification

| Byte Offset | `araddr/awaddr[4:2]` | Register | Access | Bit Fields |
|---|---|---|---|---|
| `0x00` | `3'h0` | `CONTROL` | Write | `bit[0]` = `start` pulse (triggers inference)<br>`bit[1]` = reset internal 10-bit image write pointer `img_ptr <= 0` |
| `0x04` | `3'h1` | `STATUS` | Read | `bit[0]` = `sticky_valid` (latches high when `digit_valid` asserts)<br>`bits[4:1]` = `sticky_digit` (predicted class `0..9`) |
| `0x08` | `3'h2` | `IMG_DATA` | Write | `bits[7:0]` = quantized pixel (`0..127`) written to `image_mem[img_ptr]`, auto-incrementing `img_ptr` (`0..783`) |

## Bare-Metal Software Driver Sequence (ARM Cortex-A9)

```c
#define CNN_BASE      0x40000000U
#define CNN_CONTROL   (*(volatile uint32_t *)(CNN_BASE + 0x00))
#define CNN_STATUS    (*(volatile uint32_t *)(CNN_BASE + 0x04))
#define CNN_IMG_DATA  (*(volatile uint32_t *)(CNN_BASE + 0x08))

// 1. Reset image write pointer
CNN_CONTROL = 0x2;

// 2. Stream 784 quantized pixels (28x28, values 0..127)
for (int i = 0; i < 784; i++) {
    CNN_IMG_DATA = (uint32_t)image_q[i];
}

// 3. Start CNN inference
CNN_CONTROL = 0x1;

// 4. Poll until digit_valid (bit 0) asserts
uint32_t status;
do {
    status = CNN_STATUS;
} while ((status & 0x1U) == 0U);

uint32_t predicted_digit = (status >> 1) & 0xFU;
```
