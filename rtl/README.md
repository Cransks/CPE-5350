| File | Purpose |
|---|---|
| `full_adder.sv` | Single-bit full adder |
| `rca.sv` | Parameterized ripple-carry adder |
| `cla.sv` | Parameterized Sklansky carry-lookahead adder |
| `cordic_add.sv` | Configurable RCA or CLA addition and subtraction |
| `cordic_candidate.sv` | Parallel positive and negative candidate rotation calculations |
| `cordic_rotation_stage.sv` | Scale-free micro-rotation stage with constant coefficients, threshold selection, and bypass logic |
| `cordic_rca_stage.sv` | Micro-rotation stage configured to use only RCAs |
| `cordic_cla_stage.sv` | Micro-rotation stage configured to use only CLAs |
| `cordic.sv` | Five-stage pipelined CORDIC datapath with initialization, adder configuration, and quadrant correction |
| `cordic_rca.sv` | All-RCA synthesis top with 54 RCAs |
| `cordic_cla.sv` | All-CLA synthesis top with 54 CLAs |
| `cordic_hybrid.sv` | Hybrid synthesis top configurable for 27 CLAs and 27 RCAs or 18 CLAs and 36 RCAs |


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

## Full CORDIC pipeline

```mermaid
flowchart TD
    IN["Input angle (θ)"]

    IN --> S0["Stage 0: Initialization and angle folding"]

    S0 --> S1["Stage 1: ±16°"]
    S1 --> S2["Stage 2: ±10°, ±4°"]
    S2 --> S3["Stage 3: ±3°, ±1°"]
    S3 --> S4["Stage 4: ±1°, ±0.25°"]
    S4 --> S5["Stage 5: ±0.25°, ±0.0625°"]

    S5 --> Q[Quadrant correction]
    Q --> O[Output formatting]

    O --> COS["cos(θ)"]
    O --> SIN["sin(θ)"]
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

