#!/usr/bin/env bash
set -euo pipefail

# Example launcher for the cleaned federated GCN-GRU training pipeline.
# Adjust the paths below to match your machine or server.

DATA_ROOT="${1:-/path/to/data_root}"
OUTPUT_DIR="${2:-./outputs/federated_gcn_gru_passive}"

python federated_gcn_gru_passive_attacks.py \
  --data-root "$DATA_ROOT" \
  --output-dir "$OUTPUT_DIR" \
  --num-rounds 10
