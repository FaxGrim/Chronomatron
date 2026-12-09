`timescale 1ns / 1ps
`include "game_states.vh"

module game_renderer (
    input wire clk,
    input wire reset,
    input wire frame_end,
    input wire [9:0] x, y,
    input wire [3:0] state,
    input wire [15:0] seed,
    input wire [3:0] seed_number,
    input wire fixed_mode,
    input wire [2:0] level,
    input wire [1:0] countdown,
    input wire [2:0] color_id, show_index,
    input wire [3:0] answer_count,
    input wire [7:0] used,
    input wire [3:0] streak,
    input wire [7:0] failed_mask,
    input wire timed_out,
    input wire [16:0] input_elapsed_ms, input_left_ms,
    input wire [1:0] lives,
    input wire [11:0] total_wins,
    input wire keyboard_seen,
    output reg [11:0] rgb
);
    localparam [11:0] BACKGROUND = 12'h112, PANEL = 12'h223, LINE = 12'h345;
    localparam [11:0] WHITE = 12'heef, MUTED = 12'h9ab, ACCENT = 12'h5ed;
    localparam [11:0] GOOD = 12'h6e8, ALERT = 12'hf76;
    localparam [3:0] NO_TEXT = 0, TITLE = 1, METADATA = 2, STATUS = 3;
    localparam [3:0] HINT = 4, HINT_2 = 5, STATS = 6, TILE = 7, BIG_NUMBER = 8, STAGE_NAME = 9;

    reg [3:0] frame_state, frame_answer_count, frame_streak;
    reg [15:0] frame_seed;
    reg [3:0] frame_seed_number;
    reg frame_fixed, frame_timeout;
    reg [7:0] frame_failed_mask;
    reg [16:0] frame_elapsed_ms, frame_left_ms;
    reg [3:0] frame_flash;
    reg [2:0] frame_level, frame_color, frame_show_index;
    reg [1:0] frame_countdown;
    reg [7:0] frame_used;
    reg [11:0] frame_wins;
    reg frame_keyboard;
    reg [1:0] frame_lives;

    // A coherent snapshot is taken in vertical blanking.
    always @(posedge clk) begin
        if (reset) begin
            frame_state <= `CM_MENU;
            frame_seed <= 0;
            frame_seed_number <= 1;
            frame_fixed <= 1;
            frame_timeout <= 0;
            frame_failed_mask <= 0;
            frame_elapsed_ms <= 0;
            frame_left_ms <= 0;
            frame_flash <= 0;
            frame_level <= 0;
            frame_countdown <= 0;
            frame_color <= 0;
            frame_show_index <= 0;
            frame_answer_count <= 0;
            frame_used <= 0;
            frame_streak <= 0;
            frame_wins <= 0;
            frame_keyboard <= 0;
            frame_lives <= 3;
        end else if (frame_end) begin
            frame_state <= state;
            frame_seed <= seed;
            frame_seed_number <= seed_number;
            frame_fixed <= fixed_mode;
            frame_timeout <= timed_out;
            frame_failed_mask <= failed_mask;
            frame_elapsed_ms <= input_elapsed_ms;
            frame_left_ms <= input_left_ms;
            if (state == `CM_LEVEL_CLEAR || state == `CM_WRONG ||
                state == `CM_COMPLETE || state == `CM_GAME_OVER)
                frame_flash <= frame_flash + 1'b1;
            else
                frame_flash <= 0;
            frame_level <= level;
            frame_countdown <= countdown;
            frame_color <= color_id;
            frame_show_index <= show_index;
            frame_answer_count <= answer_count;
            frame_used <= used;
            frame_streak <= streak;
            frame_wins <= total_wins;
            frame_keyboard <= keyboard_seen;
            frame_lives <= lives;
        end
    end

    function [11:0] palette;
        input [2:0] id;
        begin
            case (id)
                3'd0: palette = 12'hf43; // Red
                3'd1: palette = 12'h47f; // Blue
                3'd2: palette = 12'hfe3; // Yellow
                3'd3: palette = 12'h3d5; // Green
                3'd4: palette = 12'ha5e; // Purple
                3'd5: palette = 12'hf83; // Orange
                3'd6: palette = 12'h3dc; // Cyan
                default: palette = 12'hf8c; // Pink
            endcase
        end
    endfunction

    function [7:0] digit;
        input [3:0] number;
        begin digit = 8'h30 + {4'b0, number}; end
    endfunction

    function [7:0] hex_digit;
        input [3:0] nibble;
        begin
            hex_digit = nibble < 10 ? 8'h30 + nibble : (8'h41 + nibble - 8'd10);
        end
    endfunction

    // Heart silhouette merged from FaxGrim/Chronomatron PR #2 (2026-12-08).
    // Preserve the team's widened 10-column, 8-row shape and 24-pixel spacing.
    function [9:0] heart_row;
        input [2:0] row_index;
        begin
            case (row_index)
                0: heart_row = 10'b0011001100;
                1: heart_row = 10'b0111111110;
                2, 3: heart_row = 10'b1111111111;
                4: heart_row = 10'b0111111110;
                5: heart_row = 10'b0011111100;
                6: heart_row = 10'b0001111000;
                7: heart_row = 10'b0000110000;
                default: heart_row = 10'b0000000000;
            endcase
        end
    endfunction

    function [127:0] level_name;
        input [2:0] index;
        begin
            case (index)
                0: level_name = "BEGINNER        ";
                1: level_name = "INTERMEDIATE    ";
                2: level_name = "HIGH            ";
                3: level_name = "GRAND           ";
                4: level_name = "SUPREME         ";
                5: level_name = "TRANSCENDENT    ";
                6: level_name = "METAPHYSIC      ";
                default: level_name = "ULTRASEQUENCER  ";
            endcase
        end
    endfunction

    // Stage 1. Locate the pixel inside the panel, a text row, or a color tile.
    // Slow-changing frame metadata is converted off the pixel-critical path.
    // The converter is fully pipelined; digits settle within 10 clocks after
    // frame_end, well before the first timer text row at y=128.
    wire [23:0] left_text, elapsed_text;
    chronomatron_ms_text #(.ROUND_UP(1)) left_converter (
        .clk(clk), .reset(reset), .ms(frame_left_ms), .ascii(left_text)
    );
    chronomatron_ms_text #(.ROUND_UP(0)) elapsed_converter (
        .clk(clk), .reset(reset), .ms(frame_elapsed_ms), .ascii(elapsed_text)
    );

    // Compact list of incorrect positions, ascending, with a space after
    // each digit. Each stage handles one bit with a constant-width shift.
    // This replaces an unrolled variable-index write into a 288-bit word.
    wire [127:0] wrong_text;
    reg [127:0] wrong_list [0:8];
    reg [7:0] wrong_bits [0:7];
    always @(posedge clk) begin
        if (reset) begin
            wrong_list[0] <= {16{8'h20}};
            wrong_bits[0] <= 0;
        end else begin
            wrong_list[0] <= {16{8'h20}};
            wrong_bits[0] <= frame_failed_mask;
        end
    end
    genvar w;
    generate for (w=0; w<8; w=w+1) begin : wrong_pipe
        localparam [7:0] ASCII_POSITION = 8'h38 - w;
        if (w<7) begin : carry_mask
            always @(posedge clk) begin
                if (reset) wrong_bits[w+1] <= 0;
                else wrong_bits[w+1] <= wrong_bits[w];
            end
        end
        always @(posedge clk) begin
            if (reset) begin
                wrong_list[w+1] <= {16{8'h20}};
            end else begin
                wrong_list[w+1] <= wrong_bits[w][7-w] ?
                    {ASCII_POSITION, 8'h20, wrong_list[w][127:16]} : wrong_list[w];
            end
        end
    end endgenerate
    assign wrong_text = wrong_list[8];
    reg [3:0] row, s1_row;
    reg [5:0] cell_slot, s1_slot;
    reg [2:0] glyph_x, glyph_y, s1_x, s1_y;
    reg [11:0] base, ink, s1_base, s1_ink;
    reg heart_pixel, s1_heart;
    reg [11:0] heart_ink, s1_heart_ink;
    wire [2:0] tile = x[8:6] - 3'd1;
    wire [3:0] shown = {1'b0, frame_show_index} + 4'd1;
    wire [3:0] level_digit = {1'b0, frame_level} + 4'd1;
    wire [9:0] big_x = x - 10'd288;
    wire [9:0] big_y = y - 10'd192;
    wire [9:0] heart_dx = x - 10'd520;
    wire [9:0] heart_dy = y - 10'd14;
    // Only three 24-pixel slots exist; no divide or multiply is required.
    wire [1:0] heart_slot = x < 10'd544 ? 2'd0 : x < 10'd568 ? 2'd1 : 2'd2;
    wire [9:0] heart_local_x = x < 10'd544 ? heart_dx :
                               x < 10'd568 ? x - 10'd544 : x - 10'd568;
    wire [3:0] heart_x = heart_local_x[4:1];
    wire [2:0] heart_y = heart_dy[3:1];
    wire [9:0] heart_bits = heart_row(heart_y);
    wire [9:0] tile_glyph_x = {4'd0, x[5:0]} - 10'd27;

    always @* begin
        row = NO_TEXT;
        cell_slot = x[9:4] - 6'd2;
        glyph_x = x[3:1];
        glyph_y = y[3:1];
        base = BACKGROUND;
        ink = WHITE;
        heart_pixel = 0;
        heart_ink = 12'hf45;

        if (x >= 32 && x < 608) begin
            if (y >= 108 && y < 316)
                base = PANEL;
            // A flashing success/failure frame makes the result obvious.
            if ((frame_state == `CM_LEVEL_CLEAR || frame_state == `CM_COMPLETE ||
                 frame_state == `CM_WRONG || frame_state == `CM_GAME_OVER) &&
                frame_flash[3] && y >= 108 && y < 316 &&
                (x < 38 || x >= 602 || y < 114 || y >= 310))
                base = frame_state == `CM_LEVEL_CLEAR || frame_state == `CM_COMPLETE ?
                       GOOD : ALERT;
            if ((y >= 96 && y < 98) || (y >= 316 && y < 318) ||
                (y >= 448 && y < 450))
                base = LINE;
            if (y >= 16 && y < 30) begin
                row = TITLE;
                ink = ACCENT;
            end else if (y >= 64 && y < 78) begin
                row = METADATA;
                ink = MUTED;
            end else if (y >= 80 && y < 94) begin
                row = STAGE_NAME;
                ink = ACCENT;
            end else if (y >= 128 && y < 142) begin
                row = STATUS;
                case (frame_state)
                    `CM_LEVEL_CLEAR, `CM_COMPLETE: ink = GOOD;
                    `CM_WRONG, `CM_RETRY_INPUT, `CM_GAME_OVER: ink = ALERT;
                    default: ink = WHITE;
                endcase
            end else if (y >= 336 && y < 350) begin
                row = HINT;
            end else if (y >= 368 && y < 382) begin
                row = HINT_2;
                ink = MUTED;
            end else if (y >= 464 && y < 478) begin
                row = STATS;
                ink = ACCENT;
            end
        end

        if (x >= 64 && x < 576) begin
            if (frame_state == `CM_SHOW && y >= 168 && y < 284)
                base = palette(frame_color);
            if (y >= 292 && y < 301 && x[5:0] >= 4 && x[5:0] < 60) begin
                base = LINE;
                if ((frame_state == `CM_SHOW || frame_state == `CM_GAP) &&
                    tile <= frame_show_index)
                    base = ACCENT;
                if ((frame_state == `CM_INPUT || frame_state == `CM_CHECK) &&
                    {1'b0, tile} < frame_answer_count)
                    base = GOOD;
            end
            // Filled color tiles with a strong outline around accepted colors.
            if (x[5:0] >= 4 && x[5:0] < 60 && y >= 394 && y < 424) begin
                if (x[5:0] < 7 || x[5:0] >= 57 || y < 397 || y >= 421)
                    base = frame_used[tile] ? WHITE : LINE;
                else
                    base = palette(tile);
            end
            if (x[5:0] >= 27 && x[5:0] < 37 && y >= 432 && y < 446) begin
                row = TILE;
                cell_slot = {3'd0, tile};
                glyph_x = tile_glyph_x[3:1];
            end
        end
        if (frame_state == `CM_COUNTDOWN && x >= 288 && x < 328 && y >= 192 && y < 248) begin
            row = BIG_NUMBER;
            glyph_x = big_x[5:3];
            glyph_y = big_y[5:3];
            ink = ACCENT;
        end
        if (x >= 520 && x < 592 && y >= 14 && y < 30 &&
            heart_slot < 3 && heart_local_x < 20 && heart_x < 10 && heart_y < 8 &&
            (heart_bits & (10'b1000000000 >> heart_x)) != 0) begin
            heart_pixel = 1;
            heart_ink = heart_slot < frame_lives ? 12'hf45 : 12'h556;
        end
    end

    always @(posedge clk) begin
        s1_row <= row;
        s1_slot <= cell_slot;
        s1_x <= glyph_x;
        s1_y <= glyph_y;
        s1_base <= base;
        s1_ink <= ink;
        s1_heart <= heart_pixel;
        s1_heart_ink <= heart_ink;
    end

    // Text content changes only with frame metadata. Register each complete
    // line independently of pixel position before the character lookup.
    reg [287:0] metadata_next, stage_name_next, status_next, hint_next, hint_2_next, stats_next;
    reg [287:0] metadata_line, stage_name_line, status_line, hint_line, hint_2_line, stats_line;
    always @* begin
        if (frame_state == `CM_MENU && !frame_fixed)
                    metadata_next = "RANDOM MODE   SEED LOCKS AT START   ";
                else if (frame_fixed) begin
                    metadata_next = {"FIXED ", digit(frame_seed_number), "  SEED ",
                            hex_digit(frame_seed[15:12]), hex_digit(frame_seed[11:8]),
                            hex_digit(frame_seed[7:4]), hex_digit(frame_seed[3:0]),
                            144'd0};
                end else begin
                    metadata_next = {"RANDOM SEED ", hex_digit(frame_seed[15:12]),
                            hex_digit(frame_seed[11:8]), hex_digit(frame_seed[7:4]),
                            hex_digit(frame_seed[3:0]), 160'd0};
                end
    end
    always @* begin
        stage_name_next = {"LEVEL ", digit(level_digit), " - ",
                                level_name(frame_level), 80'd0};
    end
    always @* begin
        case (frame_state)
                    `CM_MENU: status_next = "SELECT SEED MODE                    ";
                    `CM_PREPARE, `CM_GENERATE: status_next = "GENERATING COLOR PATTERN            ";
                    `CM_WAIT_CLEAR, `CM_ARM_INPUT: status_next = "SET SW0 TO SW7 OFF                  ";
                    `CM_COUNTDOWN: status_next = "GET READY                           ";
                    `CM_SHOW: status_next = {"MEMORIZE   COLOR ", digit(shown), "/8", 128'd0};
                    `CM_GAP: status_next = "MEMORIZE                            ";
                    `CM_INPUT, `CM_CHECK: begin
                        status_next = {"YOUR TURN ", digit(frame_answer_count), "/8   LEFT ",
                                left_text, "S", 88'd0};
                    end
                    `CM_LEVEL_CLEAR: status_next = "LEVEL CLEARED                       ";
                    `CM_WRONG: begin
                        if (frame_timeout)
                            status_next = "TIME LIMIT REACHED                  ";
                        else
                            status_next = {"WRONG AT ", wrong_text, {11{8'h20}}};
                    end
                    `CM_COMPLETE: status_next = "GAME COMPLETED                      ";
                    `CM_GAME_OVER: begin
                        if (frame_timeout)
                            status_next = "GAME OVER - TIME OUT                ";
                        else
                            status_next = {"GAME OVER WRONG AT ", wrong_text, {1{8'h20}}};
                    end
                    `CM_RETRY_INPUT: status_next = "TWO INPUTS AT ONCE                  ";
                    default: status_next = 0;
                endcase
    end
    always @* begin
        case (frame_state)
                    `CM_MENU: hint_next = frame_fixed ?
                        "FIXED SW8-10 OR F1-F8 TO PICK SEED  " :
                        "SW15 OFF RANDOM   ON FIXED         ";
                    `CM_PREPARE, `CM_GENERATE, `CM_WAIT_CLEAR, `CM_ARM_INPUT:
                        hint_next = "LOWER ALL EIGHT COLOR SWITCHES      ";
                    `CM_COUNTDOWN, `CM_SHOW, `CM_GAP: hint_next = "REMEMBER THE ORDER OF THE COLORS    ";
                    `CM_INPUT, `CM_CHECK: hint_next = "FLIP SWITCH OR PRESS KEYS 1 TO 8    ";
                    `CM_LEVEL_CLEAR: hint_next = "BTND OR ENTER FOR NEXT LEVEL        ";
                    `CM_WRONG: hint_next = "BTND OR ENTER TO RETRY LEVEL 1      ";
                    `CM_COMPLETE: hint_next = "BTND OR ENTER TO PLAY AGAIN         ";
                    `CM_RETRY_INPUT: hint_next = "BTND OR ENTER TO REPLAY THIS LEVEL  ";
                    `CM_GAME_OVER: hint_next = "BTND OR ENTER TO PLAY AGAIN         ";
                    default: hint_next = 0;
                endcase
    end
    always @* begin
        case (frame_state)
                    `CM_MENU: hint_2_next = "BTND OR ENTER TO START              ";
                    `CM_INPUT: hint_2_next = frame_keyboard ?
                        "TILES MATCH SW0-7  KB USED           " :
                        "TILES BELOW MATCH SW0 TO SW7        ";
                    default: hint_2_next = "BTNC OR ESC TO RETURN TO SEED MENU  ";
                endcase
    end
    always @* begin
        stats_next = {"STREAK ", digit(frame_streak), "  WINS ",
                        digit(frame_wins[11:8]), digit(frame_wins[7:4]),
                        digit(frame_wins[3:0]), "   LAST ",
                        elapsed_text, "S", 48'd0};
    end
    always @(posedge clk) begin
        metadata_line <= metadata_next;
        stage_name_line <= stage_name_next;
        status_line <= status_next;
        hint_line <= hint_next;
        hint_2_line <= hint_2_next;
        stats_line <= stats_next;
    end

    // Stage 2. Select an ASCII character from registered text lines.
    reg [287:0] line;
    reg [7:0] character, s2_character;
    reg [2:0] s2_x, s2_y;
    reg [11:0] s2_base, s2_ink;
    reg s2_heart;
    reg [11:0] s2_heart_ink;

    always @* begin
        case (s1_row)
            TITLE: line = "CHRONOMATRON                        ";
            METADATA: line = metadata_line;
            STAGE_NAME: line = stage_name_line;
            STATUS: line = status_line;
            HINT: line = hint_line;
            HINT_2: line = hint_2_line;
            STATS: line = stats_line;
            default: line = 0;
        endcase
        case (s1_row)
            TILE: character = digit({1'b0, s1_slot[2:0]});
            BIG_NUMBER: character = digit({2'b0, frame_countdown});
            default: character = s1_slot < 36 ? line[287 - {s1_slot, 3'b000} -: 8] : 8'h00;
        endcase
    end

    always @(posedge clk) begin
        s2_character <= character;
        s2_x <= s1_x;
        s2_y <= s1_y;
        s2_base <= s1_base;
        s2_ink <= s1_ink;
        s2_heart <= s1_heart;
        s2_heart_ink <= s1_heart_ink;
    end

    // Stage 3. Look up the 5-by-7 glyph and apply its foreground bit.
    wire glyph_on;
    font5x7 font (.character(s2_character), .column(s2_x), .row(s2_y), .pixel(glyph_on));
    always @(posedge clk)
        rgb <= s2_heart ? s2_heart_ink : glyph_on ? s2_ink : s2_base;
endmodule


// Convert a 17-bit millisecond count to three ASCII decimal seconds.
// The maximum rounded input is 132070 ms, so the hundreds digit is 0 or 1.
// Each stage performs a single compare/subtract with a compile-time constant.
// No combinational divider, modulo operator, or multicycle timing exception.
module chronomatron_ms_text #(
    parameter ROUND_UP = 0
) (
    input wire clk,
    input wire reset,
    input wire [16:0] ms,
    output wire [23:0] ascii
);
    reg [17:0] remainder [0:8];
    reg [8:0] bcd [0:9];
    always @(posedge clk) begin
        if (reset) begin
            remainder[0] <= 0;
            bcd[0] <= 0;
        end else begin
            remainder[0] <= {1'b0, ms} + (ROUND_UP ? 18'd999 : 18'd0);
            bcd[0] <= 0;
        end
    end
    genvar g;
    generate for (g=0; g<9; g=g+1) begin : convert_stage
        localparam [17:0] WEIGHT = g==0 ? 18'd100000 :
            g==1 ? 18'd80000 : g==2 ? 18'd40000 : g==3 ? 18'd20000 :
            g==4 ? 18'd10000 : g==5 ? 18'd8000 : g==6 ? 18'd4000 :
            g==7 ? 18'd2000 : 18'd1000;
        localparam [8:0] DIGIT_BIT = 9'd1 << (8-g);
        wire enough = remainder[g] >= WEIGHT;
        if (g<8) begin : carry_remainder
            always @(posedge clk) begin
                if (reset) remainder[g+1] <= 0;
                else remainder[g+1] <= enough ? remainder[g] - WEIGHT : remainder[g];
            end
        end
        always @(posedge clk) begin
            if (reset) begin
                bcd[g+1] <= 0;
            end else begin
                bcd[g+1] <= enough ? bcd[g] | DIGIT_BIT : bcd[g];
            end
        end
    end endgenerate
    assign ascii = {4'h3, 3'b000, bcd[9][8], 4'h3, bcd[9][7:4], 4'h3, bcd[9][3:0]};
endmodule
