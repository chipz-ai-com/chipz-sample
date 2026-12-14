// Debouncer for a button or switch input.
//
// btn_in comes straight from a pin, so it is asynchronous to clk: it first
// goes through a two-flop synchronizer. btn_out then follows the synchronized
// input only after the input has held a new value for STABLE_CYCLES
// consecutive clock cycles; shorter glitches are ignored.

module debounce #(
    parameter integer STABLE_CYCLES = 1000  // cycles a new input value must hold (2 or more)
) (
    input  wire clk,
    input  wire rst_n,    // active-low synchronous reset
    input  wire btn_in,   // raw input, asynchronous to clk
    output reg  btn_out   // debounced level, low after reset
);
    localparam integer  CW   = $clog2(STABLE_CYCLES);
    localparam [CW-1:0] LAST = CW'(STABLE_CYCLES - 1);

    reg [1:0]    sync;    // sync[1] is the synchronized input
    reg [CW-1:0] count;   // cycles the synchronized input has differed from btn_out

    always @(posedge clk) begin
        if (!rst_n) begin
            sync    <= 2'b00;
            count   <= {CW{1'b0}};
            btn_out <= 1'b0;
        end else begin
            sync <= {sync[0], btn_in};
            if (sync[1] == btn_out) begin
                count <= {CW{1'b0}};
            end else if (count == LAST) begin
                btn_out <= sync[1];
                count   <= {CW{1'b0}};
            end else begin
                count <= count + 1'b1;
            end
        end
    end
endmodule
