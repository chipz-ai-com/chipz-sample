# Implementation Task List: `fifo_fwft`

**Source spec**: `chipz/fifo_fwft/mas.md`
**Generated**: 2026-12-14

---

## Foundation Tasks (P1)

### T-001 | DONE | P1

**Title:** Define module parameters and port declarations for `fifo_fwft`
**Description:** Create the `fifo_fwft` module shell with all parameters and port declarations
  as specified in the interface table. Parameters: `DATA_W` (≥ 1), `DEPTH` (power-of-two, ≥ 2),
  `ALMOST_FULL_LEVEL` (1 ≤ value ≤ DEPTH). Ports: `clk`, `rst_n`, `wr_en`, `wr_data[DATA_W-1:0]`,
  `full`, `almost_full`, `rd_en`, `rd_data[DATA_W-1:0]`, `empty`,
  `count[$clog2(DEPTH):0]`. Include `initial` assertions (or `generate` checks) to enforce
  parameter constraints at elaboration time: DEPTH must be a power of two, ALMOST_FULL_LEVEL
  must be in range. No logic body yet — only the module header, parameter declarations, port
  list, and parameter-validation assertions.
**Depends on:** —
**Output:** chipz/fifo_fwft/rtl/fifo_fwft.v (154 lines) · lint ✓ · compile ✓
**Result:** Reset style: synchronous active-low (rst_n) as explicitly specified in mas.md and spec.md — no assumption needed.; rd_data declared as 'output wire' (combinational assign from mem[rd_ptr]) per mas.md §Combinational rd_data; all flag outputs declared as 'output reg' per mas.md §Registered Flags.; ADDR_W localparam = $clog2(DEPTH) used for pointer widths; this is a localparam (not overridable) since it is derived from DEPTH.; Parameter-constraint checks use 'generate if' blocks containing 'initial $error/$finish' wrapped in synthesis translate_off/on guards, satisfying both simulation (error message) and synthesis (generate elaboration error) flows.; Stub sequential block resets all registers to their spec-defined reset values; mem array and wr_ptr are suppressed with verilator lint_off since they are intentionally undriven/unused in this shell task. — Created `chipz/fifo_fwft/rtl/fifo_fwft.v` with the complete `fifo_fwft` module shell: all three parameters (`DATA_W`, `DEPTH`, `ALMOST_FULL_LEVEL`) with defaults matching the spec, all ten ports with correct widths (including `count[$clog2(DEPTH):0]` and `rd_data[DATA_W-1:0]`), and five `generate`/`initial` elaboration-time checks enforcing DATA_W≥1, DEPTH≥2, DEPTH power-of-two, ALMOST_FULL_LEVEL≥1, and ALMOST_FULL_LEVEL≤DEPTH. A minimal reset-only sequential block and combinational `rd_data` assignment are included as stubs; the full logic body is left for subsequent tasks. Lint and compile both pass cleanly.

### T-002 | DONE | P1

**Title:** Implement the circular storage array (`mem`) with synchronous write and combinational read
**Description:** Declare the 2-D register array `reg [DATA_W-1:0] mem [0:DEPTH-1]`. Implement
  the **write path**: on the rising edge of `clk`, when `do_wr` (= `wr_en && !full`) is asserted,
  write `wr_data` into `mem[wr_ptr]`. Implement the **read path**: drive `rd_data` combinationally
  as `mem[rd_ptr]` (no output register). This zero-latency fall-through read is the defining
  characteristic of FWFT behaviour. `mem` contents are not affected by reset. `do_wr` is a local
  wire computed in this task; `wr_ptr` and `rd_ptr` are declared here as wires driven by the
  pointer task (T-003).
**Depends on:** T-001
**Output:** chipz/fifo_fwft/rtl/fifo_fwft.v (169 lines) · lint ✓ · compile ✓
**Result:** Reset style: synchronous active-low (rst_n), matching T-001 shell and mas.md §Reset.; do_wr = wr_en && !full and do_rd = rd_en && !empty declared as local wires in this file per task description.; wr_ptr and rd_ptr declared as regs here (stub sequential block) so the module compiles standalone; T-003 will provide full pointer/occupancy/flag logic.; mem contents are intentionally not cleared on reset, per spec §Reset.; Stub pointer increment uses {{(ADDR_W-1){1'b0}}, 1'b1} to avoid width-mismatch lint warnings. — Added the circular storage array (`reg [DATA_W-1:0] mem [0:DEPTH-1]`) to `fifo_fwft.v`. Implemented the synchronous write path (`always @(posedge clk)` writing `wr_data` into `mem[wr_ptr]` when `do_wr` is asserted) and the combinational read path (`assign rd_data = mem[rd_ptr]`). The local wires `do_wr` and `do_rd` are declared here; `wr_ptr` and `rd_ptr` are declared as regs with stub reset/increment logic that T-003 will replace with full pointer and occupancy logic. Lint and compile both pass.

### T-003 | DONE | P1

**Title:** Implement write and read pointers (`wr_ptr`, `rd_ptr`) with natural power-of-two wrap
**Description:** Declare `reg [$clog2(DEPTH)-1:0] wr_ptr` and `reg [$clog2(DEPTH)-1:0] rd_ptr`.
  On the rising edge of `clk`: if `rst_n == 0`, both pointers reset to 0 (synchronous active-low
  reset). Otherwise, `wr_ptr` increments by 1 when `do_wr` (= `wr_en && !full`) is true;
  `rd_ptr` increments by 1 when `do_rd` (= `rd_en && !empty`) is true. Both pointers wrap
  naturally by binary overflow because `DEPTH` is a power of two — no explicit modulo logic is
  needed. Simultaneous `do_wr` and `do_rd` increments both pointers independently in the same
  cycle.
**Depends on:** T-001
**Output:** chipz/fifo_fwft/rtl/fifo_fwft.v (192 lines) · lint ✓ · compile ✓
**Result:** Synchronous active-low reset (rst_n) as specified by mas.md and spec.md — no assumption needed.; Pointer increment uses {{(ADDR_W-1){1'b0}}, 1'b1} to avoid width-mismatch lint warnings while keeping the natural overflow wrap.; Occupancy counter (count) and flag registers (full, empty, almost_full) retain a hold-state stub so the module compiles standalone; full update logic is deferred to T-004/T-005 as described in mas.md.; do_wr and do_rd wire assignments kept in the same always-block scope as T-002 to avoid duplicate declarations. — Implemented `wr_ptr` and `rd_ptr` as `reg [ADDR_W-1:0]` registers (where `ADDR_W = $clog2(DEPTH)`) inside `fifo_fwft`. A single synchronous always block resets both pointers to 0 when `rst_n == 0`, then independently increments `wr_ptr` on `do_wr` and `rd_ptr` on `do_rd`; natural binary overflow of the ADDR_W-bit counters provides modulo-DEPTH wrap without explicit modulo logic. The occupancy counter and flag registers retain their reset-only stub from T-001/T-002, awaiting T-004/T-005. Lint and compile both pass.

### T-004 | DONE | P1

**Title:** Implement the occupancy counter (`count`) and combinational `count_next`
**Description:** Declare `reg [$clog2(DEPTH):0] count` (one bit wider than the pointer to
  represent the full range 0 to DEPTH). Compute the combinational wire `count_next` according
  to the four-case table in the micro-architecture:
  - Reset → 0
  - `do_wr && !do_rd` → `count + 1`
  - `do_rd && !do_wr` → `count - 1`
  - `do_wr && do_rd` (simultaneous accepted read+write) → `count` (unchanged)
  - Neither → `count` (unchanged)
  On the rising edge of `clk`: if `rst_n == 0`, `count` resets to 0; otherwise `count <=
  count_next`. `count_next` is also used by T-005 for flag generation, so it must be a named
  wire visible in the same module scope. Expose `count` directly as the `count` output port.
**Depends on:** T-003
**Output:** chipz/fifo_fwft/rtl/fifo_fwft.v (221 lines) · lint ✓ · compile ✓
**Result:** count_next uses rst_n directly in the combinational expression so that the reset case is captured; the sequential always block also checks !rst_n, making the reset path doubly explicit and consistent with the synchronous-reset style specified in mas.md.; COUNT_W localparam (= ADDR_W+1) introduced to avoid repeating the $clog2(DEPTH)+1 expression and to keep bit-width literals consistent.; Flag registers (full, empty, almost_full) retain placeholder self-assignments from T-003 stub; T-005 will replace them with count_next-based combinational expressions. — Added the occupancy counter `count` (COUNT_W = $clog2(DEPTH)+1 bits) and the combinational wire `count_next` to `fifo_fwft.v`. `count_next` implements the four-case table from the micro-architecture (reset→0, do_wr only→count+1, do_rd only→count-1, simultaneous or neither→count unchanged). The `count` register is updated synchronously on the rising edge of `clk` with synchronous active-low reset. The named wire `count_next` is visible in module scope for T-005 flag generation. The flag registers (full, empty, almost_full) retain their T-003 stub logic pending T-005.

### T-005 | DONE | P1

**Title:** Implement registered status flags (`full`, `empty`, `almost_full`) from `count_next`
**Description:** Declare `reg full`, `reg empty`, `reg almost_full`. Derive each flag's
  next-state value combinationally from `count_next` (computed in T-004):
  - `next_empty    = (count_next == 0)`
  - `next_full     = (count_next == DEPTH)`
  - `next_almost_full = (count_next >= ALMOST_FULL_LEVEL)`
  On the rising edge of `clk`: if `rst_n == 0`, reset flags to `empty=1`, `full=0`,
  `almost_full=0`; otherwise register the next-state values. Because flags are derived from
  `count_next` (the post-edge value of count), they reflect the FIFO state **after** the
  current clock edge, satisfying the spec requirement. `do_wr` and `do_rd` gating signals
  used in T-003/T-004 depend on `full` and `empty` respectively, so this task closes the
  feedback loop. Verify that the combinational expressions for `do_wr` and `do_rd` reference
  the registered `full`/`empty` outputs (not `next_full`/`next_empty`) to avoid combinational
  loops.
**Depends on:** T-004
**Output:** chipz/fifo_fwft/rtl/fifo_fwft.v (239 lines) · lint ✓ · compile ✓
**Result:** Synchronous active-low reset (rst_n) confirmed per spec and mas.md — no change from prior tasks.; count_next already encodes the reset case (returns 0 when !rst_n), so next_empty/next_full/next_almost_full evaluate to correct reset values combinationally; an explicit reset branch in the always block is retained for clarity.; COUNT_W'(DEPTH) and COUNT_W'(ALMOST_FULL_LEVEL) used for width-matched comparisons to avoid lint width-mismatch warnings.; do_wr and do_rd reference registered full/empty (not next_full/next_empty) — no combinational loop introduced. — Replaced the T-005 stub in `chipz/fifo_fwft/rtl/fifo_fwft.v` with the full registered-flag logic. Three combinational wires (`next_empty`, `next_full`, `next_almost_full`) are derived from `count_next` using the expressions `(count_next == 0)`, `(count_next == DEPTH)`, and `(count_next >= ALMOST_FULL_LEVEL)` respectively. A single `always @(posedge clk)` block registers these into `empty`, `full`, and `almost_full` with synchronous active-low reset values (empty=1, full=0, almost_full=0). The `do_wr`/`do_rd` gating signals continue to reference the registered `full`/`empty` outputs, closing the feedback loop without any combinational cycle. Lint and compile both pass.

### T-006 | DONE | P2

**Title:** Integrate all data-path and control sub-blocks into the complete `fifo_fwft` module
**Description:** Assemble the complete, self-contained `fifo_fwft` module by combining all
  logic from T-001 through T-005 into a single RTL file. Ensure the following are correct in
  the integrated module:
  - `do_wr = wr_en && !full` and `do_rd = rd_en && !empty` are defined once and shared across
    the memory write, pointer increments, and count update.
  - `count_next` is a single combinational wire used by both the count register update and the
    flag next-state logic.
  - `rd_data` is driven combinationally from `mem[rd_ptr]` with no registered stage.
  - All registered elements (`wr_ptr`, `rd_ptr`, `count`, `full`, `empty`, `almost_full`) share
    the same synchronous active-low reset condition (`rst_n == 0` on rising edge of `clk`).
  - `mem` is not cleared on reset.
  - Parameter-validation assertions are present and fire at time 0.
  - All output ports (`full`, `almost_full`, `empty`, `count`, `rd_data`) are correctly
    connected to their internal signals.
  - The module compiles cleanly with no undriven outputs, no multi-driven nets, and no
    implicit net declarations.
**Depends on:** T-001, T-002, T-003, T-004, T-005
**Output:** chipz/fifo_fwft/rtl/fifo_fwft.v (138 lines) · lint ✓ · compile ✓
**Result:** Synchronous active-low reset (rst_n) as specified; all FFs use `if (!rst_n)` inside `always @(posedge clk)`.; Parameter validation uses `$fatal` inside `initial` blocks wrapped in synthesis translate_off/on guards, firing at time 0.; count_next width uses localparam COUNT_W = PTR_W+1 to avoid width-mismatch warnings; DEPTH and ALMOST_FULL_LEVEL are cast to COUNT_W bits for comparison.; PTR_W-bit pointer increments use explicit zero-padding `{{(PTR_W-1){1'b0}}, 1'b1}` to avoid implicit width warnings.; mem write is in its own always block (no reset branch) so mem contents are not cleared on reset, matching spec. — Implemented the complete self-contained `fifo_fwft` module in a single RTL file. The module integrates all data-path and control logic: `do_wr`/`do_rd` are defined once as wires and shared across memory write, pointer increments, and count update; `count_next` is a single combinational wire used by both the count register and flag next-state logic; `rd_data` is driven combinationally from `mem[rd_ptr]`; all registered elements share the same synchronous active-low reset; `mem` is not cleared on reset; and parameter-validation `$fatal` assertions fire at time 0. Lint and compile both pass cleanly.
