#!/usr/bin/env bash
# Trains and evaluates every run, one after another (CPU: ~20 min each).
#   bash run_all.sh                 # fold0..fold4 + naive
#   bash run_all.sh fold3 naive     # only some
set -uo pipefail
cd "$(dirname "$0")"
mkdir -p work/runs
RUNS=("$@")
[ ${#RUNS[@]} -eq 0 ] && RUNS=(fold0 fold1 fold2 fold3 fold4 naive)
for r in "${RUNS[@]}"; do
  if [ -f "work/runs/$r/test_probs.npy" ]; then echo "$r: done already"; continue; fi
  if [ ! -f "work/runs/$r/train_info.json" ]; then
    echo "$r: training ($(date +%H:%M))"
    ./py.sh train.py --split "$r" > "work/runs/$r.log" 2>&1 || { echo "$r: training FAILED"; continue; }
  fi
  ./py.sh evaluate.py --split "$r" 2>&1 | grep -v -E "cuda|absl|WARNING|E0000|I0000"
done
./py.sh evaluate.py --summary 2>&1 | grep -v -E "cuda|absl|WARNING|E0000|I0000" | head -60
