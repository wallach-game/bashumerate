#!/usr/bin/env bash
# Benchmark: enumerate vs xargs vs bash loop
# Usage: bash bench/bench.sh [runs=3]
set -euo pipefail

RUNS="${1:-3}"
BENCH_DIR="$(cd "$(dirname "$0")" && pwd)"
REPO_DIR="$(cd "$BENCH_DIR/.." && pwd)"
ENUMERATE="$REPO_DIR/bin/enumerate"

RESULTS="$BENCH_DIR/results.txt"
> "$RESULTS"

echo "=== bashumerate benchmark ===" | tee -a "$RESULTS"
echo "Date: $(date)" | tee -a "$RESULTS"
echo "CPU: $(nproc) cores, $(lscpu | grep 'Model name' | head -1 | sed 's/.*: *//')" | tee -a "$RESULTS"
echo "Runs per test: $RUNS" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

bench() {
  local label="$1"
  local size="$2"
  shift 2
  local times=()

  echo -n "  $label ($size items)..." | tee -a "$RESULTS"

  for ((i = 0; i < RUNS; i++)); do
    local t
    t=$( (time "$@" >/dev/null 2>&1) 2>&1 | grep real | awk '{print $2}')
    times+=("$t")
  done

  local total_sec=0
  for t in "${times[@]}"; do
    local m s
    m=$(echo "$t" | cut -dm -f1)
    s=$(echo "$t" | cut -dm -f2 | sed 's/s//')
    total_sec=$(echo "$total_sec + 60*$m + $s" | bc -l)
  done
  local avg
  avg=$(echo "scale=3; $total_sec / $RUNS" | bc -l)
  echo " avg ${avg}s" | tee -a "$RESULTS"
}

echo "=== Test 1: Range / Integer iteration ===" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

for N in 1000 10000 100000; do
  echo "--- $N items ---" | tee -a "$RESULTS"
  bench "xargs"    "$N" bash -c "seq $N | xargs -I{} echo {}"
  bench "enumerate seq" "$N" "$ENUMERATE" -r 1 "$N" -- echo {}
  bench "enumerate par" "$N" "$ENUMERATE" -p -P "$(nproc)" -r 1 "$N" -- echo {}
  bench "bash for"  "$N" bash -c "for i in \$(seq $N); do echo \$i; done >/dev/null"
  echo "" | tee -a "$RESULTS"
done

echo "=== Test 2: File listing ===" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

# Create temp dir with many files
TMPDIR=$(mktemp -d)
for N in 1000 10000 50000; do
  echo "--- $N files ---" | tee -a "$RESULTS"
  for ((i = 1; i <= N; i++)); do touch "$TMPDIR/file_$i.txt"; done

  bench "find -exec" "$N" bash -c "find $TMPDIR -name '*.txt' -exec echo {} \;"
  bench "xargs"      "$N" bash -c "find $TMPDIR -name '*.txt' | xargs -I{} echo {}"
  bench "enumerate seq" "$N" bash -c "cd $TMPDIR && $ENUMERATE -f '*.txt' -- echo {}"
  bench "enumerate par" "$N" bash -c "cd $TMPDIR && $ENUMERATE -p -P $(nproc) -f '*.txt' -- echo {}"

  rm -f "$TMPDIR"/*
  echo "" | tee -a "$RESULTS"
done
rm -rf "$TMPDIR"

echo "=== Test 3: Lines from file ===" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

TMPFILE=$(mktemp)
for N in 1000 10000 100000; do
  echo "--- $N lines ---" | tee -a "$RESULTS"
  seq 1 "$N" > "$TMPFILE"

  bench "xargs"      "$N" bash -c "xargs -I{} echo {} < $TMPFILE"
  bench "enumerate seq" "$N" bash -c "$ENUMERATE -l $TMPFILE -- echo {}"
  bench "enumerate par" "$N" bash -c "$ENUMERATE -p -P $(nproc) -l $TMPFILE -- echo {}"
  bench "bash read"  "$N" bash -c "while read -r line; do echo \$line; done < $TMPFILE >/dev/null"

  echo "" | tee -a "$RESULTS"
done
rm -f "$TMPFILE"

echo "=== Test 4: Heavy command (wc -l) ===" | tee -a "$RESULTS"
echo "" | tee -a "$RESULTS"

TMPDIR2=$(mktemp -d)
for N in 100 1000 5000; do
  echo "--- $N files ---" | tee -a "$RESULTS"
  for ((i = 1; i <= N; i++)); do
    head -c 500 /dev/urandom > "$TMPDIR2/file_$i.txt"
  done

  bench "find -exec wc" "$N" bash -c "find $TMPDIR2 -name '*.txt' -exec wc -l {} \;"
  bench "xargs wc"      "$N" bash -c "find $TMPDIR2 -name '*.txt' | xargs wc -l"
  bench "enumerate seq wc" "$N" bash -c "cd $TMPDIR2 && $ENUMERATE -f '*.txt' -- wc -l {}"
  bench "enumerate par wc" "$N" bash -c "cd $TMPDIR2 && $ENUMERATE -p -P $(nproc) -f '*.txt' -- wc -l {}"

  rm -f "$TMPDIR2"/*
  echo "" | tee -a "$RESULTS"
done
rm -rf "$TMPDIR2"

echo "" | tee -a "$RESULTS"
echo "=== Done ===" | tee -a "$RESULTS"
