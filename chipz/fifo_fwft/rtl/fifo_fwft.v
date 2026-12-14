// fifo_fwft.v
// First-Word-Fall-Through (FWFT) synchronous FIFO
// - Synchronous active-low reset (rst_n)
// - rd_data driven combinationally from mem[rd_ptr]
// - full, empty, almost_full, count are registered outputs
// - mem contents not cleared on reset

module fifo_fwft #(
    parameter integer DATA_W           = 8,
    parameter integer DEPTH            = 8,
    parameter integer ALMOST_FULL_LEVEL = 6
) (
    // Clock and reset
    input  wire                       clk,
    input  wire                       rst_n,

    // Write port
    input  wire                       wr_en,
    input  wire [DATA_W-1:0]          wr_data,
    output reg                        full,
    output reg                        almost_full,

    // Read port
    input  wire                       rd_en,
    output wire [DATA_W-1:0]          rd_data,
    output reg                        empty,

    // Status
    output reg  [$clog2(DEPTH):0]     count
);

    // -------------------------------------------------------------------------
    // Parameter validation (fires at time 0 in simulation)
    // -------------------------------------------------------------------------
    // synthesis translate_off
    initial begin
        if (DATA_W < 1)
            $fatal(1, "fifo_fwft: DATA_W must be >= 1 (got %0d)", DATA_W);
        if (DEPTH < 2)
            $fatal(1, "fifo_fwft: DEPTH must be >= 2 (got %0d)", DEPTH);
        if ((DEPTH & (DEPTH - 1)) != 0)
            $fatal(1, "fifo_fwft: DEPTH must be a power of two (got %0d)", DEPTH);
        if (ALMOST_FULL_LEVEL < 1 || ALMOST_FULL_LEVEL > DEPTH)
            $fatal(1, "fifo_fwft: ALMOST_FULL_LEVEL must be in [1, DEPTH] (got %0d)", ALMOST_FULL_LEVEL);
    end
    // synthesis translate_on

    // -------------------------------------------------------------------------
    // Local parameters
    // -------------------------------------------------------------------------
    localparam integer PTR_W   = $clog2(DEPTH);
    localparam integer COUNT_W = PTR_W + 1;

    // -------------------------------------------------------------------------
    // Storage array
    // -------------------------------------------------------------------------
    reg [DATA_W-1:0] mem [0:DEPTH-1];

    // -------------------------------------------------------------------------
    // Pointers
    // -------------------------------------------------------------------------
    reg [PTR_W-1:0] wr_ptr;
    reg [PTR_W-1:0] rd_ptr;

    // -------------------------------------------------------------------------
    // Qualified enable signals (defined once, shared everywhere)
    // -------------------------------------------------------------------------
    wire do_wr = wr_en && !full;
    wire do_rd = rd_en && !empty;

    // -------------------------------------------------------------------------
    // Combinational next-state for count (shared by count register and flags)
    // -------------------------------------------------------------------------
    wire [COUNT_W-1:0] count_next;

    assign count_next = (do_wr && !do_rd) ? count + {{(COUNT_W-1){1'b0}}, 1'b1} :
                        (do_rd && !do_wr) ? count - {{(COUNT_W-1){1'b0}}, 1'b1} :
                                            count;

    // -------------------------------------------------------------------------
    // Combinational read data (FWFT: no registered stage)
    // -------------------------------------------------------------------------
    assign rd_data = mem[rd_ptr];

    // -------------------------------------------------------------------------
    // Synchronous memory write
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (do_wr)
            mem[wr_ptr] <= wr_data;
    end

    // -------------------------------------------------------------------------
    // Write pointer
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n)
            wr_ptr <= {PTR_W{1'b0}};
        else if (do_wr)
            wr_ptr <= wr_ptr + {{(PTR_W-1){1'b0}}, 1'b1};
    end

    // -------------------------------------------------------------------------
    // Read pointer
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n)
            rd_ptr <= {PTR_W{1'b0}};
        else if (do_rd)
            rd_ptr <= rd_ptr + {{(PTR_W-1){1'b0}}, 1'b1};
    end

    // -------------------------------------------------------------------------
    // Occupancy counter
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n)
            count <= {COUNT_W{1'b0}};
        else
            count <= count_next;
    end

    // -------------------------------------------------------------------------
    // Status flags (registered, derived from count_next)
    // -------------------------------------------------------------------------
    always @(posedge clk) begin
        if (!rst_n) begin
            empty       <= 1'b1;
            full        <= 1'b0;
            almost_full <= 1'b0;
        end else begin
            empty       <= (count_next == {COUNT_W{1'b0}});
            full        <= (count_next == DEPTH[COUNT_W-1:0]);
            almost_full <= (count_next >= ALMOST_FULL_LEVEL[COUNT_W-1:0]);
        end
    end

endmodule
