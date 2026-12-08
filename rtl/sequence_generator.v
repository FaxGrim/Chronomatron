`timescale 1ns / 1ps
// Deterministic Fisher-Yates shuffle driven by a 16-bit LFSR.
// Each generated pattern contains colors 0..7 exactly once.
// The same 16-bit seed + zero-based level always returns the same pattern.
module sequence_generator (
    input wire clk,
    input wire reset,
    input wire start,
    input wire [15:0] seed,
    input wire [2:0] level,
    output reg done,
    output reg [23:0] pattern
);
    reg [15:0] lfsr;
    reg [2:0] index;
    reg running;
    reg [15:0] mixed;
    reg [15:0] level_salt;
    wire [2:0] candidate = lfsr[2:0];
    // Polynomial x^16 + x^14 + x^13 + x^11 + 1, left-shift form.
    wire feedback = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
    wire [15:0] lfsr_next = {lfsr[14:0], feedback};
    always @* begin
        // Implement the eight constant multiplications as a simple lookup.
        // This is equivalent to 0x9E37 * (level+1) modulo 65536.
        case (level)
            3'd0: level_salt=16'h9e37;
            3'd1: level_salt=16'h3c6e;
            3'd2: level_salt=16'hdaa5;
            3'd3: level_salt=16'h78dc;
            3'd4: level_salt=16'h1713;
            3'd5: level_salt=16'hb54a;
            3'd6: level_salt=16'h5381;
            default: level_salt=16'hf1b8;
        endcase
        mixed = seed ^ level_salt;
    end
    always @(posedge clk) begin
        if (reset) begin
            lfsr <= 16'h0001;
            index <= 0;
            running <= 0;
            done <= 0;
            pattern <= {3'd7,3'd6,3'd5,3'd4,3'd3,3'd2,3'd1,3'd0};
        end else begin
            done <= 0;
            if (start) begin
                lfsr <= mixed == 0 ? 16'h0001 : mixed;
                pattern <= {3'd7, 3'd6, 3'd5, 3'd4, 3'd3, 3'd2, 3'd1, 3'd0};
                index <= 7;
                running <= 1;
            end else if (running) begin
                // Advance on *every* candidate, including rejected indices.
                lfsr <= lfsr_next;
                if (candidate <= index) begin
                    pattern[index*3 +: 3] <= pattern[candidate*3 +: 3];
                    pattern[candidate*3 +: 3] <= pattern[index*3 +: 3];
                    if (index == 1) begin
                        running <= 0;
                        done <= 1;
                    end else begin
                        index <= index - 1'b1;
                    end
                end
            end
        end
    end
endmodule
