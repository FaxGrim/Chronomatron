`timescale 1ns / 1ps
// Standard 8-N-1 UART transmitter; 100 MHz / 115200 baud by default.
module uart_tx #(
    parameter integer CLKS_PER_BIT = 868
) (
    input wire clk,
    input wire reset,
    input wire send,
    input wire [7:0] data,
    output reg tx,
    output reg busy
);
    localparam integer CW = $clog2(CLKS_PER_BIT + 1);
    reg [CW-1:0] baud_count;
    reg [3:0] bit_index;
    reg [9:0] frame;
    always @(posedge clk) begin
        if (reset) begin
            tx <= 1'b1;
            busy <= 0;
            baud_count <= 0;
            bit_index <= 0;
            frame <= 10'h3ff;
        end else if (!busy) begin
            tx <= 1'b1;
            if (send) begin
                frame <= {1'b1, data, 1'b0};
                baud_count <= CLKS_PER_BIT - 1;
                bit_index <= 0;
                tx <= 1'b0;
                busy <= 1;
            end
        end else if (baud_count == 0) begin
            if (bit_index == 9) begin
                tx <= 1;
                busy <= 0;
            end else begin
                bit_index <= bit_index + 1'b1;
                tx <= frame[bit_index + 1'b1];
                baud_count <= CLKS_PER_BIT - 1;
            end
        end else
            baud_count <= baud_count - 1'b1;
    end
endmodule
