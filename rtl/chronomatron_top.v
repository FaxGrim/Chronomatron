`timescale 1ns / 1ps
`include "game_states.vh"

module chronomatron_top #(
    parameter integer CLOCKS_PER_MS = 100_000,
    parameter integer DEBOUNCE_MS = 12,
    parameter [15:0] COUNTDOWN_MS = 1000,
    parameter [15:0] FIRST_COLOR_MS = 1500,
    parameter [15:0] COLOR_STEP_MS = 100,
    parameter [15:0] GAP_MS = 180,
    parameter [16:0] INPUT_LIMIT_L1_MS = 17'd120000,
    parameter [16:0] INPUT_LIMIT_STEP_MS = 17'd15000,
    parameter integer UART_CLKS_PER_BIT = 868
) (
    input wire CLK100MHZ,
    input wire CPU_RESETN,
    input wire [15:0] SW,
    input wire BTND, BTNC,
    input wire PS2_CLK, PS2_DATA,
    output reg [3:0] VGA_R, VGA_G, VGA_B,
    output reg VGA_HS, VGA_VS,
    output wire [6:0] SEG_N,
    output wire DP_N,
    output wire [7:0] AN_N,
    output wire [15:0] LED,
    output wire UART_RXD_OUT
);
    wire clk = CLK100MHZ;
    (* ASYNC_REG = "TRUE" *) reg [2:0] reset_sync = 3'b111;
    always @(posedge clk or negedge CPU_RESETN)
        if (!CPU_RESETN) reset_sync <= 3'b111;
        else reset_sync <= {reset_sync[1:0],1'b0};
    wire reset = reset_sync[2];

    // The video pipeline consumes one complete pixel per 25 MHz clock.
    // Keep the divider running during reset so the synchronous VGA reset is sampled.
    reg pixel_div2 = 0;
    (* KEEP = "TRUE" *) reg pixel_div4 = 0;
    always @(posedge clk) begin
        pixel_div2 <= ~pixel_div2;
        if (pixel_div2) pixel_div4 <= ~pixel_div4;
    end
    (* CLOCK_BUFFER_TYPE = "BUFG" *) wire pixel_clk;
    assign pixel_clk = pixel_div4;
    wire ms_tick;
    clock_timer #(.CLOCKS_PER_MS(CLOCKS_PER_MS)) timing (
        .clk(clk), .reset(reset), .ms_tick(ms_tick), .pixel_tick()
    );

    // All sixteen slide switches + two control pushbuttons are debounced.
    wire [17:0] stable, rising, settled;
    wire inputs_ready;
    input_debouncer #(.WIDTH(18), .STABLE_MS(DEBOUNCE_MS)) board_inputs (
        .clk(clk), .reset(reset), .ms_tick(ms_tick),
        .async_input({BTNC, BTND, SW}),
        .stable(stable), .rising(rising), .settled(settled), .ready(inputs_ready)
    );
    wire switches_clear = inputs_ready && (&settled[7:0]) && stable[7:0] == 8'd0;
    wire selected_fixed_mode = stable[15]; // SW15 OFF=RANDOM / ON=FIXED
    wire [2:0] switch_seed_index = stable[10:8];

    wire [7:0] ps2_byte, key_colors;
    wire ps2_valid, key_seed_valid, key_start, key_restart, key_menu_up, key_menu_down;
    wire key_activity, keyboard_seen;
    wire [2:0] key_seed_index;
    ps2_receiver serial_input (
        .clk(clk), .reset(reset), .ps2_clk(PS2_CLK), .ps2_data(PS2_DATA),
        .byte_data(ps2_byte), .byte_valid(ps2_valid)
    );
    keyboard_controls keyboard (
        .clk(clk), .reset(reset), .ms_tick(ms_tick), .byte_data(ps2_byte),
        .byte_valid(ps2_valid), .color_press(key_colors), .seed_valid(key_seed_valid),
        .seed_value(key_seed_index), .start_press(key_start),
        .restart_press(key_restart), .menu_up(key_menu_up), .menu_down(key_menu_down),
        .key_activity(key_activity),
        .keyboard_seen(keyboard_seen)
    );
    wire start = rising[16] || key_start;
    wire restart = rising[17] || key_restart;
    // Consume the first input to reveal CM_MENU; it must not also start a run.
    reg title_active = 1'b1;
    always @(posedge clk) begin
        if (reset)
            title_active <= 1'b1;
        else if (title_active && (key_activity || rising[16] || rising[17]))
            title_active <= 1'b0;
    end

    // Live active input source for the VGA badge & small switch toast.
    // LED[15] still tracks latched keyboard_seen for hardware/testbench compatibility.
    reg input_is_kb;
    always @(posedge clk) begin
        if (reset)
            input_is_kb <= 1'b0;
        else if (ps2_valid)
            input_is_kb <= (ps2_byte != 8'haa);
        else if (rising != 18'd0)
            input_is_kb <= 1'b0;
    end

    wire [3:0] state;
    // Main Menu cursor (0=START, 1=SCOREBOARD, 2=EXIT) and view (0=MAIN, 1=SCOREBOARD, 2=EXIT).
    // Always resets to START when entering CM_MENU so BTND starts immediately.
    reg [1:0] menu_cursor, menu_view;
    always @(posedge clk) begin
        if (reset || state != `CM_MENU) begin
            menu_cursor <= 2'd0;
            menu_view <= 2'd0;
        end else if (title_active) begin
            menu_cursor <= 2'd0;
            menu_view <= 2'd0;
        end else if (menu_view != 2'd0) begin
            if (start || restart || key_menu_up || key_menu_down) begin
                menu_view <= 2'd0;
                menu_cursor <= 2'd0;
            end
        end else begin
            if (restart || key_menu_down)
                menu_cursor <= (menu_cursor == 2'd2) ? 2'd0 : (menu_cursor + 2'd1);
            else if (key_menu_up)
                menu_cursor <= (menu_cursor == 2'd0) ? 2'd2 : (menu_cursor - 2'd1);
            else if (start && menu_cursor == 2'd1)
                menu_view <= 2'd1;
            else if (start && menu_cursor == 2'd2)
                menu_view <= 2'd2;
        end
    end
    wire fsm_start = !title_active &&
        ((state == `CM_MENU) ? (start && menu_view == 2'd0 && menu_cursor == 2'd0) : start);
    wire fsm_restart = !title_active && (state == `CM_MENU ? 1'b0 : restart);
    reg [2:0] previous_switch_seed, keyboard_seed_index;
    reg [2:0] active_fixed_index;
    reg keyboard_seed_selected;
    wire [2:0] menu_fixed_index =
        keyboard_seed_selected && previous_switch_seed == switch_seed_index ?
        keyboard_seed_index : switch_seed_index;
    always @(posedge clk) begin
        if (reset) begin
            previous_switch_seed <= 0;
            active_fixed_index <= 0;
            keyboard_seed_index <= 0;
            keyboard_seed_selected <= 0;
        end else begin
            previous_switch_seed <= switch_seed_index;
            if (fsm_start && (state == `CM_MENU || state == `CM_COMPLETE ||
                          state == `CM_GAME_OVER))
                active_fixed_index <= key_seed_valid ? key_seed_index : menu_fixed_index;
            if (state != `CM_MENU || fsm_restart)
                keyboard_seed_selected <= 0;
            else if (key_seed_valid && !title_active) begin
                keyboard_seed_index <= key_seed_index;
                keyboard_seed_selected <= 1;
            end else if (previous_switch_seed != switch_seed_index)
                keyboard_seed_selected <= 0;
        end
    end
    wire [15:0] fixed_seed_value;
    sequence_rom fixed_seed_rom (.seed_index(menu_fixed_index), .seed_value(fixed_seed_value));
    reg [15:0] free_running_seed;
    always @(posedge clk) begin
        if (reset) free_running_seed <= 16'hace1;
        else free_running_seed <= free_running_seed + 1'b1;
    end
    wire [15:0] selected_seed = selected_fixed_mode ? fixed_seed_value : free_running_seed;

    wire [3:0] answer_count, streak;
    wire [1:0] lives, countdown;
    wire [15:0] run_seed;
    wire [16:0] input_elapsed_ms, input_left_ms;
    wire run_fixed_mode, timed_out;
    wire [2:0] level, show_index;
    wire [23:0] expected, answer;
    wire [7:0] used, wrong_mask, failed_mask;
    wire [11:0] total_wins;
    wire accept_answer, clear_answer, multiple_inputs, correct;
    wire level_passed, reset_streak, generate_start, generator_done, attempt_done;
    game_fsm #(
        .COUNTDOWN_MS(COUNTDOWN_MS), .FIRST_COLOR_MS(FIRST_COLOR_MS),
        .COLOR_STEP_MS(COLOR_STEP_MS), .GAP_MS(GAP_MS),
        .INPUT_LIMIT_L1_MS(INPUT_LIMIT_L1_MS),
        .INPUT_LIMIT_STEP_MS(INPUT_LIMIT_STEP_MS)
    ) game (
        .clk(clk), .reset(reset), .ms_tick(ms_tick), .start(fsm_start), .restart(fsm_restart),
        .switches_clear(switches_clear), .requested_seed(selected_seed),
        .requested_fixed_mode(selected_fixed_mode), .generator_done(generator_done),
        .answer_count(answer_count), .multiple_inputs(multiple_inputs),
        .correct(correct), .wrong_mask(wrong_mask),
        .state(state), .lives(lives), .seed(run_seed), .fixed_mode(run_fixed_mode),
        .level(level), .show_index(show_index), .countdown(countdown),
        .failed_mask(failed_mask), .timed_out(timed_out),
        .input_elapsed_ms(input_elapsed_ms), .input_left_ms(input_left_ms),
        .accept_answer(accept_answer), .clear_answer(clear_answer),
        .generate_start(generate_start), .level_passed(level_passed),
        .reset_streak(reset_streak), .attempt_done(attempt_done)
    );
    sequence_generator patterns (
        .clk(clk), .reset(reset), .start(generate_start),
        .seed(run_seed), .level(level), .done(generator_done), .pattern(expected)
    );
    wire [2:0] show_color = expected[show_index*3 +: 3];
    answer_buffer answers (
        .clk(clk), .reset(reset), .clear(clear_answer), .accept(accept_answer),
        .candidates(rising[7:0] | key_colors), .multiple(multiple_inputs),
        .answer(answer), .count(answer_count), .used(used)
    );
    answer_checker compare_answers (
        .expected(expected), .answer(answer), .correct(correct),
        .wrong_mask(wrong_mask)
    );
    score_tracker score (
        .clk(clk), .reset(reset), .level_passed(level_passed),
        .reset_streak(reset_streak), .streak(streak), .total_wins(total_wins)
    );

    // Preserve submitted colors for WRONG/GAME_OVER recap (no spoilers) and session bests.
    reg [23:0] last_answer;
    reg [3:0] last_answer_count, best_streak;
    reg [16:0] best_time_ms;
    always @(posedge clk) begin
        if (reset) begin
            last_answer <= 24'd0;
            last_answer_count <= 4'd0;
            best_streak <= 4'd0;
            best_time_ms <= 17'h1ffff;
        end else begin
            if (state == `CM_INPUT || state == `CM_CHECK) begin
                last_answer <= answer;
                last_answer_count <= answer_count;
            end
            if (streak > best_streak)
                best_streak <= streak;
            if (level_passed && input_elapsed_ms < best_time_ms)
                best_time_ms <= input_elapsed_ms;
        end
    end
    wire [3:0] level_number = {1'b0,level} + 4'd1;
    // Physical 7-segment layout, from AN7 (left) to AN0 (right):
    //  [seed hex digits 15:0] [fixed seed number] [level] [streak] [lives]
    //  Fixed-seed number = 1..8; random mode = 0 (not a binary seed index).
    //  No mode-specific digit rearrangement: values are always at the same place.
    wire [3:0] menu_fixed_number = {1'b0, menu_fixed_index} + 4'd1;
    wire [3:0] active_fixed_number = {1'b0, active_fixed_index} + 4'd1;
    wire [3:0] display_seed_number =
        (state == `CM_MENU) ? (selected_fixed_mode ? menu_fixed_number : 4'd0) :
        (run_fixed_mode ? active_fixed_number : 4'd0);
    wire [15:0] display_seed = (state == `CM_MENU) ?
        (selected_fixed_mode ? fixed_seed_value : 16'h0000) : run_seed;
    wire [31:0] digits = {display_seed, display_seed_number, level_number, streak, {2'b00,lives}};
    sevenseg_driver sevenseg (
        .clk(clk), .reset(reset), .ms_tick(ms_tick), .digits(digits),
        .seg_n(SEG_N), .an_n(AN_N), .dp_n(DP_N)
    );

    // SECURITY / FAIR PLAY: LEDs must NEVER leak the sequence during memorization.
    // LD0..LD7 only acknowledge the player's inputs during the answer phase.
    // The current ROM/LFSR-generated show_color MUST NOT drive LD0..LD7.
    wire [7:0] led_colors =
        (state == `CM_INPUT || state == `CM_CHECK ||
         state == `CM_LEVEL_CLEAR || state == `CM_COMPLETE ||
         state == `CM_WRONG || state == `CM_GAME_OVER) ? (stable[7:0] | used) : 8'b0;
    assign LED = {keyboard_seen, state == `CM_LEVEL_CLEAR || state == `CM_COMPLETE,
                  state == `CM_WRONG || state == `CM_RETRY_INPUT ||
                  state == `CM_GAME_OVER, state == `CM_INPUT, answer_count,
                  led_colors};

    score_uart_logger #(.CLKS_PER_BIT(UART_CLKS_PER_BIT)) score_log (
        .clk(clk), .reset(reset), .log_event(attempt_done), .seed(run_seed),
        .fixed_mode(run_fixed_mode), .level(level),
        .pass(correct && !timed_out), .timeout(timed_out),
        .elapsed_ms(input_elapsed_ms), .error_mask(wrong_mask),
        .tx(UART_RXD_OUT), .active()
    );

    wire [9:0] x,y;
    wire active_video,hsync,vsync,frame_end;
    wire [11:0] pixel_rgb;
    wire display_fixed_mode = state == `CM_MENU ? selected_fixed_mode : run_fixed_mode;
    vga_sync video_timing (
        .clk(pixel_clk), .reset(reset), .pixel_tick(1'b1), .x(x), .y(y),
        .active_video(active_video), .hsync(hsync), .vsync(vsync), .frame_end(frame_end)
    );
    game_renderer video (
        .clk(pixel_clk), .reset(reset), .frame_end(frame_end), .title_active(title_active), .x(x), .y(y),
        .state(state), .menu_cursor(menu_cursor), .menu_view(menu_view),
        .seed(display_seed), .seed_number(display_seed_number),
        .fixed_mode(display_fixed_mode),
        .level(level), .countdown(countdown), .color_id(show_color),
        .show_index(show_index), .answer_count(answer_count), .used(used),
        .submitted_answer(last_answer), .submitted_count(last_answer_count),
        .failed_mask(failed_mask), .timed_out(timed_out),
        .input_left_ms(input_left_ms), .input_elapsed_ms(input_elapsed_ms),
        .lives(lives), .streak(streak), .best_streak(best_streak),
        .best_time_ms(best_time_ms), .total_wins(total_wins),
        .keyboard_seen(input_is_kb), .rgb(pixel_rgb)
    );
    // Delay blanking and sync by the tile, palette and RGB pipeline stages.
    reg [2:0] active_pipe, hsync_pipe, vsync_pipe;
    always @(posedge pixel_clk) begin
        if (reset) begin
            active_pipe <= 3'b000;
            hsync_pipe <= 3'b111;
            vsync_pipe <= 3'b111;
            {VGA_R,VGA_G,VGA_B} <= 0;
            {VGA_HS,VGA_VS} <= 2'b11;
        end else begin
            active_pipe <= {active_pipe[1:0],active_video};
            hsync_pipe <= {hsync_pipe[1:0],hsync};
            vsync_pipe <= {vsync_pipe[1:0],vsync};
            {VGA_R,VGA_G,VGA_B} <= active_pipe[2] ? pixel_rgb : 12'h000;
            {VGA_HS,VGA_VS} <= {hsync_pipe[2],vsync_pipe[2]};
        end
    end
endmodule
