# Micro-Architecture Specification: First-Word-Fall-Through FIFO (`fifo_fwft`)

**Source spec**: `chipz/fifo_fwft/spec.md`
**Generated**: 2026-12-14

---

## Overview

`fifo_fwft` is a synchronous, single-clock-domain FIFO with first-word-fall-through (FWFT)
semantics. The oldest stored entry is always presented on `rd_data` without any read-enable
latency; `rd_en` simply advances the read pointer to expose the next entry on the following
clock edge.

**Key design choices:**
- Circular buffer backed by a flat register array of `DEPTH × DATA_W` bits.
- Separate `wr_ptr` (write pointer) and `rd_ptr` (read pointer), each `$clog2(DEPTH)` bits
  wide, wrapping modulo `DEPTH`.
- A `count` register (`$clog2(DEPTH)+1` bits) tracks occupancy; `full` and `empty` are derived
  combinationally from `count` and registered one cycle later to meet the spec requirement that
  flags come from flip-flops.
- `rd_data` is driven **combinationally** from the storage array indexed by `rd_ptr`, giving
  zero-latency fall-through.
- Synchronous active-low reset (`rst_n`). Stored data is not cleared on reset; only the
  pointers, `count`, and flags are reset.

---

## Architecture Diagram

```mermaid
graph TD
    CLK["clk (rising edge)"]
    RSTN["rst_n"]

    subgraph Inputs
        WR_EN["wr_en"]
        WR_DATA["wr_data [DATA_W-1:0]"]
        RD_EN["rd_en"]
    end

    subgraph StorageArray["Storage Array (DEPTH x DATA_W)"]
        MEM["mem[0..DEPTH-1]"]
    end

    subgraph Pointers
        WR_PTR["wr_ptr - write pointer"]
        RD_PTR["rd_ptr - read pointer"]
    end

    subgraph OccupancyLogic["Occupancy Logic"]
        COUNT_REG["count - occupancy register"]
        FULL_REG["full (FF)"]
        EMPTY_REG["empty (FF)"]
        AF_REG["almost_full (FF)"]
    end

    subgraph Outputs
        RD_DATA["rd_data [DATA_W-1:0]"]
        FULL_OUT["full"]
        EMPTY_OUT["empty"]
        AF_OUT["almost_full"]
        COUNT_OUT["count"]
    end

    CLK --> WR_PTR
    CLK --> RD_PTR
    CLK --> COUNT_REG
    CLK --> FULL_REG
    CLK --> EMPTY_REG
    CLK --> AF_REG
    RSTN --> WR_PTR
    RSTN --> RD_PTR
    RSTN --> COUNT_REG
    RSTN --> FULL_REG
    RSTN --> EMPTY_REG
    RSTN --> AF_REG

    WR_EN --> MEM
    WR_DATA --> MEM
    WR_PTR --> MEM
    MEM --> RD_DATA
    RD_PTR --> RD_DATA

    WR_PTR --> OccupancyLogic
    RD_PTR --> OccupancyLogic
    COUNT_REG --> FULL_REG
    COUNT_REG --> EMPTY_REG
    COUNT_REG --> AF_REG

    FULL_REG --> FULL_OUT
    EMPTY_REG --> EMPTY_OUT
    AF_REG --> AF_OUT
    COUNT_REG --> COUNT_OUT
```

![Diagram 1](diagrams/fifo_fwft_diagram_1.svg)

```mermaid
stateDiagram-v2
    [*] --> EMPTY : rst_n asserted

    EMPTY --> EMPTY : rd_en (ignored)
    EMPTY --> PARTIAL : wr_en and not full
    PARTIAL --> EMPTY : rd_en removes last entry
    PARTIAL --> PARTIAL : wr_en only
    PARTIAL --> PARTIAL : rd_en only
    PARTIAL --> PARTIAL : wr_en and rd_en simultaneously
    PARTIAL --> FULL : wr_en fills last slot
    FULL --> FULL : wr_en (ignored)
    FULL --> PARTIAL : rd_en removes entry
```

![Diagram 2](diagrams/fifo_fwft_diagram_2.svg)

---

## Data Path

### Storage Array

- `mem` is a 2-D register array: `reg [DATA_W-1:0] mem [0:DEPTH-1]`.
- **Write path**: on a rising edge where `wr_en == 1` and `full == 0`, `wr_data` is written to
  `mem[wr_ptr]` and `wr_ptr` is incremented modulo `DEPTH`.
- **Read path**: `rd_data` is driven **combinationally** as `mem[rd_ptr]`. No registered read
  stage is needed; this is the mechanism that provides fall-through behaviour.
  - When the FIFO is empty, `rd_data` reflects `mem[rd_ptr]` but its value is unspecified by
    the spec (the pointer is not advanced, so it still points to the last-read slot).

### Pointer Arithmetic

| Pointer | Width | Increment condition |
|---------|-------|---------------------|
| `wr_ptr` | `$clog2(DEPTH)` | `wr_en && !full` on rising edge |
| `rd_ptr` | `$clog2(DEPTH)` | `rd_en && !empty` on rising edge |

Both pointers wrap naturally when `DEPTH` is a power of two (the spec mandates this), so no
explicit modulo logic is required — the natural overflow of the `$clog2(DEPTH)`-bit counter
wraps at `DEPTH`.

### Occupancy Counter

`count` is a `($clog2(DEPTH)+1)`-bit register updated each cycle:

| Condition | `count` next |
|-----------|-------------|
| Reset | 0 |
| `wr_en && !full && !(rd_en && !empty)` | `count + 1` |
| `rd_en && !empty && !(wr_en && !full)` | `count - 1` |
| Simultaneous accepted read and write | `count` (unchanged) |
| Neither accepted | `count` (unchanged) |

### Flag Generation

All flags are registered (flip-flop outputs), updated on every rising edge:

| Flag | Combinational next-state expression |
|------|-------------------------------------|
| `empty` | `count_next == 0` |
| `full` | `count_next == DEPTH` |
| `almost_full` | `count_next >= ALMOST_FULL_LEVEL` |

Where `count_next` is the combinational next value of `count` computed in the same cycle.
Because `count_next` is computed before the register update, the flags reflect the state
**after** the current edge, satisfying the spec requirement.

---

## Control Logic

### Write Enable Gating

```
do_wr = wr_en && !full
```

`do_wr` gates both the memory write and the `wr_ptr` increment.

### Read Enable Gating

```
do_rd = rd_en && !empty
```

`do_rd` gates the `rd_ptr` increment. The memory read is always combinational (no gate needed).

### Simultaneous Read/Write

When `do_wr && do_rd` are both true in the same cycle:
- `mem[wr_ptr]` is written with `wr_data`.
- `wr_ptr` increments.
- `rd_ptr` increments.
- `count` is unchanged (one entry added, one removed).
- `full` and `empty` are unchanged (count unchanged).

This is handled naturally by the independent pointer increments and the `count_next` logic.

### Reset Sequence

On a rising edge where `rst_n == 0`:
- `wr_ptr` → 0
- `rd_ptr` → 0
- `count` → 0
- `empty` → 1
- `full` → 0
- `almost_full` → 0
- `mem` contents are **not** cleared (spec §Reset).

---

## Interface Details

All ports are in the single `clk` clock domain. There are no handshake protocols beyond the
simple valid/ready-style `wr_en`/`full` and `rd_en`/`empty` pairs.

| Port | Direction | Width | Description |
|------|-----------|-------|-------------|
| `clk` | input | 1 | Clock. All state changes on the rising edge. |
| `rst_n` | input | 1 | Active-low synchronous reset. |
| `wr_en` | input | 1 | Write request; ignored when `full == 1`. |
| `wr_data` | input | DATA_W | Data to write; must be valid on the writing edge. |
| `full` | output | 1 | High when FIFO holds DEPTH entries. Registered. |
| `almost_full` | output | 1 | High when `count >= ALMOST_FULL_LEVEL`. Registered. |
| `rd_en` | input | 1 | Dequeue request; ignored when `empty == 1`. |
| `rd_data` | output | DATA_W | Oldest entry; combinational from `mem[rd_ptr]`. Valid when `empty == 0`. |
| `empty` | output | 1 | High when FIFO holds no entries. Registered. |
| `count` | output | $clog2(DEPTH)+1 | Number of entries currently stored (0 to DEPTH). Registered. |

### Write Protocol

1. Assert `wr_en` and present valid `wr_data`.
2. If `full == 0` at the rising edge, the write is accepted.
3. If `full == 1`, the write is silently ignored; `wr_data` need not be held.

### Read Protocol

1. If `empty == 0`, `rd_data` is already valid (no latency).
2. Assert `rd_en` to dequeue the current head entry.
3. On the next rising edge, `rd_data` shows the next oldest entry (if any).

### Back-Pressure

The caller must monitor `full` before asserting `wr_en`. There is no stall or retry mechanism;
writes to a full FIFO are dropped.

---

## Register Implementation

### Storage Array (`mem`)

```
reg [DATA_W-1:0] mem [0:DEPTH-1];
```

- Implemented as a flat array of flip-flops (or inferred block/distributed RAM for large
  depths).
- Write port: single-port, synchronous write on `do_wr`.
- Read port: asynchronous (combinational) read for `rd_data`.

### Write Pointer (`wr_ptr`)

```
reg [$clog2(DEPTH)-1:0] wr_ptr;
```

- Resets to 0.
- Increments by 1 on `do_wr`.
- Wraps naturally at `DEPTH` (power-of-two depth).

### Read Pointer (`rd_ptr`)

```
reg [$clog2(DEPTH)-1:0] rd_ptr;
```

- Resets to 0.
- Increments by 1 on `do_rd`.
- Wraps naturally at `DEPTH`.

### Occupancy Counter (`count`)

```
reg [$clog2(DEPTH):0] count;
```

- Resets to 0.
- Updated each cycle per the table in the Data Path section.
- One bit wider than the pointer to represent the full range 0 to DEPTH.

### Status Flags (`full`, `empty`, `almost_full`)

```
reg full, empty, almost_full;
```

- All registered; driven from combinational `count_next` expressions.
- Reset values: `empty = 1`, `full = 0`, `almost_full = 0`.

### Parameter Constraints

| Parameter | Constraint | Enforcement |
|-----------|-----------|-------------|
| `DATA_W` | ≥ 1 | Synthesis/lint check |
| `DEPTH` | Power of two, ≥ 2 | `initial` assertion or `generate` check |
| `ALMOST_FULL_LEVEL` | 1 ≤ value ≤ DEPTH | `initial` assertion |

---

## Timing and Clocking

### Clock Domain

Single clock domain: `clk`. All flip-flops are clocked on the rising edge of `clk`.

### Reset

- **Type**: Synchronous, active-low (`rst_n`).
- **Affected registers**: `wr_ptr`, `rd_ptr`, `count`, `full`, `empty`, `almost_full`.
- **Unaffected**: `mem` array contents (undefined after reset until written).
- Reset is applied on the rising edge when `rst_n == 0`.

### Timing Paths

| Path | Type | Notes |
|------|------|-------|
| `clk` → `full` | Registered | FF output; no combinational path to output |
| `clk` → `empty` | Registered | FF output |
| `clk` → `almost_full` | Registered | FF output |
| `clk` → `count` | Registered | FF output |
| `mem[rd_ptr]` → `rd_data` | Combinational | Array read; timing depends on DEPTH and DATA_W |
| `wr_data` → `mem[wr_ptr]` | Synchronous write | Setup/hold relative to `clk` |

### Critical Path

The critical timing path is likely:
1. `count` register → `count_next` combinational adder → `full`/`empty`/`almost_full` next-state
   logic → register setup. For typical DEPTH values (≤ 256) this is a short path.
2. `rd_ptr` register → address decode → `mem` array → `rd_data` output. For large arrays this
   may require pipelining (not required by the current spec).

### Constraints Guidance

- No multi-cycle paths.
- No false paths.
- `rd_data` is combinational; downstream logic must meet setup relative to `clk` if `rd_data`
  feeds registered logic.

---

## Design Decisions

### 1. Combinational `rd_data` for Fall-Through

**Decision**: `rd_data` is driven directly from `mem[rd_ptr]` without an output register.

**Rationale**: The spec requires that a write into an empty FIFO makes the data visible on
`rd_data` "right after the writing edge" (spec §Behavioral 3). A registered read path would
add one cycle of latency, violating this requirement. The combinational path is explicitly
permitted by the spec (§Timing).

### 2. Registered Flags and `count`

**Decision**: `full`, `empty`, `almost_full`, and `count` are all flip-flop outputs.

**Rationale**: The spec states "flags … come straight from flip-flops" (§Timing). This
eliminates glitches on status outputs and simplifies downstream timing closure.

### 3. `count`-Based Flag Derivation

**Decision**: `full` and `empty` are derived from `count_next` rather than from pointer
comparison.

**Rationale**: Using a single `count` register as the source of truth avoids the need for
a separate "full" bit or a pointer-width comparator. The `count` register is also directly
exposed as the `count` output, so no extra logic is needed.

### 4. Power-of-Two Depth for Natural Pointer Wrap

**Decision**: Pointers are `$clog2(DEPTH)`-bit counters that wrap by natural overflow.

**Rationale**: The spec mandates `DEPTH` is a power of two. Natural binary overflow is
equivalent to modulo-DEPTH arithmetic, removing the need for an explicit comparator and
mux on each pointer increment.

### 5. Synchronous Reset, Data Not Cleared

**Decision**: Reset only zeroes pointers and flags; `mem` contents are preserved.

**Rationale**: The spec explicitly states "Stored data is not cleared" on reset (§Reset).
Clearing the array would waste power and area and is unnecessary because `empty` prevents
stale data from being read.

### 6. Silent Drop on Overflow/Underflow

**Decision**: Writes when `full` and reads when `empty` are silently ignored.

**Rationale**: The spec states these are "ignored" (§Behavioral 1 & 2). No error flag or
interrupt is generated. If error detection is needed in future, an `overflow`/`underflow`
sticky flag could be added as a parameter-gated feature.
