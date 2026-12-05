"""Automated verification tests for weights, scales, RTL links, and bit-exact CNN inference."""

from __future__ import annotations

import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))

from golden_inference_check import run_bitexact_inference
from verify_repo import EXPECTED_MEM_COUNTS, verify_repository


def test_weight_files_and_mem_references() -> None:
    verify_repository(ROOT)
    for rel_path, expected_count in EXPECTED_MEM_COUNTS.items():
        lines = [
            ln.strip()
            for ln in (ROOT / rel_path).read_text(encoding="utf-8").splitlines()
            if ln.strip()
        ]
        assert len(lines) == expected_count


def test_scales_match_rtl_q16_parameters() -> None:
    scales_txt = (ROOT / "weights" / "scales.txt").read_text(encoding="utf-8")
    scales = {}
    for line in scales_txt.splitlines():
        parts = line.strip().split()
        if len(parts) == 2:
            scales[parts[0]] = float(parts[1])

    assert round(scales["conv1_W"] * 65536) == 358
    assert round(scales["conv2_W"] * 65536) == 233
    assert round(scales["fc1_W"] * 65536) == 205
    assert round(scales["fc2_W"] * 65536) == 315


def test_bitexact_fixed_point_cnn_matches_all_golden_stages() -> None:
    res = run_bitexact_inference(ROOT)
    assert res["conv1_match"] is True
    assert res["pool1_match"] is True
    assert res["conv2_match"] is True
    assert res["fc1_match"] is True
    assert res["predicted_digit"] == 7


def test_axi_wrapper_register_map_and_core_instantiation() -> None:
    axi_src = (ROOT / "rtl" / "axi" / "cnn_axi_wrapper.v").read_text(encoding="utf-8")
    assert "cnn_top core" in axi_src
    assert "3'h0" in axi_src  # CONTROL
    assert "3'h1" in axi_src  # STATUS
    assert "3'h2" in axi_src  # IMG_DATA
    assert re.search(r"parameter\s+integer\s+C_S_AXI_DATA_WIDTH\s*=\s*32", axi_src)
