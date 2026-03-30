# simple_SA Architecture Specification (AS)

## 1. Document Purpose

This document describes the implemented architecture of simple_SA in src/simple_SA, using prompt files only as reference.
The goal is to provide an engineering-style architecture baseline that can support design review, integration, and verification planning.

Scope includes:
- Overall system architecture and hierarchical decomposition
- Module responsibilities
- Inter-module interfaces and handshake contracts
- Data path and control path behavior in different execution stages
- Key implementation notes and risks found from RTL

Out of scope:
- Micro-optimizations and timing closure details
- Full UVM stimulus and scoreboarding strategy
- Reconfigurable mode behavior in src/reconfigurable_SA

---

## 2. Source Baseline

Primary RTL baseline analyzed:
- src/simple_SA/top.v
- src/simple_SA/control.v
- src/simple_SA/local_buffer.v
- src/simple_SA/share_buffer.sv
- src/simple_SA/result_buffer.sv
- src/simple_SA/array.v
- src/simple_SA/line.v
- src/simple_SA/tiny_lfu.v
- src/simple_SA/result_path.v
- src/simple_SA/simple_fifo.v


Note: This AS follows implemented RTL behavior when prompt and RTL differ.

---

## 3. Engineering Flow (Industrial-Style)

### 3.1 Requirement to Architecture Flow

1. Requirement intake
- Matrix multiplication acceleration with systolic array topology
- Distinct Preload and Compute stages

2. Architecture partitioning
- Control plane: stage FSM and execution gating
- Data ingress plane: local/share/result input buffering
- Compute plane: Array (8x8 Tiny_LFU)
- Egress plane: top-line result aggregation

3. Interface contract definition
- Valid-ready handshake for external ingress
- Valid-only propagation for most internal data channels
- Line-by-line and PE-by-PE fixed-width channels

4. RTL implementation and integration
- Top-level integration in TOP
- Explicit module-level channel wiring

5. Verification entry points
- Stage transition checks
- Buffer fill/drain checks
- Systolic data skew and accumulation checks

### 3.2 Review Focus

Recommended architecture review checkpoints:
- Stage transition correctness under boundary m/k/n
- Backpressure propagation correctness
- FIFO clear and re-entry behavior between tasks
- Consistency between readiness semantics and accepted data count

---

## 4. Top-Level Architecture

### 4.1 Block-Level View

TOP integrates:
- control: stage FSM (IDLE, CONFIG, PRELOAD, COMPUTE)
- local_buffer: receives 1024b local data, performs transpose-style staging, outputs 8x128b local lanes
- share_buffer: receives 1024b share data, stores into 8 FIFOs, issues lane data with startup skew + periodic issue
- result_buffer: receives 8x32b result seed stream, aligns/pipelines into per-lane FIFOs
- Array: 8 stacked Line modules (each 8 Tiny_LFU), with Result_Path inside Array for final 256b output

### 4.2 Logical Data Flow

1. local path (Preload stage)
- External local_in (1024b) -> local_buffer
- local_buffer emits 8 lanes x 128b plus per-lane local_valid and local_TTL
- TOP muxes these into Array data_in + local_in_valid + local_TTL

2. share path (Compute stage)
- External share_in (1024b) -> share_buffer -> 8 lanes x 128b + share_valid
- TOP muxes these into Array data_in + share_in_valid

3. result seed path (Compute stage)
- External result_in (8x32b) -> result_buffer -> per-lane result streams
- result_buffer output feeds Array line0 result inputs

4. result egress path
- Array line7 outputs -> Result_Path (inside Array)
- Result_Path aggregates to 256b result_out when 8 channel FIFOs all have data

---

## 5. Stage and Control Architecture

## 5.1 FSM States (control)

- IDLE
- CONFIG
- PRELOAD
- COMPUTE

State output encoding is one-hot.

### 5.2 Stage Transition Conditions

- IDLE -> CONFIG: mkn_valid
- CONFIG -> PRELOAD: local_valid
- PRELOAD -> COMPUTE: preload_end and share_valid
- COMPUTE -> PRELOAD: compute_end and local_valid
- COMPUTE -> CONFIG: compute_end and mkn_valid
- COMPUTE -> IDLE: compute_end and no higher-priority branch hit

Auxiliary forced return:
- force_idle can drive CONFIG/PRELOAD/COMPUTE return path in selected branches

### 5.3 Counter-Based Completion

- preload_valid_count increments in PRELOAD when local_ready and local_valid
- compute_valid_count increments in COMPUTE when share_ready and share_valid
- preload_end condition uses lb_preload_end and preload_valid_count == n_cfg
- compute_end condition uses sb_compute_end and compute_valid_count == m_cfg

### 5.4 External Ready Gating in TOP

- local_ready = preload_active and local_data_ready
- share_ready = compute_active and share_data_ready and result_buf_in_ready
- result_in_ready = compute_active and share_data_ready and result_buf_in_ready

This effectively ties share acceptance and result seed acceptance to a common gate.

---

## 6. Module Responsibility and Interface Contract

## 6.1 TOP

Responsibility:
- Integrate all planes
- Select data source for Array (local path in PRELOAD, share path otherwise)
- Export final aggregated result

Key interfaces:
- Inputs: local_in/share_in (1024b), result_in (256b), config m/k/n
- Outputs: local_ready/share_ready/result_in_ready/config_ready, result_out/result_out_valid

## 6.2 control

Responsibility:
- Global stage arbitration and lifecycle control
- Latch configuration registers m_cfg/k_cfg/n_cfg
- Generate stage-active flags

Key interfaces:
- Handshake/context inputs: mkn_valid, local_valid/local_ready, share_valid/share_ready
- Completion inputs: lb_preload_end, sb_compute_end
- Outputs: state flags, config_ready, latched m/k/n

## 6.3 local_buffer

Responsibility:
- Accept local data beats (1024b)
- Stage data in an internal 2D storage layout
- Perform transpose-style extraction to produce 8 line-local 128b outputs per cycle
- Generate local_TTL countdown

Key interfaces:
- In: data_in (1024b), data_in_valid, preload_active
- Out: data_in_ready, preload_end, local_out_0..7 (128b), local_out_valid_0..7, local_TTL_0..7

Behavior details:
- Buffer full threshold is derived from 8 input beats
- During preload_active and full condition, outputs 8 rounds (TTL from 7 down to 0)

## 6.4 share_buffer

Responsibility:
- Split each 1024b beat into 8x128b and push into 8 FIFOs
- Issue lane data in Compute with lane-dependent startup skew and periodic issue interval DELAY

Key interfaces:
- In: data_in (1024b), data_in_valid, compute_active
- Out: data_in_ready, compute_end, share_out_0..7 (128b), share_out_valid_0..7

Behavior details:
- Lane i starts after i-cycle startup delay
- Once started, lane attempts pop every DELAY cycles
- compute_end asserts after at least one fill and all FIFOs empty

## 6.5 result_buffer

Responsibility:
- Buffer external per-lane result seed stream before feeding Array line0
- Provide per-lane valid/ready read side toward Array

Key interfaces:
- In: data_in (8x32b), data_in_valid, compute_active
- Out: data_in_ready, result_out_0..7, result_out_valid_0..7
- In (from Array): result_out_ready_0..7 (read enable equivalent)

## 6.6 Array

Responsibility:
- Instantiate 8 Line modules in vertical chain
- Connect result propagation from lower line to upper line
- Feed top line results to Result_Path

Key interfaces:
- In: data_in (8x128b), local_in_valid[7:0], local_TTL bus, share_in_valid[7:0], result_in (8x32b), result_in_valid[7:0]
- Out: result_in_ready[7:0], result_out (256b), result_out_valid

## 6.7 Line

Responsibility:
- Instantiate 8 Tiny_LFU in horizontal chain
- Route local/share data from right to left across PEs
- Consume lower-line result inputs and output this line results upward

Key interfaces:
- In: data_in (128b), local_in_valid, local_TTL, share_in_valid
- In: result_in_0..7 + valid
- Out: result_in_ready_0..7
- Out: result_out_0..7 + valid

## 6.8 Tiny_LFU

Responsibility:
- Store local vector in preload
- Pass data and valid one stage left with 1-cycle delay
- Perform 4-way dot-product + accumulation pipeline in compute

Key interfaces:
- In: data_in (128b), local_in_valid, local_TTL, share_in_valid, result_in (32b), result_in_valid
- Out: data_out, local_out_valid, local_TTL_out, share_out_valid, result_out, result_out_valid, result_in_ready

Compute operation (integer arithmetic in current RTL):
- dot = sum from t=0 to 3 of local_reg[32t +: 32] times data_in[32t +: 32]
- result_out = dot + forwarded result seed

Pipeline latency:
- LAT default 4 cycles

## 6.9 Result_Path

Responsibility:
- Top-line result collector
- Per-channel FIFO buffering and 8-lane lockstep output packetization

Key interfaces:
- In: 8x (result_in_i, result_in_valid_i)
- Out: result_out (256b), result_out_valid

Output rule:
- result_out_valid only when all 8 FIFOs are non-empty

## 6.10 simple_fifo

Responsibility:
- Synchronous FIFO with simultaneous read/write support
- Optional clear input for phase reset

Key interfaces:
- In: write_en/write_data, read_en, clear
- Out: read_data, full, empty, write_ready, count

---

## 7. Data Path Details

## 7.1 Width and Granularity

- External local/share ingress beat: 1024 bits
- Array line input beat: 128 bits
- PE internal vector width: 4 x 32-bit lanes
- Result scalar lane width: 32 bits
- Final output packet width: 256 bits (8 lanes)

## 7.2 local_buffer Transpose Behavior

Internal storage is arranged to re-map incoming 1024b beats into per-line 128b words suitable for systolic preload order.
Conceptually:
- Input capture stores chunks by rows of 256 bits
- Output extraction reads 32-bit slices column-wise over preload_count
- This realizes a transpose-like stream transformation from host order to line-driving order

## 7.3 Array Data Mux (TOP)

- PRELOAD stage: Array data comes from local_buffer outputs
- Non-PRELOAD stage: Array data comes from share_buffer outputs
- local_in_valid/local_TTL and share_in_valid are independently provided to Array

## 7.4 Result Vertical Flow

- line0 uses result_buffer outputs as result_in
- line1..line7 each consume result outputs from previous line
- top line (line7) outputs go to Result_Path

---

## 8. Stage Timing Narrative

## 8.1 Configure Phase

1. Host drives mkn_valid and m/k/n.
2. control captures m_cfg/k_cfg/n_cfg when accepted by config_ready condition.
3. FSM moves to PRELOAD once local_valid is observed.

## 8.2 Preload Phase

1. local_buffer accepts 1024b local beats until full threshold.
2. local_buffer emits 8 rounds of 8x128b local vectors with TTL descending.
3. Tiny_LFU instances capture local vectors into local_reg when local_in_valid reaches each PE.
4. control monitors preload counters and local_buffer end flag for phase completion.

## 8.3 Compute Phase

1. share_buffer accepts share stream and schedules per-lane pop grants.
2. result_buffer accepts external result seed stream in lockstep gate with share acceptance.
3. Tiny_LFU performs pipelined dot+accumulate on share_valid events.
4. Per-line result values propagate upward and are buffered in Result_Path.
5. Result_Path emits 256b output packet whenever all lane FIFOs have data.
6. share_buffer compute_end and control counters determine compute completion.

---

## 9. Interface Matrix (Module to Module)

1. control -> TOP/global gating
- idle_active/config_active/preload_active/compute_active

2. TOP -> local_buffer
- data_in, data_in_valid, preload_active

3. local_buffer -> TOP/Array
- local_out_0..7, local_out_valid_0..7, local_TTL_0..7, preload_end

4. TOP -> share_buffer
- data_in, data_in_valid, compute_active

5. share_buffer -> TOP/Array
- share_out_0..7, share_out_valid_0..7, compute_end

6. TOP -> result_buffer
- result_in bus, result_in_valid, compute_active

7. result_buffer -> Array(line0)
- result_out_0..7, result_out_valid_0..7

8. Array(line0) -> result_buffer
- result_in_ready_0..7 (read side ready)

9. Array(line7) -> Result_Path
- result_out per-lane + valid

10. Result_Path -> TOP output
- result_out (256b), result_out_valid

---

## 10. Implementation Notes and Risks

The following are architecture-relevant observations from current RTL behavior:

1. local_buffer ready semantics
- data_in_ready depends on preload_active and data_in_valid and not-full.
- This is not a pure combinational ready policy and may differ from standard decoupled ready-valid convention.

2. share ingress acceptance is compute-gated
- In TOP, share_buffer data_in_valid is driven by share_valid and share_ready.
- Since share_ready itself requires compute_active, share data is effectively accepted only in Compute.

3. result seed acceptance coupled to share acceptance
- result_buffer input valid is gated with share_valid and share_ready.
- This enforces lockstep behavior between share and result seed streams.

4. Tiny_LFU result_in_ready policy
- result_in_ready is hard-tied to share_in_valid.
- Upstream must align result and share cadence accordingly.

5. Result_Path FIFO depth parameter
- Comment/history may mention depth 4, but current default parameter in RTL is FIFO_DEPTH=8.

These points should be explicitly reviewed in future architecture sign-off.

---

## 11. Suggested Verification Checklist (Architecture Level)

1. Stage transition coverage
- All legal FSM edges and forced return paths

2. Preload correctness
- 8-beat fill, 8-round emit, TTL descending correctness
- Data remap/transpose correctness against expected matrix order

3. Compute skew correctness
- Lane startup delay equals lane index
- Pop cadence equals DELAY cycles

4. PE arithmetic and latency
- Dot+accumulate correctness
- End-to-end latency consistency across line and array paths

5. Aggregation correctness
- Result_Path all-lane alignment and packetization

6. Backpressure and coupling checks
- share/result seed lockstep acceptance
- FIFO full/empty boundary behavior

---

## 12. Conclusion

simple_SA implements a staged systolic architecture with explicit separation of control, ingress buffering, 8x8 compute mesh, and egress aggregation.
Its current RTL forms a complete baseline suitable for iterative evolution toward reconfigurable modes, while preserving clear module boundaries for maintainability and verification.

