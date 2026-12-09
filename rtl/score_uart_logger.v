`timescale 1ns / 1ps
// One ASCII CSV event per completed answer attempt:
// SSSS,M,L,R,TTTTT,EE\n
// SSSS=16-bit seed HEX, M=F/R, L=1..8, R=P/W/T, TTTTT=elapsed ms HEX,
// EE=8-position error mask HEX (0x01 means first position wrong).
// 20 bytes total; the PC script interprets this documented wire format.
module score_uart_logger #(
    parameter integer CLKS_PER_BIT = 868
) (
    input wire clk,
    input wire reset,
    input wire log_event,
    input wire [15:0] seed,
    input wire fixed_mode,
    input wire [2:0] level,
    input wire pass,
    input wire timeout,
    input wire [16:0] elapsed_ms,
    input wire [7:0] error_mask,
    output wire tx,
    output reg active
);
    reg [15:0] record_seed;
    reg [16:0] record_elapsed;
    reg [7:0] record_mask;
    reg record_fixed, record_pass, record_timeout;
    reg [2:0] record_level;
    reg [4:0] byte_index;
    reg [7:0] tx_data;
    reg tx_send;
    wire tx_busy;
    uart_tx #(.CLKS_PER_BIT(CLKS_PER_BIT)) uart (
        .clk(clk), .reset(reset), .send(tx_send), .data(tx_data),
        .tx(tx), .busy(tx_busy)
    );
    function [7:0] hex_ascii;
        input [3:0] nibble;
        begin
            hex_ascii = nibble < 10 ? 8'h30 + {4'd0,nibble} :
                        8'h41 + {4'd0,nibble} - 8'd10;
        end
    endfunction
    function [7:0] record_byte;
        input [4:0] idx;
        input [15:0] saved_seed;
        input [16:0] saved_elapsed;
        input saved_fixed, saved_pass, saved_timeout;
        input [2:0] saved_level;
        input [7:0] saved_mask;
        begin
            case (idx)
                0: record_byte = hex_ascii(saved_seed[15:12]);
                1: record_byte = hex_ascii(saved_seed[11:8]);
                2: record_byte = hex_ascii(saved_seed[7:4]);
                3: record_byte = hex_ascii(saved_seed[3:0]);
                4,6,8,10,16: record_byte = 8'h2c;
                5: record_byte = saved_fixed ? "F" : "R";
                7: record_byte = "1" + {5'd0,saved_level};
                9: record_byte = saved_timeout ? "T" : saved_pass ? "P" : "W";
                11: record_byte = hex_ascii({3'b000, saved_elapsed[16]});
                12: record_byte = hex_ascii(saved_elapsed[15:12]);
                13: record_byte = hex_ascii(saved_elapsed[11:8]);
                14: record_byte = hex_ascii(saved_elapsed[7:4]);
                15: record_byte = hex_ascii(saved_elapsed[3:0]);
                17: record_byte = hex_ascii(saved_mask[7:4]);
                18: record_byte = hex_ascii(saved_mask[3:0]);
                19: record_byte = 8'h0a;
                default: record_byte = 8'h00;
            endcase
        end
    endfunction
    always @(posedge clk) begin
        if (reset) begin
            active <= 0;
            byte_index <= 0;
            tx_send <= 0;
            tx_data <= 0;
            record_seed <= 0;
            record_elapsed <= 0;
            record_mask <= 0;
            record_fixed <= 0;
            record_pass <= 0;
            record_timeout <= 0;
            record_level <= 0;
        end else begin
            tx_send <= 0;
            if (log_event && !active) begin
                active <= 1;
                byte_index <= 0;
                record_seed <= seed;
                record_fixed <= fixed_mode;
                record_level <= level;
                record_pass <= pass;
                record_timeout <= timeout;
                record_elapsed <= elapsed_ms;
                record_mask <= timeout ? 8'd0 : error_mask;
            end else if (active && !tx_busy && !tx_send) begin
                tx_data <= record_byte(byte_index, record_seed, record_elapsed,
                    record_fixed, record_pass, record_timeout, record_level, record_mask);
                tx_send <= 1;
                if (byte_index == 19)
                    active <= 0;
                else
                    byte_index <= byte_index + 1'b1;
            end
        end
    end
endmodule
