`timescale 1ns / 1ps
`include "game_states.vh"

module tb_video;
    reg clk = 0;
    always #5 clk = ~clk;
    reg reset = 1;
    wire pixel_tick, ms_tick;
    wire [9:0] x, y;
    wire active_video, hsync, vsync, frame_end;

    clock_timer timer (.clk(clk), .reset(reset), .ms_tick(ms_tick), .pixel_tick(pixel_tick));
    vga_sync sync (
        .clk(clk), .reset(reset), .pixel_tick(pixel_tick), .x(x), .y(y),
        .active_video(active_video), .hsync(hsync), .vsync(vsync), .frame_end(frame_end)
    );

    reg [9:0] render_x = 0, render_y = 0;
    reg render_capture = 0;
    reg [3:0] state = `CM_MENU;
    reg [2:0] color_id = 0;
    reg [1:0] lives = 3;
    wire [11:0] rgb;
    game_renderer renderer (
        .clk(clk), .reset(reset), .frame_end(render_capture), .x(render_x), .y(render_y),
        .state(state), .seed(16'hA42F), .seed_number(4'd3), .fixed_mode(1'b1), .level(3'd7), .countdown(2'd3),
        .color_id(color_id), .show_index(3'd2), .answer_count(4'd3),
        .used(8'h07), .failed_mask(8'h0c),
        .timed_out(1'b0), .input_elapsed_ms(17'd105000),
        .input_left_ms(17'd120000), .lives(lives), .streak(4'd2),
        .total_wins(12'h089), .keyboard_seen(1'b1), .rgb(rgb)
    );

    task capture;
        input [3:0] new_state;
        input [2:0] color;
        begin
            state = new_state;
            color_id = color;
            render_capture = 1;
            @(negedge clk);
            render_capture = 0;
            repeat (12) @(negedge clk); // frame-metadata pipeline settles
        end
    endtask

    task expect_pixel;
        input [9:0] at_x, at_y;
        input [11:0] expected_rgb;
        begin
            render_x = at_x;
            render_y = at_y;
            repeat (4) @(negedge clk);
            if (rgb !== expected_rgb)
                $fatal(1, "Pixel (%0d, %0d): expected %h, got %h", at_x, at_y, expected_rgb, rgb);
        end
    endtask

    task expect_character;
        input [9:0] at_x, at_y;
        input [7:0] expected_character;
        begin
            render_x = at_x; render_y = at_y;
            repeat (4) @(negedge clk);
            if (renderer.s2_character !== expected_character)
                $fatal(1, "Text at (%0d,%0d) expected %h got %h", at_x, at_y,
                       expected_character, renderer.s2_character);
        end
    endtask

    // Direct test of the pipelined conversion, including old overflow boundary.
    reg [16:0] test_ms = 0;
    wire [23:0] floor_ascii, ceil_ascii;
    chronomatron_ms_text #(.ROUND_UP(0)) floor_converter (
        .clk(clk), .reset(reset), .ms(test_ms), .ascii(floor_ascii));
    chronomatron_ms_text #(.ROUND_UP(1)) ceil_converter (
        .clk(clk), .reset(reset), .ms(test_ms), .ascii(ceil_ascii));
    task expect_seconds;
        input [16:0] value;
        input [23:0] floor_expected, ceil_expected;
        begin
            test_ms = value;
            repeat (11) @(negedge clk);
            if (floor_ascii !== floor_expected || ceil_ascii !== ceil_expected)
                $fatal(1, "Milliseconds %0d: floor=%s ceil=%s", value, floor_ascii, ceil_ascii);
        end
    endtask

    reg scan_tick = 0;
    wire [6:0] seg_n;
    wire [7:0] an_n;
    wire dp_n;
    sevenseg_driver sevenseg (
        .clk(clk), .reset(reset), .ms_tick(scan_tick), .digits(32'h76543210),
        .seg_n(seg_n), .an_n(an_n), .dp_n(dp_n)
    );

    integer i, line, column, vga_ticks, active_pixels, low_hsync, low_vsync;
    reg [6:0] seg_ref [0:7];
    localparam PRINT_WIDTH = 640;
    localparam PRINT_HEIGHT = 480;
    initial begin
        seg_ref[0] = 7'h40; seg_ref[1] = 7'h79; seg_ref[2] = 7'h24; seg_ref[3] = 7'h30;
        seg_ref[4] = 7'h19; seg_ref[5] = 7'h12; seg_ref[6] = 7'h02; seg_ref[7] = 7'h78;
        repeat (4) @(negedge clk);
        reset = 0;
        fork
            begin
                vga_ticks = 0;
                active_pixels = 0;
                low_hsync = 0;
                low_vsync = 0;
                for (line = 0; line < 525; line = line + 1) begin
                    for (column = 0; column < 800; column = column + 1) begin
                        repeat (3) begin
                            if (pixel_tick !== 0) $fatal(1, "Pixel enable asserted too early");
                            @(negedge clk);
                        end
                        if (!pixel_tick || x !== column[9:0] || y !== line[9:0])
                            $fatal(1, "Raster position failed at (%0d, %0d)", column, line);
                        if (frame_end !== (column == 799 && line == 524))
                            $fatal(1, "Unexpected frame end");
                        if (active_video !== (column < PRINT_WIDTH && line < PRINT_HEIGHT) ||
                            hsync !== !(column >= 656 && column < 752) ||
                            vsync !== !(line >= 490 && line < 492))
                            $fatal(1, "Invalid VGA timing at (%0d, %0d)", column, line);
                        vga_ticks = vga_ticks + 1;
                        if (active_video) active_pixels = active_pixels + 1;
                        if (!hsync) low_hsync = low_hsync + 1;
                        if (!vsync) low_vsync = low_vsync + 1;
                        @(negedge clk);
                    end
                end
                if (vga_ticks != 420000 || active_pixels != 307200 ||
                    low_hsync != 50400 || low_vsync != 1600 || x !== 0 || y !== 0)
                    $fatal(1, "Invalid full-frame totals");
            end
            begin
                expect_seconds(17'd0, "000", "000");
                expect_seconds(17'd1, "000", "001");
                expect_seconds(17'd999, "000", "001");
                expect_seconds(17'd1000, "001", "001");
                expect_seconds(17'd65535, "065", "066");
                expect_seconds(17'd65536, "065", "066");
                expect_seconds(17'd99999, "099", "100");
                expect_seconds(17'd100000, "100", "100");
                expect_seconds(17'd120000, "120", "120");
                expect_seconds(17'd131071, "131", "132");
            end
            begin
                capture(`CM_SHOW, 3'd2);
                expect_pixel(300, 200, 12'hfe3);
                expect_pixel(32, 128, 12'heef);
                // GitHub PR #2: 10-column hearts, horizontal slot spacing 24 px.
                expect_pixel(524, 14, 12'hf45);  // colored heart lobe
                expect_pixel(520, 14, 12'h112);  // transparent notch
                expect_pixel(542, 18, 12'h112);  // gap between hearts
                expect_pixel(530, 18, 12'hf45);  // first full heart
                expect_pixel(578, 18, 12'hf45);  // third full heart
                expect_pixel(72, 402, 12'hf43);
                expect_pixel(136, 402, 12'h47f);
                expect_pixel(200, 402, 12'hfe3);
                expect_pixel(264, 402, 12'h3d5);
                expect_pixel(328, 402, 12'ha5e);
                expect_pixel(392, 402, 12'hf83);
                expect_pixel(456, 402, 12'h3dc);
                expect_pixel(520, 402, 12'hf8c);
                expect_pixel(68, 395, 12'heef);
                expect_pixel(516, 395, 12'h345);
                // Inputs change now, but the renderer must keep the current frame.
                state = `CM_INPUT;
                expect_pixel(300, 200, 12'hfe3);
                capture(`CM_INPUT, 3'd2);
                expect_pixel(300, 200, 12'h223);
                expect_pixel(68, 294, 12'h6e8);
                // Header: LEVEL 8 - ULTRASEQUENCER (first and final name letters).
                expect_character(32+6*16, 80, "8");
                expect_character(32+10*16, 80, "U");
                expect_character(32+23*16, 80, "R");
                // LEFT 120S and LAST 105S require all three decimal digits.
                expect_character(32+21*16, 128, "1");
                expect_character(32+22*16, 128, "2");
                expect_character(32+23*16, 128, "0");
                expect_character(32+26*16, 464, "1");
                expect_character(32+27*16, 464, "0");
                expect_character(32+28*16, 464, "5");
                capture(`CM_COUNTDOWN, 0);
                expect_pixel(304, 192, 12'h5ed);
                capture(`CM_WRONG, 0);
                expect_pixel(32, 128, 12'hf76);
                expect_character(32+9*16, 128, "3");
                expect_character(32+11*16, 128, "4");
                expect_character(32+13*16, 128, " ");
                capture(`CM_COMPLETE, 0);
                expect_pixel(34, 128, 12'h6e8);
                lives = 2;
                capture(`CM_INPUT, 0);
                expect_pixel(530, 18, 12'hf45);
                expect_pixel(578, 18, 12'h556);  // last heart is empty
                lives = 0;
                capture(`CM_GAME_OVER, 0);
                expect_pixel(530, 18, 12'h556);
                expect_pixel(32, 128, 12'hf76);

                for (i = 1; i <= 8; i = i + 1) begin
                    scan_tick = 1;
                    @(negedge clk);
                    if (an_n !== 8'hff) $fatal(1, "Digits were not blanked before switching");
                    scan_tick = 0;
                    @(negedge clk);
                    if (an_n !== ~(8'b1 << (i % 8)) || seg_n !== seg_ref[i % 8] || !dp_n)
                        $fatal(1, "Incorrect seven-segment output");
                end
            end
        join
        $display("PASS: full VGA frame, renderer/palette, frame snapshot, seven-segment outputs");
        $finish;
    end
endmodule
