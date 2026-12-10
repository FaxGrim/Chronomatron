`timescale 1ns / 1ps
`include "game_states.vh"

// Game integration test: 8 fixed seeds x 8 levels, reproducibility, all-color
// permutations, timeout, multi-error masks, 3 lives, keyboard + switches,
// input bounce, SW15 mode, and random-seed latching.
module tb_chronomatron;
    localparam integer MS_CLOCKS = 100;
    localparam integer SETTLE = 4*MS_CLOCKS + 8;
    wire deadline_regression_done;
    reg clk=0;
    always #5 clk=~clk;
    deadline_regression deadline_check (.clk(clk), .done(deadline_regression_done));
    reg reset_n=0;
    reg [15:0] sw=0;
    reg btnd=0,btnc=0,btnu=0,ps2_clk=1,ps2_data=1;
    wire [15:0] led;
    wire uart_tx;
    chronomatron_top #(
        .CLOCKS_PER_MS(MS_CLOCKS), .DEBOUNCE_MS(3), .COUNTDOWN_MS(5),
        .FIRST_COLOR_MS(10), .COLOR_STEP_MS(1),
        .INPUT_LIMIT_L1_MS(1200), .INPUT_LIMIT_STEP_MS(150),
        .UART_CLKS_PER_BIT(10), .SECRET_HOLD_MS(20)
    ) dut (
        .CLK100MHZ(clk), .CPU_RESETN(reset_n), .SW(sw),
        .BTND(btnd), .BTNC(btnc), .BTNU(btnu), .PS2_CLK(ps2_clk), .PS2_DATA(ps2_data),
        .VGA_R(), .VGA_G(), .VGA_B(), .VGA_HS(), .VGA_VS(),
        .SEG_N(), .DP_N(), .AN_N(), .LED(led), .UART_RXD_OUT(uart_tx)
    );

    function [15:0] fixed_seed;
        input [2:0] idx;
        begin
            case(idx)
                0: fixed_seed=16'h1357; 1: fixed_seed=16'hbeef;
                2: fixed_seed=16'h369d; 3: fixed_seed=16'h47af;
                4: fixed_seed=16'h59c3; 5: fixed_seed=16'h6e21;
                6: fixed_seed=16'h8b4d; 7: fixed_seed=16'ha7f1;
            endcase
        end
    endfunction
    function [15:0] step_lfsr;
        input [15:0] x;
        begin step_lfsr={x[14:0],x[15]^x[13]^x[12]^x[10]}; end
    endfunction
    function [23:0] reference_pattern;
        input [15:0] seed;
        input [2:0] level;
        reg [15:0] x;
        reg [23:0] pack;
        reg [2:0] j, tmp;
        integer i,tries;
        begin
            x=seed ^ (16'h9e37 * ({13'd0,level}+16'd1));
            if (x==0) x=1;
            pack={3'd7,3'd6,3'd5,3'd4,3'd3,3'd2,3'd1,3'd0};
            for(i=7;i>0;i=i-1) begin
                tries=0;
                j=7;
                begin: choose
                    while(tries<65535) begin
                        j=x[2:0];
                        x=step_lfsr(x);
                        tries=tries+1;
                        if(j<=i) disable choose;
                    end
                    $fatal(1,"Reference LFSR failed");
                end
                tmp=pack[i*3 +:3];
                pack[i*3 +:3]=pack[j*3 +:3];
                pack[j*3 +:3]=tmp;
            end
            reference_pattern=pack;
        end
    endfunction
    function [11:0] bcd;
        input integer n;
        integer h,m,l;
        begin
            h=n/100; m=(n/10)%10; l=n%10;
            bcd={h[3:0],m[3:0],l[3:0]};
        end
    endfunction

    task ticks;
        input integer n;
        begin repeat(n) @(negedge clk); end
    endtask
    task wait_state;
        input [3:0] target;
        integer tries;
        begin
            tries=0;
            while(dut.state !== target && tries<150000) begin ticks(1);tries=tries+1;end
            if(dut.state !== target) $fatal(1,"Expected state %0d got %0d",target,dut.state);
        end
    endtask
    task press_button;
        input is_restart;
        begin
            if(is_restart) btnc=1; else btnd=1;
            ticks(SETTLE);
            if(is_restart) btnc=0; else btnd=0;
            ticks(SETTLE);
        end
    endtask
    task flip;
        input [2:0] id;
        begin sw[id]=1; ticks(SETTLE); end
    endtask
    task send_ps2_bit;
        input data;
        begin
            ps2_data=data; ticks(14); ps2_clk=0; ticks(16);
            ps2_clk=1; ticks(14);
        end
    endtask
    task send_ps2_byte;
        input [7:0] data;
        integer n;
        begin
            send_ps2_bit(0);
            for(n=0;n<8;n=n+1) send_ps2_bit(data[n]);
            send_ps2_bit(~^data);
            send_ps2_bit(1);
            ps2_data=1; ticks(18);
        end
    endtask
    task tap_key;
        input [7:0] scan;
        begin
            send_ps2_byte(scan);
            send_ps2_byte(8'hf0);
            send_ps2_byte(scan);
        end
    endtask
    function [7:0] scan_code;
        input [2:0] color;
        begin
            case(color)
                0:scan_code=8'h16;1:scan_code=8'h1e;
                2:scan_code=8'h26;3:scan_code=8'h25;
                4:scan_code=8'h2e;5:scan_code=8'h36;
                6:scan_code=8'h3d;7:scan_code=8'h3e;
            endcase
        end
    endfunction

    reg [23:0] seen[0:63];
    reg [23:0] expected;
    reg [2:0] color;
    reg [7:0] color_mask;
    integer si,li,pos,j,total_clears;
    reg [15:0] captured_random;
    initial begin
        ticks(5);reset_n=1;ticks(SETTLE*2);
        if (!dut.title_active || dut.state !== `CM_MENU)
            $fatal(1,"Power-on must show the title screen over the main menu");
        tap_key(8'h66);
        if (dut.title_active || dut.state !== `CM_MENU)
            $fatal(1,"An unmapped keyboard key must dismiss the title without starting a game");
        reset_n=0;ticks(5);reset_n=1;ticks(SETTLE*2);
        tap_key(8'h5a);
        if (dut.title_active || dut.state !== `CM_MENU)
            $fatal(1,"Enter must dismiss the title without also starting a game");

        // Hidden view: short press does nothing, hold opens, release and new press closes.
        btnu=1; ticks(SETTLE); btnu=0; ticks(SETTLE);
        if (dut.menu_view !== 0 || dut.state !== `CM_MENU) $fatal(1,"Short BTNU changed menu");
        btnu=1; ticks(30*MS_CLOCKS);
        if (dut.menu_view !== 3 || dut.state !== `CM_MENU) $fatal(1,"Hidden view failed to open");
        ticks(30*MS_CLOCKS);
        if (dut.menu_view !== 3) $fatal(1,"Held BTNU retriggered");
        press_button(0);
        if (dut.menu_view !== 3 || dut.state !== `CM_MENU || dut.lives !== 3 || dut.total_wins !== 0)
            $fatal(1,"Hidden view leaked into gameplay");
        btnu=0; ticks(SETTLE); btnu=1; ticks(SETTLE);
        if (dut.menu_view !== 0 || dut.state !== `CM_MENU) $fatal(1,"Hidden view failed to close");
        ticks(30*MS_CLOCKS);
        if (dut.menu_view !== 0) $fatal(1,"Exit hold reopened hidden view");
        btnu=0; ticks(SETTLE);
        total_clears=0;
        sw[15]=1;
        ticks(SETTLE);
        for(si=0;si<8;si=si+1) begin
            sw[10:8]=si[2:0];ticks(SETTLE);
            for(li=0;li<8;li=li+1) begin
                press_button(0);
                wait_state(`CM_SHOW);
                if(led[7:0] !== 8'h00)
                    $fatal(1,"LED leaked the displayed sequence");
                wait_state(`CM_INPUT);
                if(dut.run_seed !== fixed_seed(si[2:0]) ||
                   dut.level !== li[2:0] || !dut.run_fixed_mode)
                    $fatal(1,"Fixed seed/level/mode mismatch");
                if (dut.input_left_ms !== (1200 - 150*li) ||
                    dut.display_seed_number !== si+1)
                    $fatal(1,"Timeout must decrease by the configured stage step, and seed numbers must be 1..8");
                // AN7..AN0: seed hex, seed number, level, streak, hearts.
                if (dut.digits !== {fixed_seed(si[2:0]), (si[3:0]+4'd1),
                                    (li[3:0]+4'd1), li[3:0], 4'd3})
                    $fatal(1,"Seven-segment fields do not match seed/level/streak/lives");
                expected=reference_pattern(fixed_seed(si[2:0]),li[2:0]);
                if(dut.expected !== expected) $fatal(1,"LFSR RTL != reference seed %0d level %0d",si,li);
                color_mask=0;
                for(pos=0;pos<8;pos=pos+1) begin
                    color=expected[pos*3 +:3];
                    if(color_mask[color]) $fatal(1,"Duplicate color in pattern");
                    color_mask[color]=1;
                    flip(color);
                    if(dut.answer_count !== pos+1 || !led[color])
                        $fatal(1,"Answer event or LED failed");
                end
                if(color_mask !== 8'hff) $fatal(1,"Missing a color");
                for(j=0;j<si*8+li;j=j+1)
                    if(seen[j] === expected) $fatal(1,"Repeated fixed pattern");
                seen[si*8+li]=expected;
                wait_state(li==7?`CM_COMPLETE:`CM_LEVEL_CLEAR);
                total_clears=total_clears+1;
                if(dut.answer !== expected || dut.streak !== li+1 ||
                   dut.total_wins !== bcd(total_clears) || dut.lives !== 3)
                    $fatal(1,"Scores/answers failed");
                sw[7:0]=0;ticks(SETTLE);
            end
            press_button(1);wait_state(`CM_MENU);
            if(dut.total_wins !== bcd(total_clears))
                $fatal(1,"Menu cleared persistent FPGA wins");
        end

        // Fixed seed via keyboard F7 and one keyboard+switch mixed answer.
        sw[15]=1;sw[10:8]=0;ticks(SETTLE);
        tap_key(8'h83); // F7 selects index 6
        if(dut.menu_fixed_index !== 6 || !led[15])
            $fatal(1,"Keyboard F7 fixed selection failed");
        press_button(0);wait_state(`CM_INPUT);
        if(dut.run_seed !== fixed_seed(6) || !dut.run_fixed_mode)
            $fatal(1,"Keyboard seed selection was not locked");
        expected=dut.expected;
        color=expected[2:0];
        tap_key(scan_code(color));
        if(dut.answer_count !== 1) $fatal(1,"Keyboard color was not accepted");
        for(pos=1;pos<8;pos=pos+1) flip(expected[pos*3 +:3]);
        wait_state(`CM_LEVEL_CLEAR);
        sw[7:0]=0;ticks(SETTLE);
        press_button(1);wait_state(`CM_MENU);

        // Random mode captures a 16-bit free-running seed at the START event.
        sw[15]=0;ticks(SETTLE);
        ticks(37);
        press_button(0);wait_state(`CM_INPUT);
        if(dut.run_fixed_mode || dut.run_seed === 16'hxxxx)
            $fatal(1,"Random seed was not captured");
        captured_random=dut.run_seed;
        if (dut.display_seed_number !== 0)
            $fatal(1,"Random mode should show seed number 0");
        if(dut.expected !== reference_pattern(captured_random,0))
            $fatal(1,"Random seed not reproducible");
        // Swapping answer positions 3 and 4 reports BOTH wrong slots.
        expected=dut.expected;
        for(pos=0;pos<8;pos=pos+1) begin
            if(pos==2) color=expected[11:9];
            else if(pos==3) color=expected[8:6];
            else color=expected[pos*3+:3];
            flip(color);
        end
        wait_state(`CM_WRONG);
        if(dut.failed_mask !== 8'h0c ||
           dut.timed_out || dut.lives !== 2)
            $fatal(1,"All-wrong-position mask or life count failed");
        sw[7:0]=0;ticks(SETTLE);
        press_button(0);wait_state(`CM_INPUT);
        if(dut.run_seed !== captured_random || dut.level !== 0)
            $fatal(1,"Random seed changed during retry");
        // No answer: input timer must expire and consume a second heart.
        wait_state(`CM_WRONG);
        if(!dut.timed_out || dut.failed_mask !== 0 || dut.lives !== 1 ||
           dut.input_elapsed_ms !== 1200)
            $fatal(1,"Timed-out result mismatch");
        sw[7:0]=0;ticks(SETTLE);
        press_button(0);wait_state(`CM_INPUT);
        wait_state(`CM_GAME_OVER);
        if(dut.lives !== 0 || !dut.timed_out)
            $fatal(1,"Third heart was not lost");
        press_button(1);wait_state(`CM_MENU);
        if (dut.last_time_ms !== 17'd1200) $fatal(1,"Last completed attempt time lost on return to menu");
        reset_n=0;ticks(8);
        if(dut.total_wins !== 0 || led[15]) $fatal(1,"CPU reset failed");
        wait(deadline_regression_done);
        $display("PASS: 64 generated patterns, keyboard, random seed, error mask, timeout, lives");
        $finish;
    end
endmodule


// Exercise the *production* 17-bit deadline parameters directly, at one
// millisecond tick per simulation clock, independent of the accelerated top.
module deadline_regression(input wire clk, output reg done = 0);
    reg reset = 1, start = 0, restart = 0;
    reg [3:0] answer_count = 0;
    wire [3:0] state;
    wire [2:0] level, show_index;
    wire [16:0] input_left_ms, input_elapsed_ms;
    wire timed_out;
    wire [1:0] lives;
    game_fsm #(.COUNTDOWN_MS(1)) fsm (
        .clk(clk), .reset(reset), .ms_tick(1'b1), .start(start), .restart(restart),
        .switches_clear(1'b1), .requested_seed(16'h1357), .requested_fixed_mode(1'b1),
        .generator_done(1'b1), .answer_count(answer_count), .multiple_inputs(1'b0),
        .correct(1'b1), .wrong_mask(8'd0),
        .state(state), .lives(lives), .seed(), .fixed_mode(), .level(level),
        .show_index(show_index), .countdown(), .failed_mask(),
        .timed_out(timed_out), .input_elapsed_ms(input_elapsed_ms),
        .input_left_ms(input_left_ms), .accept_answer(), .clear_answer(),
        .generate_start(), .level_passed(), .reset_streak(), .attempt_done()
    );
    task press_start;
        begin
            start = 1; @(negedge clk); start = 0;
        end
    endtask
    task expect_state;
        input [3:0] target;
        integer cycles;
        begin
            cycles = 0;
            while (state !== target && cycles < 130000) begin
                @(negedge clk); cycles = cycles + 1;
            end
            if (state !== target) $fatal(1, "Production timer test: state %0d expected %0d", state, target);
        end
    endtask
    task verify_continuous_colors;
        input integer stage_index;
        integer position, tick, duration;
        begin
            case (stage_index)
                0: duration=1500; 1: duration=1400; 2: duration=1300; 3: duration=1200;
                4: duration=1100; 5: duration=1000; 6: duration=800; default: duration=600;
            endcase
            expect_state(`CM_SHOW);
            for (position=0;position<8;position=position+1) begin
                for (tick=0;tick<duration;tick=tick+1) begin
                    if (state !== `CM_SHOW || show_index !== position[2:0])
                        $fatal(1,"Unexpected gap/color duration: stage=%0d position=%0d tick=%0d",stage_index+1,position+1,tick);
                    @(negedge clk);
                end
            end
            if (state !== `CM_ARM_INPUT) $fatal(1,"Eighth color did not end directly in input preparation");
        end
    endtask
    integer li;
    initial begin
        repeat (3) @(negedge clk); reset = 0;
        for (li=0; li<8; li=li+1) begin
            press_start(); verify_continuous_colors(li); expect_state(`CM_INPUT);
            if (level !== li[2:0] || input_left_ms !== (120000-15000*li))
                $fatal(1, "Production deadline mismatch at level %0d: %0d", li+1, input_left_ms);
            if (li<7) begin
                answer_count = 8; expect_state(`CM_LEVEL_CLEAR); answer_count = 0;
            end else begin
                expect_state(`CM_WRONG);
                if (!timed_out || input_elapsed_ms !== 17'd15000 || input_left_ms !== 0 || lives !== 2)
                    $fatal(1, "Final-level production timeout failed");
            end
        end
        // Retry after a failure: Level 1 must support a full 120 seconds.
        press_start(); expect_state(`CM_INPUT);
        if (input_left_ms !== 17'd120000) $fatal(1, "Level 1 retry deadline mismatch");
        repeat (65536) @(negedge clk);
        if (input_elapsed_ms !== 17'd65536 || input_left_ms !== 17'd54464)
            $fatal(1, "Elapsed/remaining overflow at the old 16-bit boundary");
        expect_state(`CM_WRONG);
        if (!timed_out || input_elapsed_ms !== 17'd120000 || input_left_ms !== 0 || lives !== 1)
            $fatal(1, "120-second production timeout failed");
        done = 1;
        $display("PASS: continuous eight-color display at all stages, deadlines, 16-bit boundary and timeouts");
    end
endmodule
