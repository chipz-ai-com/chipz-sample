# Hardware Specification: First-Word-Fall-Through FIFO

**Source**: Chipz sample datasheet `fifo_fwft` (hand-authored)
**Generated**: 2026-12-14T10:00:00

## Overview

`fifo_fwft` is a synchronous FIFO with first-word-fall-through (FWFT) reads: the oldest entry
is already on `rd_data` whenever the FIFO is not empty, and `rd_en` removes it. Writes and reads
use the same clock.

**Key Features**:
- Configurable data width and depth (DATA_W, DEPTH)
- First-word-fall-through read port: no read latency
- `full`, `empty` and `almost_full` flags, and an occupancy `count`
- Writes when full and reads when empty are ignored

## Parameters

| Name | Default | Description |
|------|---------|-------------|
| DATA_W | 8 | Width of one entry in bits (1 or more) |
| DEPTH | 8 | Number of entries; a power of two, 2 or more |
| ALMOST_FULL_LEVEL | 6 | `almost_full` is high when `count` is at least this value (1 to DEPTH) |

## Interface Specifications

### Clock and Reset

- `clk` (input, 1-bit): Clock. All state changes on the rising edge.
- `rst_n` (input, 1-bit): Active-low **synchronous** reset.

### Write Port

- `wr_en` (input, 1-bit): Write request. Sampled on the rising edge.
- `wr_data` (input, DATA_W bits): Entry to write. Only needs to be valid on the writing edge.
- `full` (output, 1-bit): High when the FIFO holds DEPTH entries.
- `almost_full` (output, 1-bit): High when `count >= ALMOST_FULL_LEVEL`.

### Read Port

- `rd_en` (input, 1-bit): Remove the oldest entry. Sampled on the rising edge.
- `rd_data` (output, DATA_W bits): The oldest entry, valid whenever `empty == 0`. Its value
  while `empty == 1` is unspecified.
- `empty` (output, 1-bit): High when the FIFO holds no entries.

### Status

- `count` (output, $clog2(DEPTH)+1 bits): Number of entries in the FIFO, 0 to DEPTH.

## Behavioral Specifications

1. **Write**: on a rising edge where `wr_en == 1` and `full == 0` (as `full` was before that
   edge), `wr_data` is stored as the newest entry. When `full == 1`, `wr_en` is ignored and the
   FIFO is unchanged by it.
2. **Read**: on a rising edge where `rd_en == 1` and `empty == 0` (as before that edge), the
   oldest entry is removed. When `empty == 1`, `rd_en` is ignored.
3. **Fall-through**: `rd_data` always shows the oldest entry still in the FIFO. A write into an
   empty FIFO appears on `rd_data` right after the writing edge, together with `empty` going
   low. After a read, `rd_data` shows the next oldest entry right after the reading edge.
4. **Simultaneous read and write**: when both are accepted on the same edge, the oldest entry is
   removed, the new entry is stored, and `count` is unchanged. When the FIFO is full, the write
   is ignored even if a read is accepted on the same edge; when it is empty, the read is ignored
   even if a write is accepted on the same edge.
5. **Order**: entries leave in the order they were written.
6. **Flags**: `full`, `empty`, `almost_full` and `count` describe the state after each edge and
   change only on rising edges.

## Reset

When `rst_n == 0` at a rising edge, the FIFO becomes empty, discarding every entry. Stored data
is not cleared.

| Signal | Reset value |
|--------|-------------|
| `empty` | 1 |
| `full` | 0 |
| `almost_full` | 0 |
| `count` | 0 |

## Timing

- Single clock domain. `full`, `empty`, `almost_full` and `count` come straight from
  flip-flops.
- `rd_data` may be driven combinationally from the storage array by the read pointer.

## Open Questions

None.
