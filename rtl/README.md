| File | Purpose |
|---|---|
| `full_adder.sv` | Single-bit full adder |
| `rca.sv` | Parameterized ripple-carry adder |
| `cla.sv` | Carry-lookahead adder |
| `cordic_rca_stage.sv` | RCA-based scale-free CORDIC micro-rotation |
| `cordic_cla_stage.sv` | CLA-based scale-free CORDIC micro-rotation |
| `cordic.sv` | Five-stage pipelined CORDIC datapath with mutually exclusive micro-rotations |
| `cordic_rca.sv` | All-RCA architecture synthesis top |
| `cordic_cla.sv` | All-CLA architecture synthesis top |
| `cordic_hybrid.sv` | Hybrid architecture synthesis top with 24 CLAs and 24 RCAs |



## Module hierarchy

```mermaid
flowchart TD
    cordic_rca --> cordic
    cordic_hybrid --> cordic
    cordic_cla --> cordic

    cordic --> cordic_rca_stage
    cordic --> cordic_cla_stage
    cordic --> cordic_rotation_stage

    cordic_rca_stage --> cordic_rotation_stage
    cordic_cla_stage --> cordic_rotation_stage

    cordic_rotation_stage --> cordic_candidate
    cordic_candidate --> cordic_add

    cordic_add --> rca
    cordic_add --> cla

    rca --> full_adder
```

## Flow chart of a single RCA/CLA stage

```mermaid
flowchart TD
    IN["Inputs (x, y, z)"]

    IN --> H[High-angle multipliers]
    IN --> L[Low-angle multipliers]
    IN --> T[Threshold logic]
    IN --> B[Bypass]

    H --> HP["Positive high-angle rotation (3 adders)"]
    H --> HN["Negative high-angle rotation (3 adders)"]

    L --> LP["Positive low-angle rotation (3 adders)"]
    L --> LN["Negative low-angle rotation (3 adders)"]

    HP --> MUX[Output MUX]
    HN --> MUX
    LP --> MUX
    LN --> MUX
    B --> MUX

    T -.-> MUX

    MUX --> OUT["Outputs (x', y', z')"]
```