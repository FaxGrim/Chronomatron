`timescale 1ns / 1ps
// Fixed seed ROM: 8 predefined nonzero 16-bit values. The patterns themselves
// are always calculated by sequence_generator, never stored as a 64-row ROM.
module sequence_rom (
    input wire [2:0] seed_index,
    output reg [15:0] seed_value
);
    always @* begin
        case (seed_index)
            3'd0: seed_value = 16'h1357;
            3'd1: seed_value = 16'hbeef;
            3'd2: seed_value = 16'h369d;
            3'd3: seed_value = 16'h47af;
            3'd4: seed_value = 16'h59c3;
            3'd5: seed_value = 16'h6e21;
            3'd6: seed_value = 16'h8b4d;
            3'd7: seed_value = 16'ha7f1;
            default: seed_value = 16'h1357;
        endcase
    end
endmodule
