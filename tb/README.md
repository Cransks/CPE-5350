| File | Purpose |
|---|---|
| `tb_rca.sv` | Verification of RCA addition, subtraction, carry propagation, boundary conditions, and randomized inputs |
| `tb_cla.sv` | Verification of CLA addition, subtraction, carry propagation, boundary conditions, and randomized inputs |
| `tb_cordic_rca_stage.sv` | Verification of RCA-based micro-rotations, threshold selection, bypass behavior, and signed arithmetic |
| `tb_cordic_cla_stage.sv` | Verification of CLA-based micro-rotations, threshold selection, bypass behavior, and signed arithmetic |
| `tb_cordic.sv` | Verification of numerical accuracy, pipeline latency, throughput, reset behavior, and functional equivalence across CORDIC architectures |
| `check_numeric.py` | Fixed-point numerical reference model and sine/cosine error analysis |