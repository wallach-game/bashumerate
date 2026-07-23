#!/usr/bin/env bash
# Rigorous benchmark: enumerate vs xargs (both modes)
# Uses hyperfine for statistical accuracy
set -euo pipefail

HYPERFINE="/tmp/hyperfine/bin/hyperfine"
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
ENUMERATE="$REPO_DIR/bin/enumerate"
RESULTS="$REPO_DIR/bench/results2.txt"

export PATH="$REPO_DIR/bin:$PATH"

> "$RESULTS"

echo "============================================" | tee -a "$RESULTS"
echo "  bashumerate v0.2.0  —  Performance Benchmark" | tee -a "$RESULTS"
echo "============================================" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"
echo "CPU:  $(lscpu | grep 'Model name' | head -1 | sed 's/.*: *//')" | tee -a "$RESULTS"
echo "Cores: $(nproc)" | tee -a "$RESULTS"
echo "Date: $(date)" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

export HYPERFINE_OPTS="--warmup 1 --min-runs 5"

run_bench() {
  local label="$1"
  shift

  echo "### $label" | tee -a "$RESULTS"

  "$HYPERFINE" \
    --style basic \
    "$@" 2>&1 \
    | sed 's/^/  /' \
    | tee -a "$RESULTS"

  echo "" | tee -a "$RESULTS"
}

# ========== Setup: prepare large data files ==========
TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

# Files for file-listing benchmarks
echo "=== Generating test data ==="
for N in 1000 10000; do
  mkdir -p "$TMPDIR/files_$N"
  for ((i = 1; i <= N; i++)); do
    echo "item $i" > "$TMPDIR/files_$N/file_${i}.txt"
  done
done

# File for lines benchmarks
for N in 1000 10000 100000; do
  seq 1 "$N" > "$TMPDIR/lines_$N.txt"
done

echo "" | tee -a "$RESULTS"

# ========== Test 1: Range (integers) — echo ==========
echo "━━━ Test 1: Range iteration (echo per item) ━━━━━" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

run_bench "Range 1000" \
  -n "enumerate seq"   "enumerate -r 1 1000 -- echo {} > /dev/null" \
  -n "enumerate par"   "enumerate -p -P 24 -r 1 1000 -- echo {} > /dev/null" \
  -n "xargs -I{}"      "seq 1000 | xargs -I{} echo {} > /dev/null"

run_bench "Range 10000" \
  -n "enumerate seq"   "enumerate -r 1 10000 -- echo {} > /dev/null" \
  -n "enumerate par"   "enumerate -p -P 24 -r 1 10000 -- echo {} > /dev/null" \
  -n "xargs -I{}"      "seq 10000 | xargs -I{} echo {} > /dev/null"

run_bench "Range 100000" \
  -n "enumerate seq"   "enumerate -r 1 100000 -- echo {} > /dev/null" \
  -n "enumerate par"   "enumerate -p -P 24 -r 1 100000 -- echo {} > /dev/null" \
  -n "xargs -I{}"      "seq 100000 | xargs -I{} echo {} > /dev/null"

# ========== Test 2: Range — wc (heavier per-item work) ==========
echo "━━━ Test 2: Range iteration (wc per item) ━━━━━" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

# Create a temp file of known size for wc
dd if=/dev/zero of="$TMPDIR/wc_input.txt" bs=1024 count=1 2>/dev/null

run_bench "wc per item 1000" \
  -n "enumerate seq"   "enumerate -r 1 1000 -- wc -c $TMPDIR/wc_input.txt > /dev/null" \
  -n "enumerate par"   "enumerate -p -P 24 -r 1 1000 -- wc -c $TMPDIR/wc_input.txt > /dev/null" \
  -n "xargs -I{}"      "seq 1000 | xargs -I{} wc -c $TMPDIR/wc_input.txt > /dev/null"

run_bench "wc per item 10000" \
  -n "enumerate seq"   "enumerate -r 1 10000 -- wc -c $TMPDIR/wc_input.txt > /dev/null" \
  -n "enumerate par"   "enumerate -p -P 24 -r 1 10000 -- wc -c $TMPDIR/wc_input.txt > /dev/null" \
  -n "xargs -I{}"      "seq 10000 | xargs -I{} wc -c $TMPDIR/wc_input.txt > /dev/null"

# ========== Test 3: File listing ==========
echo "━━━ Test 3: File listing (echo per file) ━━━━━" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

run_bench "1000 files" \
  -n "enumerate seq"      "enumerate -f '$TMPDIR/files_1000/*.txt' -- echo {} > /dev/null" \
  -n "enumerate par"      "enumerate -p -P 24 -f '$TMPDIR/files_1000/*.txt' -- echo {} > /dev/null" \
  -n "xargs -I{}"         "find $TMPDIR/files_1000 -name '*.txt' | xargs -I{} echo {} > /dev/null" \
  -n "xargs (batched)"    "find $TMPDIR/files_1000 -name '*.txt' | xargs echo > /dev/null"

run_bench "10000 files" \
  -n "enumerate seq"      "enumerate -f '$TMPDIR/files_10000/*.txt' -- echo {} > /dev/null" \
  -n "enumerate par"      "enumerate -p -P 24 -f '$TMPDIR/files_10000/*.txt' -- echo {} > /dev/null" \
  -n "xargs -I{}"         "find $TMPDIR/files_10000 -name '*.txt' | xargs -I{} echo {} > /dev/null" \
  -n "xargs (batched)"    "find $TMPDIR/files_10000 -name '*.txt' | xargs echo > /dev/null"

# ========== Test 4: Lines from file ==========
echo "━━━ Test 4: Lines from file (echo per line) ━━━━━" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

run_bench "1000 lines" \
  -n "enumerate seq"      "enumerate -l $TMPDIR/lines_1000.txt -- echo {} > /dev/null" \
  -n "enumerate par"      "enumerate -p -P 24 -l $TMPDIR/lines_1000.txt -- echo {} > /dev/null" \
  -n "xargs -I{}"         "xargs -I{} echo {} < $TMPDIR/lines_1000.txt > /dev/null"

run_bench "10000 lines" \
  -n "enumerate seq"      "enumerate -l $TMPDIR/lines_10000.txt -- echo {} > /dev/null" \
  -n "enumerate par"      "enumerate -p -P 24 -l $TMPDIR/lines_10000.txt -- echo {} > /dev/null" \
  -n "xargs -I{}"         "xargs -I{} echo {} < $TMPDIR/lines_10000.txt > /dev/null"

run_bench "100000 lines" \
  -n "enumerate seq"      "enumerate -l $TMPDIR/lines_100000.txt -- echo {} > /dev/null" \
  -n "enumerate par"      "enumerate -p -P 24 -l $TMPDIR/lines_100000.txt -- echo {} > /dev/null" \
  -n "xargs -I{}"         "xargs -I{} echo {} < $TMPDIR/lines_100000.txt > /dev/null"

echo "" | tee -a "$RESULTS"
echo "============================================" | tee -a "$RESULTS"
echo "  Done" | tee -a "$RESULTS"
echo "============================================" | tee -a "$RESULTS"
