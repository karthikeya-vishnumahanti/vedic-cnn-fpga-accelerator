"""Repository integrity checks: weights, RTL $readmemh targets, and golden verification."""

from __future__ import annotations

import re
import sys
from pathlib import Path

from golden_inference_check import run_bitexact_inference

EXPECTED_MEM_COUNTS = {
    "weights/trained/conv1_W.mem": 150,
    "weights/trained/conv1_b.mem": 6,
    "weights/trained/conv2_W.mem": 2400,
    "weights/trained/conv2_b.mem": 16,
    "weights/trained/fc1_W.mem": 30720,
    "weights/trained/fc1_b.mem": 120,
    "weights/trained/fc2_W.mem": 10080,
    "weights/trained/fc2_b.mem": 84,
    "weights/trained/fc3_W.mem": 840,
    "weights/trained/fc3_b.mem": 10,
    "weights/test_vectors/test_image.mem": 784,
}


def verify_repository(repo_root: Path) -> None:
    # 1. Verify exact parameter counts in trained weights & test image
    for rel_path, expected_count in EXPECTED_MEM_COUNTS.items():
        fpath = repo_root / rel_path
        if not fpath.exists():
            raise FileNotFoundError(f"Missing required memory file: {rel_path}")
        lines = [ln.strip() for ln in fpath.read_text(encoding="utf-8").splitlines() if ln.strip()]
        if len(lines) != expected_count:
            raise AssertionError(f"{rel_path}: expected {expected_count} entries, found {len(lines)}")

    # 2. Verify every literal $readmemh("file.mem", ...) exists in weights/
    available_mems = {p.name for p in (repo_root / "weights").rglob("*.mem")}
    for vfile in list((repo_root / "rtl").rglob("*.v")) + list((repo_root / "tb").rglob("*.v")):
        txt = vfile.read_text(encoding="utf-8")
        for match in re.findall(r'\$readmemh\(\s*"([^"]+)"', txt):
            if match not in available_mems:
                raise FileNotFoundError(f"{vfile.relative_to(repo_root)} references missing .mem file '{match}'")

    # 3. Run bit-exact software golden check
    res = run_bitexact_inference(repo_root)
    if not (res["conv1_match"] and res["pool1_match"] and res["conv2_match"] and res["fc1_match"]):
        raise AssertionError(f"Golden layer mismatch detected: {res}")
    if res["predicted_digit"] != 7:
        raise AssertionError(f"Expected predicted digit 7, got {res['predicted_digit']}")

    print("[OK] All trained weight dimensions, $readmemh links, and bit-exact golden checks passed.")


if __name__ == "__main__":
    root = Path(__file__).resolve().parents[1]
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    verify_repository(root)
