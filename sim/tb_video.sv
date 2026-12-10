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
    reg title_mode = 0;
    reg [3:0] state = `CM_MENU;
    reg [1:0] menu_cursor = 2'd0, menu_view = 2'd0;
    reg [15:0] seed_in = 16'hA42F;
    reg [3:0] seed_num_in = 4'd3;
    reg fixed_in = 1'b1;
    reg [2:0] level_in = 3'd7;
    reg [1:0] countdown_in = 2'd3;
    reg [2:0] color_id = 3'd0, show_idx_in = 3'd2;
    reg [3:0] ans_cnt_in = 4'd3, sub_cnt_in = 4'd8;
    reg [7:0] used_in = 8'h07, failed_in = 8'h0c;
    reg [23:0] sub_ans_in = {3'd7,3'd6,3'd5,3'd4,3'd3,3'd2,3'd1,3'd0};
    reg timeout_in = 1'b0;
    reg [16:0] elapsed_in = 17'd105000, left_in = 17'd120000, best_t_in = 17'd12000, last_t_in = 17'd105000;
    reg [1:0] lives = 2'd3;
    reg [3:0] streak_in = 4'd2, best_s_in = 4'd5;
    reg [11:0] wins_in = 12'h089;
    reg kb_mode = 1'b1;
    wire [11:0] rgb;

    game_renderer renderer (
        .clk(clk), .reset(reset), .frame_end(render_capture), .title_active(title_mode),
        .x(render_x), .y(render_y),
        .state(state), .menu_cursor(menu_cursor), .menu_view(menu_view),
        .seed(seed_in), .seed_number(seed_num_in), .fixed_mode(fixed_in),
        .level(level_in), .countdown(countdown_in),
        .color_id(color_id), .show_index(show_idx_in), .answer_count(ans_cnt_in),
        .used(used_in), .submitted_answer(sub_ans_in), .submitted_count(sub_cnt_in),
        .failed_mask(failed_in), .timed_out(timeout_in),
        .input_elapsed_ms(elapsed_in), .input_left_ms(left_in),
        .lives(lives), .streak(streak_in), .best_streak(best_s_in),
        .best_time_ms(best_t_in), .last_time_ms(last_t_in), .total_wins(wins_in),
        .keyboard_seen(kb_mode), .rgb(rgb)
    );

    reg scan_tick = 0;
    wire [6:0] seg_n;
    wire [7:0] an_n;
    wire dp_n;
    sevenseg_driver sevenseg (
        .clk(clk), .reset(reset), .ms_tick(scan_tick), .digits(32'h76543210),
        .seg_n(seg_n), .an_n(an_n), .dp_n(dp_n)
    );

    wire output_test_done;
    vga_output_regression output_check(.clk(clk),.reset(reset),.done(output_test_done));
    wire ms_test_done;
    ms_text_regression ms_check (.clk(clk), .reset(reset), .done(ms_test_done));

    // Frame snapshot inputs, sample coordinates, and expected RGB for each VGA probe.
    localparam integer NUM_CHECKS = 32;
    function [46:0] pixel_case(input integer index);
        case (index)
            0: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b1, 10'd270, 10'd230, 12'hfe3};
            1: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd200, 10'd412, 12'hedf};
            2: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd68, 10'd408, 12'h556};
            3: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd560, 10'd12, 12'hf56};
            4: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd558, 10'd12, 12'h112};
            5: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd582, 10'd12, 12'hf56};
            6: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd604, 10'd12, 12'hf56};
            7: pixel_case = {`CM_SHOW, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd400, 10'd12, 12'h99a};
            8: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd270, 10'd230, 12'hfe3};
            9: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b1, 10'd288, 10'd220, 12'hf43};
            10: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd386, 10'd220, 12'h47f};
            11: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd484, 10'd220, 12'hfe3};
            12: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd582, 10'd220, 12'h3d5};
            13: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd288, 10'd328, 12'ha5e};
            14: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd386, 10'd328, 12'hf83};
            15: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd484, 10'd328, 12'h3dc};
            16: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd582, 10'd328, 12'hf8c};
            17: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd226, 10'd210, 12'h112};
            18: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b1, 1'b0, 10'd520, 10'd210, 12'h3d5};
            19: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b1, 10'd400, 10'd12, 12'hca9};
            20: pixel_case = {`CM_INPUT, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b0, 10'd248, 10'd46, 12'h556};
            21: pixel_case = {`CM_COUNTDOWN, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b1, 10'd70, 10'd128, 12'hedf};
            22: pixel_case = {`CM_COUNTDOWN, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b0, 10'd270, 10'd196, 12'hedf};
            23: pixel_case = {`CM_WRONG, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b1, 10'd36, 10'd158, 12'h667};
            24: pixel_case = {`CM_WRONG, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b0, 10'd180, 10'd158, 12'he78};
            25: pixel_case = {`CM_LEVEL_CLEAR, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b1, 10'd184, 10'd104, 12'hedf};
            26: pixel_case = {`CM_LEVEL_CLEAR, 3'd2, 2'd3, 2'd0, 2'd0, 1'b0, 1'b0, 10'd200, 10'd380, 12'hdcb};
            27: pixel_case = {`CM_INPUT, 3'd2, 2'd2, 2'd0, 2'd0, 1'b0, 1'b1, 10'd604, 10'd12, 12'h435};
            28: pixel_case = {`CM_GAME_OVER, 3'd2, 2'd0, 2'd0, 2'd0, 1'b0, 1'b1, 10'd216, 10'd68, 12'hf67};
            29: pixel_case = {`CM_MENU, 3'd2, 2'd3, 2'd1, 2'd0, 1'b0, 1'b1, 10'd318, 10'd232, 12'hdcb};
            30: pixel_case = {`CM_MENU, 3'd2, 2'd3, 2'd1, 2'd1, 1'b0, 1'b1, 10'd51, 10'd160, 12'h9ca};
            31: pixel_case = {`CM_GAME_OVER, 3'd2, 2'd0, 2'd0, 2'd0, 1'b0, 1'b1, 10'd196, 10'd220, 12'he78};
            default: pixel_case = 0;
        endcase
    endfunction
    function [11:0] gameplay_color(input integer id);
        case (id)
            0: gameplay_color=12'hf43; 1: gameplay_color=12'h47f;
            2: gameplay_color=12'hfe3; 3: gameplay_color=12'h3d5;
            4: gameplay_color=12'ha5e; 5: gameplay_color=12'hf83;
            6: gameplay_color=12'h3dc; default: gameplay_color=12'hf8c;
        endcase
    endfunction
    task capture_view;
        begin
            @(negedge clk); render_capture=1;
            @(negedge clk); render_capture=0;
            repeat (14) @(negedge clk);
        end
    endtask
    reg capture_case;
    reg [9:0] sample_x, sample_y;
    reg [11:0] expected_rgb;

    integer i, line, column, vga_ticks, active_pixels, low_hsync, low_vsync;
    reg [6:0] seg_ref [0:7];
    localparam PRINT_WIDTH = 640;
    localparam PRINT_HEIGHT = 480;

    reg raster_done=0;
    integer phase=0;
    initial begin
        column=0; line=0; vga_ticks=0; active_pixels=0; low_hsync=0; low_vsync=0;
    end
    // A concurrent monitor checks every clock without elaborating nested timed loops.
    always @(posedge clk) begin
        if (!reset && !raster_done) begin
            if (pixel_tick !== (phase==3)) $fatal(1,"Invalid pixel enable");
            if (phase==3) begin
                if (x!==column[9:0] || y!==line[9:0] || frame_end!==(column==799 && line==524))
                    $fatal(1,"Invalid position at (%0d,%0d)",column,line);
                if (active_video!==(column<640 && line<480) || hsync!==!(column>=656 && column<752) || vsync!==!(line>=490 && line<492))
                    $fatal(1,"Invalid VGA timing");
                vga_ticks=vga_ticks+1;
                active_pixels=active_pixels+active_video;
                low_hsync=low_hsync+!hsync; low_vsync=low_vsync+!vsync;
                if (column==799) begin
                    column=0;
                    if (line==524) begin
                        if (vga_ticks!=420000 || active_pixels!=307200 || low_hsync!=50400 || low_vsync!=1600)
                            $fatal(1,"Invalid full-frame totals");
                        raster_done<=1;
                    end else line=line+1;
                end else column=column+1;
                phase=0;
            end else phase=phase+1;
        end
    end
    initial begin
        seg_ref[0] = 7'h40; seg_ref[1] = 7'h79; seg_ref[2] = 7'h24; seg_ref[3] = 7'h30;
        seg_ref[4] = 7'h19; seg_ref[5] = 7'h12; seg_ref[6] = 7'h02; seg_ref[7] = 7'h78;

        repeat (4) @(negedge clk);
        level_in = 3'd7; countdown_in = 2'd3; show_idx_in = 3'd2;
        failed_in = 8'h0c; timeout_in = 1'b0; left_in = 17'd120000;
        elapsed_in = 17'd105000; best_t_in = 17'd12000;
        reset = 0;

        // 1. Full 640x480 VGA raster & sync timing check
        wait (raster_done);
        @(negedge clk);
        if (x!==0 || y!==0) $fatal(1,"Raster failed to wrap");
        wait (ms_test_done);

        // 3. Renderer pixel checks across all screens
        for (i = 0; i < NUM_CHECKS; i = i + 1) begin
            {state,color_id,lives,menu_cursor,menu_view,kb_mode,capture_case,
             sample_x,sample_y,expected_rgb} = pixel_case(i);
            if (capture_case) begin
                render_capture = 1; @(negedge clk); render_capture = 0;
                repeat (14) @(negedge clk);
            end
            render_x = sample_x; render_y = sample_y;
            repeat (4) @(negedge clk);
            if (rgb !== expected_rgb)
                $fatal(1, "Check %0d (%0d,%0d): expected %h, got %h",
                       i, sample_x, sample_y, expected_rgb, rgb);
        end

        title_mode = 1;
        state = `CM_MENU;
        menu_view = 2'd0;
        menu_cursor = 2'd0;
        @(negedge clk); render_capture = 1;
        @(negedge clk); render_capture = 0;
        repeat (14) @(negedge clk);
        render_x = 10'd49; render_y = 10'd73;
        repeat (4) @(negedge clk);
        if (rgb !== 12'hfdf)
            $fatal(1, "Attached Chronomatron logo pixel did not render");
        render_x = 10'd316; render_y = 10'd172;
        repeat (4) @(negedge clk);
        if (rgb !== 12'h001)
            $fatal(1, "Title background was not active");

        // Hidden view: black background and the existing center mirror ball change colors.
        title_mode = 0; state = `CM_MENU; menu_view = 3;
        render_capture = 1; @(negedge clk); render_capture = 0;
        render_x = 0; render_y = 0; repeat (6) @(negedge clk);
        if (rgb !== 12'h001) $fatal(1,"Hidden view background not isolated");
        render_x = 320; render_y = 240; repeat (6) @(negedge clk);
        // The animation must progress even when no game input is accepted.
        begin : egg_color_check
            reg [11:0] first_color;
            reg changed;
            integer k;
            first_color = rgb; changed = 0;
            for (k=0; k<64; k=k+1) begin
                render_capture = 1; @(negedge clk); render_capture = 0;
                repeat (6) @(negedge clk);
                if (rgb !== first_color && rgb !== 12'h001 && (^rgb !== 1'bx)) changed = 1;
            end
            if (!changed) $fatal(1,"Hidden view mirror ball did not change color");
        end
        menu_view = 0; render_capture = 1; @(negedge clk); render_capture = 0;
        repeat (6) @(negedge clk);

        // All 56 ordered, distinct color transitions, using the actual tile ROM
        // pixel whose palette entry is the unshaded gameplay color.
        begin : continuous_color_pixels
            integer a,b;
            state=`CM_SHOW; title_mode=0; menu_view=0;
            render_x=270; render_y=230;
            for (a=0;a<8;a=a+1) begin
                for (b=0;b<8;b=b+1) if (a!=b) begin
                    color_id=a[2:0]; show_idx_in=0; capture_view();
                    if (rgb !== gameplay_color(a)) $fatal(1,"Wrong initial color %0d: %h",a,rgb);
                    // The output must not change mid-frame, even if live inputs do.
                    color_id=b[2:0]; show_idx_in=1;
                    repeat (6) @(negedge clk);
                    if (rgb !== gameplay_color(a)) $fatal(1,"Mid-frame color changed");
                    capture_view();
                    if (rgb !== gameplay_color(b) || renderer.frame_show_index !== 3'd1)
                        $fatal(1,"Wrong direct color transition %0d to %0d: %h",a,b,rgb);
                end
            end
        end
        // Bar endpoints are exact at all production deadlines; half scale is
        // within two logical pixels (fixed-point approximation).
        begin : timer_bar_checks
            integer lv,limit_ms;
            state=`CM_INPUT;
            for (lv=0;lv<8;lv=lv+1) begin
                level_in=lv[2:0]; limit_ms=120000-15000*lv;
                left_in=limit_ms; capture_view();
                if (renderer.bar_end !== 9'd302) $fatal(1,"Full timer bar wrong at level %0d",lv+1);
                left_in=limit_ms/2; capture_view();
                if (renderer.bar_end < 158 || renderer.bar_end > 162) $fatal(1,"Half timer bar wrong at level %0d",lv+1);
                left_in=0; capture_view();
                if (renderer.bar_end !== 9'd18) $fatal(1,"Empty timer bar wrong at level %0d",lv+1);
            end
        end
        state=`CM_MENU; menu_view=1; elapsed_in=0; last_t_in=17'd105000;
        capture_view();
        if (renderer.sb3_line[287:256] !== "105S") $fatal(1,"Scoreboard Last Time must use completed attempt time");

        // 4. Seven-segment digit scan verification
        for (i = 1; i <= 8; i = i + 1) begin
            scan_tick = 1; @(negedge clk);
            if (an_n !== 8'hff) $fatal(1, "Digits were not blanked before switching");
            scan_tick = 0; @(negedge clk);
            if (an_n !== ~(8'b1 << (i % 8)) || seg_n !== seg_ref[i % 8] || !dp_n)
                $fatal(1, "Incorrect seven-segment output");
        end

        wait (output_test_done);
        $display("PASS: full VGA frame, title/logo, Prism Silver, 25 MHz pin timing, recap, menu, toast and seven-segment outputs");
        $finish;
    end
endmodule

module ms_text_regression (input wire clk, input wire reset, output reg done = 0);
    reg [16:0] test_ms = 0;
    wire [23:0] floor_ascii, ceil_ascii;
    chronomatron_ms_text #(.ROUND_UP(0)) floor_converter (
        .clk(clk), .reset(reset), .ms(test_ms), .ascii(floor_ascii));
    chronomatron_ms_text #(.ROUND_UP(1)) ceil_converter (
        .clk(clk), .reset(reset), .ms(test_ms), .ascii(ceil_ascii));
    reg [16:0] vals [0:9];
    reg [23:0] flrs [0:9];
    reg [23:0] clrs [0:9];
    integer k;
    initial begin
        vals[0]=17'd0;      flrs[0]="000"; clrs[0]="000";
        vals[1]=17'd1;      flrs[1]="000"; clrs[1]="001";
        vals[2]=17'd999;    flrs[2]="000"; clrs[2]="001";
        vals[3]=17'd1000;   flrs[3]="001"; clrs[3]="001";
        vals[4]=17'd65535;  flrs[4]="065"; clrs[4]="066";
        vals[5]=17'd65536;  flrs[5]="065"; clrs[5]="066";
        vals[6]=17'd99999;  flrs[6]="099"; clrs[6]="100";
        vals[7]=17'd100000; flrs[7]="100"; clrs[7]="100";
        vals[8]=17'd120000; flrs[8]="120"; clrs[8]="120";
        vals[9]=17'd131071; flrs[9]="131"; clrs[9]="132";
        wait (!reset);
        for (k = 0; k < 10; k = k + 1) begin
            test_ms = vals[k];
            repeat (11) @(negedge clk);
            if (floor_ascii !== flrs[k] || ceil_ascii !== clrs[k])
                $fatal(1, "Milliseconds %0d: floor=%s ceil=%s", vals[k], floor_ascii, ceil_ascii);
        end
        done = 1;
    end
endmodule

// Exercise the board pins as well as the renderer. A four-clock output delay
// would leave the sync pulse the right width but shift every row by one pixel.
module vga_output_regression(input wire clk, input wire reset, output reg done = 0);
    wire [3:0] red, green, blue;
    wire hs, vs;
    chronomatron_top dut(.CLK100MHZ(clk), .CPU_RESETN(!reset), .SW(16'd0),
        .BTND(1'b0), .BTNC(1'b0), .BTNU(1'b0), .PS2_CLK(1'b1), .PS2_DATA(1'b1),
        .VGA_R(red), .VGA_G(green), .VGA_B(blue), .VGA_HS(hs), .VGA_VS(vs));
    integer warmup = 3, x = 0, y = 0;
    time previous_edge;
    always @(posedge dut.pixel_clk) begin
        if (dut.reset) begin
            warmup = 3; x = 0; y = 0; previous_edge = $time;
        end else if (!done) begin
            if ($time - previous_edge != 40) $fatal(1,"VGA pixel clock must be 25 MHz");
            previous_edge = $time;
            #1; // Sample the pins after the output registers settle.
            if (warmup != 0) warmup = warmup - 1;
            else begin
                if (hs !== !(x>=656 && x<752) || vs !== !(y>=490 && y<492))
                    $fatal(1,"VGA pin sync is misaligned at (%0d,%0d)",x,y);
                if ((x>=640 || y>=480) && {red,green,blue} !== 12'h000)
                    $fatal(1,"RGB active during blanking at (%0d,%0d)",x,y);
                if (y==172 && x==316 && {red,green,blue} !== 12'h001)
                    $fatal(1,"Title-screen background pixel is misaligned");
                if (x==799) begin
                    x=0;
                    if (y==524) done<=1;
                    else y=y+1;
                end else x=x+1;
            end
        end
    end
endmodule
