# Fixed-Point Quantization & Q16 Rescaling

All layers operate purely with integer arithmetic (`int8` activations & weights, `int32` MAC accumulators & biases) with zero floating-point hardware.

## `rescale_relu` Circuit (`rtl/layers/rescale_relu.v`)

Between consecutive quantized layers, raw `int32` accumulator + bias outputs are converted back to non-negative `int8` activations in `[0, 127]`:

1. **ReLU**: `relu_val = (raw_in < 0) ? 0 : raw_in`
2. **Q16 Fixed-Point Multiply**: `product = relu_val * SCALE_Q16` (64-bit intermediate)
3. **Shift-Right by 16**: `shifted = product >>> 16` (divides by $2^{16} = 65{,}536$)
4. **Saturation Clip**: `q_out = (shifted > 127) ? 127 : shifted[7:0]`

## Layer Scale Mapping (`weights/scales.txt`)

| Layer Transition | Floating Scale (`scales.txt`) | `round(scale × 65536)` | RTL `SCALE_Q16` Parameter |
|---|---:|---:|---:|
| `conv1 + pool1 → conv2` | `0.00546687` | `358.27` | `358` |
| `conv2 + pool2 → fc1` | `0.00356025` | `233.32` | `233` |
| `fc1 → fc2` | `0.00312696` | `204.93` | `205` |
| `fc2 → fc3` | `0.00480784` | `315.09` | `315` |
| `fc3 → argmax10` | `0.00416135` | *(raw `int32` logits compared directly)* | — |
