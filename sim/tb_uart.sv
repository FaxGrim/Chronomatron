`timescale 1ns / 1ps
// UART wire-protocol regression test for one result frame at accelerated baud.
module tb_uart;
    reg clk=0;
    always #5 clk=~clk;
    reg reset=1,log_event=0;
    wire tx,active;
    localparam integer BIT_CYCLES=16;
    score_uart_logger #(.CLKS_PER_BIT(BIT_CYCLES)) dut (
        .clk(clk),.reset(reset),.log_event(log_event),
        .seed(16'ha42f),.fixed_mode(1'b0),.level(3'd4),
        .pass(1'b0),.timeout(1'b0),.elapsed_ms(17'h1D4C0),
        .error_mask(8'h0c),.tx(tx),.active(active)
    );
    reg [7:0] expected [0:19];
    reg [7:0] byte_read;
    integer i,b;
    task recv_byte;
        begin
            wait(tx === 1'b0);
            repeat(BIT_CYCLES/2) @(negedge clk);
            if(tx !== 0) $fatal(1,"Missing UART start bit");
            for(b=0;b<8;b=b+1) begin
                repeat(BIT_CYCLES) @(negedge clk);
                byte_read[b]=tx;
            end
            repeat(BIT_CYCLES) @(negedge clk);
            if(tx !== 1) $fatal(1,"Invalid UART stop bit");
        end
    endtask
    initial begin
        // A42F,R,5,W,1D4C0,0C<newline>
        expected[0]="A";expected[1]="4";expected[2]="2";expected[3]="F";
        expected[4]=",";expected[5]="R";expected[6]=",";
        expected[7]="5";expected[8]=",";expected[9]="W";
        expected[10]=",";expected[11]="1";expected[12]="D";
        expected[13]="4";expected[14]="C";expected[15]="0";
        expected[16]=",";expected[17]="0";expected[18]="C";expected[19]=8'h0a;
        repeat(10) @(negedge clk);reset=0;
        log_event=1;@(negedge clk);log_event=0;
        for(i=0;i<20;i=i+1) begin
            recv_byte();
            if(byte_read !== expected[i])
                $fatal(1,"UART byte %0d expected %h got %h",i,expected[i],byte_read);
        end
        $display("PASS: UART result frame serialized correctly");
        $finish;
    end
endmodule
