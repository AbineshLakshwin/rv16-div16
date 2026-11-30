`default_nettype none
`include "rv16_defs.vh" 

module div16 (
    input  wire        clk, rst,
    input  wire        start, abort,
    input  wire [15:0] dividend, divisor,
    input  wire        is_signed,
    output reg         busy,
    output reg         done,
    output reg  [15:0] quotient,
    output reg  [15:0] remainder
);
    reg [15:0] q, d;
    reg [16:0] r;
    reg [4:0]  cnt;
    reg        neg_q, neg_r;

    reg [16:0] r_shifted;
    reg [15:0] q_shifted;
    reg [16:0] diff;
    reg [15:0] abs_dividend;
    reg [15:0] abs_divisor;
    reg        ovf_signed;
    reg        div_by_zero;
    reg [15:0] final_q;
    reg [15:0] final_r;
    reg [4:0]  lat;

    always @* begin
        r_shifted    = {r[15:0], q[15]};
        q_shifted    = {q[14:0], 1'b0};
        diff         = r_shifted - {1'b0, d};

        abs_dividend = (is_signed && dividend[15]) ? (~dividend + 16'd1) : dividend;
        abs_divisor  = (is_signed && divisor[15])  ? (~divisor + 16'd1)  : divisor;

        ovf_signed   = is_signed && (dividend == 16'h8000) && (divisor == 16'hFFFF);
        div_by_zero  = (divisor == 16'd0);

        final_q      = neg_q ? (~q + 16'd1)       : q;
        final_r      = neg_r ? (~r[15:0] + 16'd1) : r[15:0];

        casez (abs_dividend)
            16'b1zzz_zzzz_zzzz_zzzz: lat = 5'd0;
            16'b01zz_zzzz_zzzz_zzzz: lat = 5'd1;
            16'b001z_zzzz_zzzz_zzzz: lat = 5'd2;
            16'b0001_zzzz_zzzz_zzzz: lat = 5'd3;
            16'b0000_1zzz_zzzz_zzzz: lat = 5'd4;
            16'b0000_01zz_zzzz_zzzz: lat = 5'd5;
            16'b0000_001z_zzzz_zzzz: lat = 5'd6;
            16'b0000_0001_zzzz_zzzz: lat = 5'd7;
            16'b0000_0000_1zzz_zzzz: lat = 5'd8;
            16'b0000_0000_01zz_zzzz: lat = 5'd9;
            16'b0000_0000_001z_zzzz: lat = 5'd10;
            16'b0000_0000_0001_zzzz: lat = 5'd11;
            16'b0000_0000_0000_1zzz: lat = 5'd12;
            16'b0000_0000_0000_01zz: lat = 5'd13;
            16'b0000_0000_0000_001z: lat = 5'd14;
            16'b0000_0000_0000_0001: lat = 5'd15;
            default:                 lat = 5'd16;
        endcase
    end

    always @(posedge clk) begin
        done <= 1'b0;

        if (rst | abort) begin
            busy <= 1'b0;
            cnt  <= 5'd0;
        end else if (start) begin
            if (div_by_zero) begin
                quotient  <= 16'hFFFF;
                remainder <= dividend;
                busy      <= 1'b1;
                cnt       <= 5'd0;
                done      <= 1'b1;
            end else if (ovf_signed) begin
                quotient  <= 16'h8000;
                remainder <= 16'd0;
                busy      <= 1'b1;
                cnt       <= 5'd0;
                done      <= 1'b1;
            end else begin
                q     <= (lat == 5'd16) ? 16'd0 : (abs_dividend << lat);
                d     <= abs_divisor;
                r     <= 17'd0;
                cnt   <= 5'd16 - lat;
                neg_q <= is_signed ? (dividend[15] ^ divisor[15]) : 1'b0;
                neg_r <= is_signed ? dividend[15]                 : 1'b0;
                busy  <= 1'b1;
            end
        end else if (done) begin
            busy <= 1'b0;
        end else if (busy) begin
            if (cnt != 5'd0) begin
                if (diff[16]) begin
                    r <= r_shifted;
                    q <= {q_shifted[15:1], 1'b0};
                end else begin
                    r <= diff;
                    q <= {q_shifted[15:1], 1'b1};
                end
                cnt <= cnt - 5'd1;
            end else begin
                quotient  <= final_q;
                remainder <= final_r;
                busy      <= 1'b1;
                done      <= 1'b1;
            end
        end
    end
endmodule

`default_nettype wire