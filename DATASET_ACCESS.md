# Dataset Access

This repository expects a dataset root containing:

- `network_adjacency.csv`
- `metadata_ohe.csv`
- `clients/client_nodeX/train.csv`
- `clients/client_nodeX/val.csv`
- optionally `clients/client_nodeX/test.csv`

## Availability

The dataset associated with this training pipeline is generated from the public repository:

`https://github.com/bochraagha/smartgrid-passive-attack-dataset-generator`

This means the data is intended to be reproducible through the public dataset-generation pipeline rather than bundled directly inside this repository.

## How this repository relates to the dataset generator

- The **dataset generator repository** is responsible for creating the synthetic passive-attack dataset.
- The **current repository** is responsible for federated training, validation-based model selection, and sequence-level threshold calibration using the generated dataset.

If needed for review, the expected output of the generator should be organized so that this repository can read the following files:

```text
<data_root>/
├── network_adjacency.csv
├── metadata_ohe.csv
└── clients/
    ├── client_node0/
    │   ├── train.csv
    │   ├── val.csv
    │   └── test.csv   # optional
    ├── client_node1/
    │   ├── train.csv
    │   ├── val.csv
    │   └── test.csv   # optional
    └── ...
```

## Required alignment

The following identifiers must match exactly:

1. adjacency row and column order in `network_adjacency.csv`
2. values in the `node` column of `metadata_ohe.csv`
3. folder names such as `client_node0`, `client_node1`, and so on

## Required client feature groups

### Raw temporal features
- `z_snr_minus_csi_db`
- `z_snr_db`
- `z_packet_error`
- `z_per_logit`
- `z_latency_smooth`
- `z_snr_innov_var`
- `z_csi_innov_var`
- `z_snr_ac1`
- `z_dcsi_qspread`
- `z_dcsi_iqr`

### Neighbor-derived features
- `z_avg_neighbor_snr_db`
- `z_avg_neighbor_packet_error`
- `z_avg_neighbor_latency_smooth`
- `z_avg_neighbor_csi_amp`
- `z_rho_like_snr_db`
- `z_rho_like_packet_error`
- `z_rho_like_latency_smooth`
- `z_rho_like_csi_amp`
- `z_delta_neighbor_snr_db`
- `z_lap_energy_snr_db`
