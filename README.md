# Federated GCN-GRU Detection of Passive Attacks in Smart-Grid Communications

This repository contains a cleaned training pipeline for **passive attack detection** in smart-grid communication networks using a **federated GCN + BiGRU model**. The implementation keeps the main logic of the research prototype while restructuring it into a reproducible, GitHub-friendly format.

The code is designed for datasets organized **per client/node**, with:
- a global network adjacency matrix,
- per-node metadata,
- per-client train/validation splits,
- optional per-client test splits.

The current pipeline performs the following steps:
1. Load the network adjacency matrix, node metadata, and client CSV files.
2. Discover eligible **wireless** clients automatically.
3. Build **ego-graph temporal windows** for each participating client.
4. Train a **federated GCN + BiGRU detector** with a FedProx-style regularization term.
5. Select the best global model using **validation sequence AUPRC**.
6. Calibrate the final sequence-level decision rule `(tau, m)` on the validation data.

---

## Repository structure

```text
.
├── federated_gcn_gru_passive_attacks.py
├── federated_gcn_gru_passive_attacks.ipynb
├── requirements.txt
├── README.md
└── data/
    ├── network_adjacency.csv
    ├── metadata_ohe.csv
    └── clients/
        ├── client_node0/
        │   ├── train.csv
        │   ├── val.csv
        │   └── test.csv          # optional
        ├── client_node1/
        │   ├── train.csv
        │   ├── val.csv
        │   └── test.csv          # optional
        └── ...
```

---

## What the code does

### Model
The architecture combines:
- **GCN layers** for local graph-aware feature extraction,
- **BiGRU layers** for temporal modeling across sliding windows,
- metadata fusion for node-level context,
- a timestep-level classification objective plus a sequence-level auxiliary objective.

### Federated training
Training is performed in a **federated simulation** setup using Flower and Ray. Each wireless node acts as a client. A FedAvg-style server is used with a **FedProx-inspired local objective**, where a proximal penalty keeps local updates close to the current global model.

### Model selection
The best model checkpoint is chosen using **threshold-free validation sequence AUPRC**, not a fixed classification threshold.

### Final decision calibration
After training, the script sweeps over:
- `tau`: timestep probability threshold,
- `m`: minimum number of positive timesteps inside a window,

and selects the best sequence-level decision rule on validation data.

---

## Installation

Create a fresh environment first if possible.

### Option 1: pip

```bash
pip install -r requirements.txt
```

### Option 2: conda + pip

```bash
conda create -n fed-gcn-gru python=3.10 -y
conda activate fed-gcn-gru
pip install -r requirements.txt
```

### Important note on PyTorch Geometric
`torch-geometric` sometimes depends on the exact PyTorch and CUDA combination on your machine. If installation fails, install the PyTorch version appropriate for your system first, then install the matching PyG packages.

---

## Expected dataset structure

The script expects a **single dataset root** passed through `--data-root`.

Example:

```text
/path/to/data_root/
├── network_adjacency.csv
├── metadata_ohe.csv
└── clients/
    ├── client_node0/
    │   ├── train.csv
    │   ├── val.csv
    │   └── test.csv
    ├── client_node1/
    │   ├── train.csv
    │   ├── val.csv
    │   └── test.csv
    └── ...
```

---

## Dataset availability

The dataset used with this training pipeline is generated from the public repository `bochraagha/smartgrid-passive-attack-dataset-generator`. This repository does not bundle the dataset itself; instead, it expects the generated files to be placed under the dataset root passed to `--data-root`. Additional details are provided in `DATASET_ACCESS.md`.

---

## Input files

### 1) `network_adjacency.csv`
This file defines the network topology.

Requirements:
- must be a **square numeric matrix**,
- values should indicate connectivity between nodes,
- nonzero entries are treated as edges,
- the script currently uses positional indexing, so **row/column order must match node IDs**.

### Important hidden assumption
The code accesses adjacency rows with:
- `adjacency_df.iloc[int(client_id)]`
- then enumerates the row positions as neighbor IDs.

That means the following must be aligned:
1. adjacency row/column order,
2. `node` values in `metadata_ohe.csv`,
3. folder names such as `client_node0`, `client_node1`, etc.

In other words, if you have a folder `client_node7`, the code assumes node 7 corresponds to **row 7** and **column 7** of the adjacency matrix.

### 2) `metadata_ohe.csv`
This file provides per-node metadata.

Requirements:
- must contain a column named **`node`**,
- all metadata features must be numeric or convertible to numeric,
- one-hot encoded metadata is expected,
- the script builds a metadata vector for each node from all numeric columns except `node`.

Optional behavior:
- if `is_wired` is missing, the script attempts to infer it from metadata columns whose names include words such as `fiber`, `ethernet`, or `wired`.

### 3) Client CSV files
Each participating node should have its own folder:

```text
clients/client_nodeX/
    train.csv
    val.csv
    test.csv   # optional
```

Only clients that satisfy all of the following are used during training:
- the client is identified as **wireless**,
- `train.csv` exists,
- `val.csv` exists.

The `test.csv` split is optional and not required for the main training pipeline.

---

## Required feature columns in client CSVs

The current implementation expects the following **raw node-level temporal features**:

```text
z_snr_minus_csi_db
z_snr_db
z_packet_error
z_per_logit
z_latency_smooth
z_snr_innov_var
z_csi_innov_var
z_snr_ac1
z_dcsi_qspread
z_dcsi_iqr
```

It also expects the following **neighbor-derived features**:

```text
z_avg_neighbor_snr_db
z_avg_neighbor_packet_error
z_avg_neighbor_latency_smooth
z_avg_neighbor_csi_amp
z_rho_like_snr_db
z_rho_like_packet_error
z_rho_like_latency_smooth
z_rho_like_csi_amp
z_delta_neighbor_snr_db
z_lap_energy_snr_db
```

If any required feature is missing, the script raises an error.

---

## Labels

The script supports either of the following label columns:
- `attack_observable`
- `attack_label`

If `attack_observable` is present, it is used first. Otherwise, the script falls back to `attack_label`.

---

## Activity masking

The code supports an activity mask to ignore inactive communication periods.

Priority:
1. if `tx_count` exists, activity is defined as `tx_count > 0`,
2. otherwise, if `z_tx_count` exists, activity is approximated using `z_tx_count > -0.5`,
3. otherwise, all timesteps are treated as active.

You can disable this behavior using:

```bash
--disable-activity-mask
```

---

## How local graphs are built

For each client, the script constructs a **star ego-graph**:
- the center node is the target client,
- neighbors are taken from the adjacency matrix,
- only **wireless neighbors** are kept,
- edges are added between the center node and each retained neighbor.

This means the current implementation does **not** use a full global graph per batch. It uses a local star-shaped graph centered around each client.

---

## Windowing and sequence modeling

Each client time series is converted into sliding windows of length `window_size`.

For every window, the model processes:
- raw node-level features,
- neighbor-derived features,
- node metadata,
- local graph structure.

The GCN extracts spatial information from the local graph, and the BiGRU models temporal dynamics across the window.

---

## Training objective

The local client loss combines three parts:
1. **timestep classification loss** using weighted cross-entropy,
2. **sequence-level auxiliary loss** encouraging attack detection at the window level,
3. **FedProx-style proximal penalty** to limit drift from the current global model.

This makes the training objective more stable under non-IID federated data.

---

## Running the script

### Minimal example

```bash
python federated_gcn_gru_passive_attacks.py \
    --data-root /path/to/data_root \
    --output-dir /path/to/output_dir
```

### Example closer to your original setup

```bash
python federated_gcn_gru_passive_attacks.py \
    --data-root /content/drive/MyDrive/Complex \
    --output-dir /content/drive/MyDrive/Complex/github_ready_outputs \
    --num-rounds 10
```

---

## Main command-line arguments

```text
--data-root              Path to adjacency, metadata, and client folders
--output-dir             Directory where outputs will be saved
--seed                   Random seed
--window-size            Sliding window length
--batch-size             Batch size
--learning-rate          Optimizer learning rate
--hidden-dim             Hidden dimension before GCN/GRU fusion
--gru-hidden-dim         Hidden size of the BiGRU
--gru-layers             Number of GRU layers
--num-rounds             Number of federated rounds
--gcn-dropout            Dropout in graph layers
--gru-dropout            Dropout in GRU layers
--weight-decay           Weight decay for Adam
--max-grad-norm          Gradient clipping threshold
--fedprox-mu             Proximal regularization strength
--lambda-seq             Weight of the auxiliary sequence loss
--fraction-fit           Fraction of available clients sampled each round
--disable-activity-mask  Disable tx-based masking
--calib-objective        attack_f1 or attack_fbeta
--calib-beta             Beta used when attack_fbeta is selected
--tau-min                Minimum tau for calibration sweep
--tau-max                Maximum tau for calibration sweep
--tau-step               Step size for tau sweep
--num-cpus               Number of CPUs for Ray simulation
```

---

## Outputs

The script saves the following files under `output_dir`:

### `best_val_params.npz`
Best global model parameters selected using validation **sequence AUPRC**.

### `calibrated_thresholds.json`
Final calibrated sequence rule based on validation data, including:
- best `tau`,
- best `m`,
- validation precision/recall/F1/FPR,
- confusion-matrix counts.

### `calibration_table.csv`
Full sweep over all tested `(tau, m)` combinations.

### `run_config.json`
Complete record of the experiment configuration used for that run.

---

## Reproducibility notes

The script sets seeds for:
- Python random,
- NumPy,
- PyTorch.

It also enables deterministic PyTorch behavior where possible. Exact bitwise reproducibility may still depend on:
- hardware,
- CUDA version,
- PyTorch version,
- PyTorch Geometric installation,
- Ray/Flower execution environment.

---

## Common pitfalls

### 1) No clients are discovered
Check that:
- the folder names follow `client_nodeX`,
- each wireless client has both `train.csv` and `val.csv`,
- `metadata_ohe.csv` correctly marks or infers wireless vs wired nodes.

### 2) Adjacency and node IDs do not match
Make sure:
- node IDs in `metadata_ohe.csv`,
- client folder suffixes,
- adjacency row/column ordering,

all refer to the same numbering system.

### 3) Missing required columns
If the script complains about missing columns, check:
- raw feature names,
- neighbor feature names,
- label column name,
- activity mask columns if you intend to use masking.

### 4) PyG installation issues
Install PyTorch first, then install the version of `torch-geometric` compatible with your Torch/CUDA setup.

---

## Suggested citation section

If this repository accompanies a paper, replace the placeholder below with the final citation.

```bibtex
@article{yourpaper2026,
  title   = {Federated GCN-GRU Detection of Passive Attacks in Smart-Grid Communications},
  author  = {Author One and Author Two},
  journal = {Under review},
  year    = {2026}
}
```

---

## Acknowledgment

This repository is a cleaned research codebase intended for reproducible experimentation and paper submission support. It preserves the main experimental logic of the original prototype while making assumptions, inputs, and outputs more explicit.
