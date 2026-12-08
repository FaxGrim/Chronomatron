`timescale 1ns / 1ps
// Bit n = 1 means the answer at 1-based position n+1 was incorrect.
module answer_checker (
    input wire [23:0] expected,
    input wire [23:0] answer,
    output wire correct,
    output reg [3:0] wrong_position,
    output reg [7:0] wrong_mask
);
    integer i;
    assign correct = (wrong_mask == 0);
    always @* begin
        wrong_mask = 0;
        wrong_position = 0;
        for (i = 0; i < 8; i = i + 1) begin
            if (expected[i*3 +: 3] != answer[i*3 +: 3]) begin
                wrong_mask[i] = 1'b1;
                if (wrong_position == 0)
                    wrong_position = i + 1;
            end
        end
    end
endmodule
