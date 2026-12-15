#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
build_dir=${UDDC_SIMD_BUILD_DIR:-$(mktemp -d /tmp/uddc-simd.XXXXXX)}
mkdir -p "$build_dir"
if command -v verilator >/dev/null 2>&1; then simulator=(verilator); else simulator=(python3 -m verilator); fi
python3 -B tests/uddc_simd_vectors.py "$build_dir/vectors.txt"
"${simulator[@]}" --binary --timing -j "${UDDC_TEST_JOBS:-2}" \
    -MAKEFLAGS 'CFG_CXXFLAGS_PCH_I=-include OPT_FAST=-O0' \
    --top-module uddc_simd_test --Mdir "$build_dir/obj" \
    rtl/de_rs_reg.sv rtl/uddc_simd_add32.sv rtl/uddc_delta_cal.sv tests/uddc_simd_test.sv
"$build_dir/obj/Vuddc_simd_test" "+vectors=$build_dir/vectors.txt"
