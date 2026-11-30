`default_nettype none
`timescale 1ns/1ps
`include "rv16_defs.vh"

module tb_div16;

    reg clk;
    reg rst;
    reg start;
    reg abort;
    reg [15:0] dividend;
    reg [15:0] divisor;
    reg is_signed;

    wire busy;
    wire done;
    wire [15:0] quotient;
    wire [15:0] remainder;

    integer err_cnt;
    integer i, j, k;
    integer seed;
    reg [15:0] divs [0:63];
    reg [15:0] r_a, r_b;

    div16 dut (
        .clk(clk),
        .rst(rst),
        .start(start),
        .abort(abort),
        .dividend(dividend),
        .divisor(divisor),
        .is_signed(is_signed),
        .busy(busy),
        .done(done),
        .quotient(quotient),
        .remainder(remainder)
    );

    initial clk = 1'b0;
    always #10 clk = ~clk;

    task calc_ref;
        input [15:0] a;
        input [15:0] b;
        input sgn;
        output [15:0] q_out;
        output [15:0] r_out;
        output integer lat_out;
        integer sa, sb, sq, sr, lat, bit_idx;
        reg [15:0] abs_a;
        begin
            if (b == 16'd0) begin
                q_out = 16'hFFFF;
                r_out = a;
                lat_out = 1;
            end else if (sgn && (a == 16'h8000) && (b == 16'hFFFF)) begin
                q_out = 16'h8000;
                r_out = 16'h0000;
                lat_out = 1;
            end else begin
                abs_a = (sgn && a[15]) ? (~a + 16'd1) : a;
                lat = 16;
                for (bit_idx = 0; bit_idx < 16; bit_idx = bit_idx + 1) begin
                    if (abs_a[bit_idx]) lat = 15 - bit_idx;
                end
                lat_out = 18 - lat;

                if (sgn) begin
                    sa = {{16{a[15]}}, a};
                    sb = {{16{b[15]}}, b};
                    sq = sa / sb;
                    sr = sa % sb;
                    q_out = sq[15:0];
                    r_out = sr[15:0];
                end else begin
                    q_out = a / b;
                    r_out = a % b;
                end
            end
        end
    endtask

    task run_div;
        input [15:0] a;
        input [15:0] b;
        input sgn;
        input check_proto;
        integer cyc;
        reg [15:0] eq, er;
        integer elat;
        begin
            calc_ref(a, b, sgn, eq, er, elat);

            @(negedge clk);
            dividend = a;
            divisor = b;
            is_signed = sgn;
            start = 1'b1;
            abort = 1'b0;

            @(negedge clk);
            start = 1'b0;

            cyc = 1;
            while (!done && cyc < 25) begin
                if (check_proto && !busy) begin
                    err_cnt = err_cnt + 1;
                end
                @(negedge clk);
                cyc = cyc + 1;
            end

            if (!done) begin
                err_cnt = err_cnt + 1;
            end else begin
                if (check_proto && (cyc != elat || !busy)) begin
                    err_cnt = err_cnt + 1;
                end
                if (quotient !== eq || remainder !== er) begin
                    err_cnt = err_cnt + 1;
                end
            end

            if (check_proto) begin
                @(negedge clk);
                if (busy || done) begin
                    err_cnt = err_cnt + 1;
                end
                if (quotient !== eq || remainder !== er) begin
                    err_cnt = err_cnt + 1;
                end
            end
        end
    endtask

    initial begin
        $dumpfile("tb_div16.vcd");
        $dumpvars(0, tb_div16);

        err_cnt = 0;
        seed = 32'h13572468;
        rst = 1'b1;
        start = 1'b0;
        abort = 1'b0;
        dividend = 16'd0;
        divisor = 16'd0;
        is_signed = 1'b0;

        repeat (2) @(negedge clk);
        rst = 1'b0;

        $display("T10-2");
        run_div(16'h0007, 16'h0000, 1'b1, 1'b1);
        run_div(16'h0007, 16'h0000, 1'b0, 1'b1);
        run_div(16'h0000, 16'h0000, 1'b1, 1'b1);
        run_div(16'h0000, 16'h0000, 1'b0, 1'b1);
        run_div(16'h8000, 16'h0000, 1'b1, 1'b1);
        run_div(16'h8000, 16'h0000, 1'b0, 1'b1);

        $display("T10-4");
        run_div(16'hFFF9, 16'h0002, 1'b1, 1'b1);
        run_div(16'h0007, 16'h0002, 1'b1, 1'b1);
        run_div(16'h0007, 16'hFFFE, 1'b1, 1'b1);
        run_div(16'hFFF9, 16'hFFFE, 1'b1, 1'b1);

        $display("T10-3");
        run_div(16'h8000, 16'hFFFF, 1'b1, 1'b1);
        run_div(16'h8000, 16'hFFFF, 1'b0, 1'b1);

        $display("T10-5");
        run_div(16'h1234, 16'h0056, 1'b0, 1'b1);
        repeat (3) begin
            @(negedge clk);
            if (quotient !== 16'h0036 || remainder !== 16'h0010 || busy || done) begin
                err_cnt = err_cnt + 1;
            end
        end

        $display("T10-6");
        @(negedge clk);
        dividend = 16'h7654;
        divisor = 16'h0013;
        is_signed = 1'b0;
        start = 1'b1;
        @(negedge clk);
        start = 1'b0;
        repeat (6) @(negedge clk);
        abort = 1'b1;
        @(negedge clk);
        abort = 1'b0;
        if (busy || done) begin
            err_cnt = err_cnt + 1;
        end
        run_div(16'h0064, 16'h000A, 1'b0, 1'b1);

        $display("T10-7");
        run_div(16'h0003, 16'h000A, 1'b0, 1'b1);
        run_div(16'h0003, 16'h000A, 1'b1, 1'b1);
        run_div(16'hABCD, 16'h0001, 1'b0, 1'b1);
        run_div(16'h8001, 16'h0001, 1'b1, 1'b1);
        run_div(16'h0000, 16'h0005, 1'b0, 1'b1);
        run_div(16'h0000, 16'hFFFB, 1'b1, 1'b1);

        $dumpoff;
        $display("T10-1");
        divs[0]  = 16'h0000; divs[1]  = 16'h0001; divs[2]  = 16'h0002; divs[3]  = 16'h0003;
        divs[4]  = 16'h0004; divs[5]  = 16'h0005; divs[6]  = 16'h0007; divs[7]  = 16'h0008;
        divs[8]  = 16'h000A; divs[9]  = 16'h000F; divs[10] = 16'h0010; divs[11] = 16'h001F;
        divs[12] = 16'h0020; divs[13] = 16'h0033; divs[14] = 16'h0055; divs[15] = 16'h007F;
        divs[16] = 16'h0080; divs[17] = 16'h00AA; divs[18] = 16'h00FF; divs[19] = 16'h0100;
        divs[20] = 16'h0101; divs[21] = 16'h0200; divs[22] = 16'h03E8; divs[23] = 16'h0400;
        divs[24] = 16'h07FF; divs[25] = 16'h0800; divs[26] = 16'h0FFF; divs[27] = 16'h1000;
        divs[28] = 16'h1234; divs[29] = 16'h2000; divs[30] = 16'h3FFF; divs[31] = 16'h4000;
        divs[32] = 16'h5555; divs[33] = 16'h7FFE; divs[34] = 16'h7FFF; divs[35] = 16'h8000;
        divs[36] = 16'h8001; divs[37] = 16'hAAAA; divs[38] = 16'hBFFF; divs[39] = 16'hC000;
        divs[40] = 16'hD555; divs[41] = 16'hE000; divs[42] = 16'hF000; divs[43] = 16'hF800;
        divs[44] = 16'hFC00; divs[45] = 16'hFE00; divs[46] = 16'hFF00; divs[47] = 16'hFF01;
        divs[48] = 16'hFF80; divs[49] = 16'hFF81; divs[50] = 16'hFFC0; divs[51] = 16'hFFE0;
        divs[52] = 16'hFFF0; divs[53] = 16'hFFF6; divs[54] = 16'hFFF8; divs[55] = 16'hFFF9;
        divs[56] = 16'hFFFA; divs[57] = 16'hFFFB; divs[58] = 16'hFFFC; divs[59] = 16'hFFFD;
        divs[60] = 16'hFFFE; divs[61] = 16'hFFFF; divs[62] = 16'h4321; divs[63] = 16'h9876;

        for (j = 0; j < 64; j = j + 1) begin
            for (i = 0; i < 65536; i = i + 1) begin
                run_div(i[15:0], divs[j], 1'b0, 1'b0);
                run_div(i[15:0], divs[j], 1'b1, 1'b0);
            end
        end

        for (k = 0; k < 200000; k = k + 1) begin
            r_a = $random(seed);
            r_b = $random(seed);
            run_div(r_a, r_b, k[0], 1'b0);
        end

        if (err_cnt == 0) begin
            $display("PASS");
        end else begin
            $display("FAIL: %0d errors", err_cnt);
        end
        $finish;
    end

endmodule
`default_nettype wire