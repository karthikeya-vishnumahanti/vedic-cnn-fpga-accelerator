"""Pure-Python bit-exact fixed-point CNN reference model verifying RTL golden vectors."""

from __future__ import annotations

from pathlib import Path
from typing import Dict, List


def read_mem_signed(path: Path, bits: int = 8) -> List[int]:
    """Read hex memory file into signed integers matching Verilog $readmemh."""
    vals: List[int] = []
    sign_bit = 1 << (bits - 1)
    mod = 1 << bits
    for line in path.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if not s:
            continue
        v = int(s, 16)
        if v >= sign_bit:
            v -= mod
        vals.append(v)
    return vals


def rescale_relu(raw_in: int, scale_q16: int) -> int:
    """Bit-exact equivalent of rtl/layers/rescale_relu.v."""
    if raw_in <= 0:
        return 0
    shifted = (raw_in * scale_q16) >> 16
    return 127 if shifted > 127 else shifted


def run_bitexact_inference(repo_root: Path) -> Dict[str, object]:
    """Execute full fixed-point Conv1->Pool1->Conv2->Pool2->FC1->FC2->FC3->Argmax."""
    trained = repo_root / "weights" / "trained"
    vectors = repo_root / "weights" / "test_vectors"

    img = read_mem_signed(vectors / "test_image.mem", 8)
    c1_w = read_mem_signed(trained / "conv1_W.mem", 8)
    c1_b = read_mem_signed(trained / "conv1_b.mem", 32)
    c2_w = read_mem_signed(trained / "conv2_W.mem", 8)
    c2_b = read_mem_signed(trained / "conv2_b.mem", 32)
    fc1_w = read_mem_signed(trained / "fc1_W.mem", 8)
    fc1_b = read_mem_signed(trained / "fc1_b.mem", 32)
    fc2_w = read_mem_signed(trained / "fc2_W.mem", 8)
    fc2_b = read_mem_signed(trained / "fc2_b.mem", 32)
    fc3_w = read_mem_signed(trained / "fc3_W.mem", 8)
    fc3_b = read_mem_signed(trained / "fc3_b.mem", 32)

    # 1. Conv1: 28x28 -> 24x24x6
    conv1_out = [0] * (576 * 6)
    for pos in range(576):
        oi, oj = divmod(pos, 24)
        for f in range(6):
            acc = 0
            for tap in range(25):
                kh, kw = divmod(tap, 5)
                acc += img[(oi + kh) * 28 + (oj + kw)] * c1_w[f * 25 + tap]
            conv1_out[pos * 6 + f] = acc + c1_b[f]

    c1_gold = read_mem_signed(vectors / "conv1_all_golden.mem", 32)
    conv1_match = conv1_out == c1_gold

    # 2. ReLU + 2x2 MaxPool1: 24x24x6 -> 12x12x6
    conv1_relu = [v if v > 0 else 0 for v in conv1_out]
    pool1_out = [0] * (144 * 6)
    pool1_buf = [0] * (6 * 144)
    for ppos in range(144):
        pi, pj = divmod(ppos, 12)
        i0, j0 = pi * 2, pj * 2
        a00 = i0 * 24 + j0
        a01 = i0 * 24 + j0 + 1
        a10 = (i0 + 1) * 24 + j0
        a11 = (i0 + 1) * 24 + j0 + 1
        for f in range(6):
            m = max(
                conv1_relu[a00 * 6 + f],
                conv1_relu[a01 * 6 + f],
                conv1_relu[a10 * 6 + f],
                conv1_relu[a11 * 6 + f],
            )
            pool1_out[ppos * 6 + f] = m
            pool1_buf[f * 144 + ppos] = rescale_relu(m, 358)

    p1_gold = read_mem_signed(vectors / "pool1_golden.mem", 32)
    pool1_match = pool1_out == p1_gold

    # 3. Conv2: 12x12x6 -> 8x8x16
    conv2_out = [0] * (64 * 16)
    for pos in range(64):
        oi, oj = divmod(pos, 8)
        for f in range(16):
            acc = 0
            for tap in range(150):
                ch, sub = divmod(tap, 25)
                kh, kw = divmod(sub, 5)
                acc += pool1_buf[ch * 144 + (oi + kh) * 12 + (oj + kw)] * c2_w[f * 150 + tap]
            conv2_out[pos * 16 + f] = acc + c2_b[f]

    c2_gold = read_mem_signed(vectors / "conv1_conv2_golden.mem", 32)
    conv2_match = conv2_out == c2_gold

    # 4. ReLU + 2x2 MaxPool2 + Rescale(233) -> 256-dim flat vector
    conv2_relu = [v if v > 0 else 0 for v in conv2_out]
    fc_in = [0] * 256
    for ppos in range(16):
        pi, pj = divmod(ppos, 4)
        i0, j0 = pi * 2, pj * 2
        a00 = i0 * 8 + j0
        a01 = i0 * 8 + j0 + 1
        a10 = (i0 + 1) * 8 + j0
        a11 = (i0 + 1) * 8 + j0 + 1
        for f in range(16):
            m = max(
                conv2_relu[a00 * 16 + f],
                conv2_relu[a01 * 16 + f],
                conv2_relu[a10 * 16 + f],
                conv2_relu[a11 * 16 + f],
            )
            fc_in[f * 16 + ppos] = rescale_relu(m, 233)

    # 5. FC1 (256 -> 120) + Rescale(205)
    fc1_out = [0] * 120
    for out_i in range(120):
        acc = 0
        for in_i in range(256):
            acc += fc_in[in_i] * fc1_w[in_i * 120 + out_i]
        fc1_out[out_i] = acc + fc1_b[out_i]

    fc1_gold = read_mem_signed(vectors / "conv1_to_fc1_golden.mem", 32)
    fc1_match = fc1_out == fc1_gold
    fc1_q = [rescale_relu(v, 205) for v in fc1_out]

    # 6. FC2 (120 -> 84) + Rescale(315)
    fc2_out = [0] * 84
    for out_i in range(84):
        acc = 0
        for in_i in range(120):
            acc += fc1_q[in_i] * fc2_w[in_i * 84 + out_i]
        fc2_out[out_i] = acc + fc2_b[out_i]
    fc2_q = [rescale_relu(v, 315) for v in fc2_out]

    # 7. FC3 (84 -> 10) + Argmax
    logits = [0] * 10
    for out_i in range(10):
        acc = 0
        for in_i in range(84):
            acc += fc2_q[in_i] * fc3_w[in_i * 10 + out_i]
        logits[out_i] = acc + fc3_b[out_i]

    pred_digit = max(range(10), key=lambda idx: logits[idx])
    return {
        "conv1_match": conv1_match,
        "pool1_match": pool1_match,
        "conv2_match": conv2_match,
        "fc1_match": fc1_match,
        "logits": logits,
        "predicted_digit": pred_digit,
    }


def main() -> None:
    root = Path(__file__).resolve().parents[1]
    res = run_bitexact_inference(root)
    print("Bit-Exact Fixed-Point CNN Reference Verification:")
    print(f"  Conv1 Golden Match : {res['conv1_match']}")
    print(f"  Pool1 Golden Match : {res['pool1_match']}")
    print(f"  Conv2 Golden Match : {res['conv2_match']}")
    print(f"  FC1 Golden Match   : {res['fc1_match']}")
    print(f"  FC3 Logits         : {res['logits']}")
    print(f"  Predicted Digit    : {res['predicted_digit']}")
    assert res["conv1_match"] and res["pool1_match"] and res["conv2_match"] and res["fc1_match"]
    assert res["predicted_digit"] == 7


if __name__ == "__main__":
    main()
