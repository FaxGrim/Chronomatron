`timescale 1ns / 1ps
`include "game_states.vh"

module game_fsm #(
    parameter [15:0] COUNTDOWN_MS = 1000,
    parameter [15:0] FIRST_COLOR_MS = 1500,
    parameter [15:0] COLOR_STEP_MS = 100,
    parameter [15:0] GAP_MS = 180,
    parameter [16:0] INPUT_LIMIT_L1_MS = 17'd120000,
    parameter [16:0] INPUT_LIMIT_STEP_MS = 17'd15000
) (
    input wire clk,
    input wire reset,
    input wire ms_tick,
    input wire start,
    input wire restart,
    input wire switches_clear,
    input wire [15:0] requested_seed,
    input wire requested_fixed_mode,
    input wire generator_done,
    input wire [3:0] answer_count,
    input wire multiple_inputs,
    input wire correct,
    input wire [7:0] wrong_mask,
    output reg [3:0] state,
    output reg [1:0] lives,
    output reg [15:0] seed,
    output reg fixed_mode,
    output reg [2:0] level,
    output reg [2:0] show_index,
    output reg [1:0] countdown,
    output reg [7:0] failed_mask,
    output reg timed_out,
    output reg [16:0] input_elapsed_ms,
    output reg [16:0] input_left_ms,
    output wire accept_answer,
    output wire clear_answer,
    output wire generate_start,
    output wire level_passed,
    output wire reset_streak,
    output wire attempt_done
);
    reg [15:0] remaining_ms;
    reg [15:0] color_ms;
    localparam [15:0] LATE_COLOR_STEP_MS = COLOR_STEP_MS << 1;
    wire time_up = ms_tick && remaining_ms == 1;

    // 120,105,90,75,60,45,30,15 seconds. A 17-bit ms counter
    // can represent 120000; the separate color/countdown timer stays 16-bit.
    // Select precomputed constants; avoid a runtime multiplier/subtractor.
    reg [16:0] current_input_limit;
    always @* begin
        case (level)
            3'd0: current_input_limit = INPUT_LIMIT_L1_MS;
            3'd1: current_input_limit = INPUT_LIMIT_L1_MS - 1 * INPUT_LIMIT_STEP_MS;
            3'd2: current_input_limit = INPUT_LIMIT_L1_MS - 2 * INPUT_LIMIT_STEP_MS;
            3'd3: current_input_limit = INPUT_LIMIT_L1_MS - 3 * INPUT_LIMIT_STEP_MS;
            3'd4: current_input_limit = INPUT_LIMIT_L1_MS - 4 * INPUT_LIMIT_STEP_MS;
            3'd5: current_input_limit = INPUT_LIMIT_L1_MS - 5 * INPUT_LIMIT_STEP_MS;
            3'd6: current_input_limit = INPUT_LIMIT_L1_MS - 6 * INPUT_LIMIT_STEP_MS;
            default: current_input_limit = INPUT_LIMIT_L1_MS - 7 * INPUT_LIMIT_STEP_MS;
        endcase
    end

    assign accept_answer = state == `CM_INPUT && !restart;
    assign clear_answer = restart || state == `CM_MENU || state == `CM_PREPARE ||
                          state == `CM_ARM_INPUT || state == `CM_GAME_OVER;
    assign generate_start = state == `CM_PREPARE && !restart;
    assign level_passed = state == `CM_CHECK && correct && !timed_out && !restart;
    assign attempt_done = state == `CM_CHECK && !restart;
    assign reset_streak = restart || (state == `CM_CHECK && (timed_out || !correct)) ||
                          (start && (state == `CM_MENU || state == `CM_COMPLETE));

    always @(posedge clk) begin
        if (reset || restart) begin
            state <= `CM_MENU;
            lives <= 3;
            seed <= 16'h0001;
            fixed_mode <= 1;
            level <= 0;
            show_index <= 0;
            countdown <= 0;
            failed_mask <= 0;
            timed_out <= 0;
            remaining_ms <= 0;
            color_ms <= FIRST_COLOR_MS;
            input_elapsed_ms <= 0;
            input_left_ms <= 0;
        end else begin
            if (ms_tick && remaining_ms != 0)
                remaining_ms <= remaining_ms - 1'b1;
            case (state)
                `CM_MENU, `CM_COMPLETE, `CM_WRONG, `CM_GAME_OVER: if (start) begin
                    // A fresh game captures a fresh random seed at Start.
                    // A wrong-answer retry intentionally preserves the active seed.
                    if (state == `CM_MENU || state == `CM_COMPLETE ||
                        state == `CM_GAME_OVER) begin
                        seed <= requested_seed;
                        fixed_mode <= requested_fixed_mode;
                    end
                    if (state == `CM_COMPLETE || state == `CM_GAME_OVER)
                        lives <= 3;
                    level <= 0;
                    color_ms <= FIRST_COLOR_MS;
                    failed_mask <= 0;
                    timed_out <= 0;
                    state <= `CM_PREPARE;
                end

                `CM_PREPARE: state <= `CM_GENERATE;

                `CM_GENERATE: if (generator_done)
                    state <= `CM_WAIT_CLEAR;

                `CM_WAIT_CLEAR: if (switches_clear) begin
                    remaining_ms <= COUNTDOWN_MS;
                    countdown <= 3;
                    show_index <= 0;
                    state <= `CM_COUNTDOWN;
                end

                `CM_COUNTDOWN: if (time_up) begin
                    if (countdown == 1) begin
                        remaining_ms <= color_ms;
                        state <= `CM_SHOW;
                    end else begin
                        countdown <= countdown - 1'b1;
                        remaining_ms <= COUNTDOWN_MS;
                    end
                end

                `CM_SHOW: if (time_up) begin
                    if (show_index == 7)
                        state <= `CM_ARM_INPUT;
                    else begin
                        remaining_ms <= GAP_MS;
                        state <= `CM_GAP;
                    end
                end

                `CM_GAP: if (time_up) begin
                    show_index <= show_index + 1'b1;
                    remaining_ms <= color_ms;
                    state <= `CM_SHOW;
                end

                `CM_ARM_INPUT: if (switches_clear) begin
                    input_elapsed_ms <= 0;
                    input_left_ms <= current_input_limit;
                    timed_out <= 0;
                    state <= `CM_INPUT;
                end

                `CM_INPUT: begin
                    if (answer_count == 8) begin
                        timed_out <= 0;
                        state <= `CM_CHECK;
                    end else if (multiple_inputs)
                        state <= `CM_RETRY_INPUT;
                    else if (ms_tick) begin
                        if (input_elapsed_ms != 17'h1ffff)
                            input_elapsed_ms <= input_elapsed_ms + 1'b1;
                        if (input_left_ms <= 1) begin
                            input_left_ms <= 0;
                            timed_out <= 1;
                            state <= `CM_CHECK;
                        end else
                            input_left_ms <= input_left_ms - 1'b1;
                    end
                end

                `CM_CHECK: begin
                    failed_mask <= timed_out ? 0 : wrong_mask;
                    if (timed_out || !correct) begin
                        if (lives <= 1) begin
                            lives <= 0;
                            state <= `CM_GAME_OVER;
                        end else begin
                            lives <= lives - 1'b1;
                            state <= `CM_WRONG;
                        end
                    end else if (level == 7)
                        state <= `CM_COMPLETE;
                    else
                        state <= `CM_LEVEL_CLEAR;
                end

                `CM_LEVEL_CLEAR: if (start) begin
                    level <= level + 1'b1;
                    if (level >= 3'd5)
                        color_ms <= color_ms - LATE_COLOR_STEP_MS;
                    else
                        color_ms <= color_ms - COLOR_STEP_MS;
                    state <= `CM_PREPARE;
                end

                `CM_RETRY_INPUT: if (start)
                    state <= `CM_PREPARE;

                default: state <= `CM_MENU;
            endcase
        end
    end
endmodule
