#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
BUILD_DIR="$ROOT/sim_build"
mkdir -p "$BUILD_DIR"
find "$ROOT/weights" -name "*.mem" -exec cp {} "$BUILD_DIR/" \;

run_sim() {
  local name="$1"; shift
  echo "=== Running $name ==="
  iverilog -g2012 -o "$BUILD_DIR/$name.vvp" "$@"
  (cd "$BUILD_DIR" && vvp "$BUILD_DIR/$name.vvp")
}

MAC_RCA="$ROOT/rtl/arithmetic/mac8/mult8x8_rca.v"
CNN_COMMON=(
  "$MAC_RCA"
  "$ROOT/rtl/layers/rescale_relu.v"
  "$ROOT/rtl/layers/conv1_engine_parallel.v"
  "$ROOT/rtl/layers/conv1_pool_top.v"
  "$ROOT/rtl/pipelines/conv1_to_fc1_top.v"
  "$ROOT/rtl/pipelines/cnn_top.v"
)

run_sim "mac8_rca" "$MAC_RCA" "$ROOT/tb/arithmetic/tb_mac8_rca.v"
run_sim "cnn_top" "${CNN_COMMON[@]}" "$ROOT/tb/integration/tb_cnn_top.v"
run_sim "cnn_axi" "${CNN_COMMON[@]}" "$ROOT/rtl/axi/cnn_axi_wrapper.v" "$ROOT/tb/integration/tb_cnn_axi.v"
