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
    input wire [3:0] failed_at, streak,
    input wire [7:0] failed_mask,
    input wire timed_out,
    input wire [15:0] input_elapsed_ms, input_left_ms,
    input wire [1:0] lives,
    input wire [11:0] total_wins,
    input wire keyboard_seen,
    output reg [11:0] rgb
);
    localparam [11:0] BACKGROUND = 12'h112, PANEL = 12'h223, LINE = 12'h345;
    localparam [11:0] WHITE = 12'heef, MUTED = 12'h9ab, ACCENT = 12'h5ed;
    localparam [11:0] GOOD = 12'h6e8, ALERT = 12'hf76;
    localparam [3:0] NO_TEXT = 0, TITLE = 1, METADATA = 2, STATUS = 3;
    localparam [3:0] HINT = 4, HINT_2 = 5, STATS = 6, TILE = 7, BIG_NUMBER = 8;

    reg [3:0] frame_state, frame_answer_count, frame_failed_at, frame_streak;
    reg [15:0] frame_seed;
    reg [3:0] frame_seed_number;
    reg frame_fixed, frame_timeout;
    reg [7:0] frame_failed_mask;
    reg [15:0] frame_elapsed_ms, frame_left_ms;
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
            frame_failed_at <= 0;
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
            frame_failed_at <= failed_at;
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
    // Seconds are derived from millisecond counters for readable on-screen hints.
    wire [15:0] left_secs = (frame_left_ms + 16'd999) / 16'd1000;
    wire [15:0] elapsed_secs = frame_elapsed_ms / 16'd1000;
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
    wire [1:0] heart_slot = heart_dx / 10'd24;
    wire [9:0] heart_local_x = heart_dx - heart_slot * 10'd24;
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

    // Stage 2. Convert a column in a fixed-width line to an ASCII character.
    reg [287:0] line;
    integer wrong_slot, wrong_i;
    reg [7:0] character, s2_character;
    reg [2:0] s2_x, s2_y;
    reg [11:0] s2_base, s2_ink;
    reg s2_heart;
    reg [11:0] s2_heart_ink;

    always @* begin
        line = 0;
        wrong_slot = 9;
        wrong_i = 0;
        case (s1_row)
            TITLE: line = "CHRONOMATRON                        ";
            METADATA: begin
                if (frame_state == `CM_MENU && !frame_fixed)
                    line = "RANDOM MODE   SEED LOCKS AT START   ";
                else begin
                    // Show the FIXED seed choice as a user-friendly number 1..8.
                    // In RANDOM mode the index slot is unused; the captured
                    // 16-bit hexadecimal seed is still visible to the solver.
                    if (frame_fixed) begin
                        line = "FIXED 0  SEED 0000  LV 0            ";
                        line[287 - 6*8 -: 8] = digit(frame_seed_number);
                        line[287 - 14*8 -: 8] = hex_digit(frame_seed[15:12]);
                        line[287 - 15*8 -: 8] = hex_digit(frame_seed[11:8]);
                        line[287 - 16*8 -: 8] = hex_digit(frame_seed[7:4]);
                        line[287 - 17*8 -: 8] = hex_digit(frame_seed[3:0]);
                        line[287 - 23*8 -: 8] = digit(level_digit);
                    end else begin
                        line = "RANDOM SEED 0000  LV 0              ";
                        line[287 - 12*8 -: 8] = hex_digit(frame_seed[15:12]);
                        line[287 - 13*8 -: 8] = hex_digit(frame_seed[11:8]);
                        line[287 - 14*8 -: 8] = hex_digit(frame_seed[7:4]);
                        line[287 - 15*8 -: 8] = hex_digit(frame_seed[3:0]);
                        line[287 - 21*8 -: 8] = digit(level_digit);
                    end
                end
            end
            STATUS: begin
                case (frame_state)
                    `CM_MENU: line = "SELECT SEED MODE                    ";
                    `CM_PREPARE, `CM_GENERATE: line = "GENERATING COLOR PATTERN            ";
                    `CM_WAIT_CLEAR, `CM_ARM_INPUT: line = "SET SW0 TO SW7 OFF                  ";
                    `CM_COUNTDOWN: line = "GET READY                           ";
                    `CM_SHOW: line = {"MEMORIZE   COLOR ", digit(shown), "/8", 128'd0};
                    `CM_GAP: line = "MEMORIZE                            ";
                    `CM_INPUT, `CM_CHECK: begin
                        line = "YOUR TURN 0/8   LEFT 00S           ";
                        line[287 - 10*8 -: 8] = digit(frame_answer_count);
                        line[287 - 22*8 -: 8] = digit(left_secs / 10);
                        line[287 - 23*8 -: 8] = digit(left_secs % 10);
                    end
                    `CM_LEVEL_CLEAR: line = "LEVEL CLEARED                       ";
                    `CM_WRONG: begin
                        if (frame_timeout)
                            line = "TIME LIMIT REACHED                  ";
                        else begin
                            line = "WRONG AT                            ";
                            wrong_slot = 9;
                            for (wrong_i = 0; wrong_i < 8; wrong_i = wrong_i + 1)
                                if (frame_failed_mask[wrong_i]) begin
                                    line[287 - wrong_slot*8 -: 8] = 8'h31 + wrong_i;
                                    wrong_slot = wrong_slot + 2;
                                end
                        end
                    end
                    `CM_COMPLETE: line = "GAME COMPLETED                      ";
                    `CM_GAME_OVER: begin
                        if (frame_timeout)
                            line = "GAME OVER - TIME OUT                ";
                        else begin
                            line = "GAME OVER WRONG AT                  ";
                            wrong_slot = 19;
                            for (wrong_i = 0; wrong_i < 8; wrong_i = wrong_i + 1)
                                if (frame_failed_mask[wrong_i]) begin
                                    line[287 - wrong_slot*8 -: 8] = 8'h31 + wrong_i;
                                    wrong_slot = wrong_slot + 2;
                                end
                        end
                    end
                    `CM_RETRY_INPUT: line = "TWO INPUTS AT ONCE                  ";
                    default: line = 0;
                endcase
            end
            HINT: begin
                case (frame_state)
                    `CM_MENU: line = frame_fixed ?
                        "FIXED SW8-10 OR F1-F8 TO PICK SEED  " :
                        "SW15 OFF RANDOM   ON FIXED         ";
                    `CM_PREPARE, `CM_GENERATE, `CM_WAIT_CLEAR, `CM_ARM_INPUT:
                        line = "LOWER ALL EIGHT COLOR SWITCHES      ";
                    `CM_COUNTDOWN, `CM_SHOW, `CM_GAP: line = "REMEMBER THE ORDER OF THE COLORS    ";
                    `CM_INPUT, `CM_CHECK: line = "FLIP A SWITCH OR Q W E R A S D F  ";
                    `CM_LEVEL_CLEAR: line = "BTND OR ENTER FOR NEXT LEVEL        ";
                    `CM_WRONG: line = "BTND OR ENTER TO RETRY LEVEL 1      ";
                    `CM_COMPLETE: line = "BTND OR ENTER TO PLAY AGAIN         ";
                    `CM_RETRY_INPUT: line = "BTND OR ENTER TO REPLAY THIS LEVEL  ";
                    `CM_GAME_OVER: line = "BTND OR ENTER TO PLAY AGAIN         ";
                    default: line = 0;
                endcase
            end
            HINT_2: begin
                case (frame_state)
                    `CM_MENU: line = "BTND OR ENTER TO START              ";
                    `CM_INPUT: line = frame_keyboard ?
                        "TILES MATCH SW0-7  KB USED           " :
                        "TILES BELOW MATCH SW0 TO SW7        ";
                    default: line = "BTNC OR ESC TO RETURN TO SEED MENU  ";
                endcase
            end
            STATS: begin
                line = "STREAK 0  WINS 000   LAST 00S      ";
                line[287 - 7*8 -: 8] = digit(frame_streak);
                line[287 - 15*8 -: 8] = digit(frame_wins[11:8]);
                line[287 - 16*8 -: 8] = digit(frame_wins[7:4]);
                line[287 - 17*8 -: 8] = digit(frame_wins[3:0]);
                line[287 - 26*8 -: 8] = digit(elapsed_secs / 10);
                line[287 - 27*8 -: 8] = digit(elapsed_secs % 10);
            end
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
