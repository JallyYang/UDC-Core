module uddc_simd_add32 (
    input logic [31:0] a,
    input logic [31:0] b,
    input logic [7:0] carry_enable,
    output logic [31:0] sum
);
    // Each extra position adds enable + 0 + incoming carry. Its carry-out
    // is enable & incoming carry. Discard every guard sum and final overflow.
    localparam logic [5:0] BOUNDARY [0:9] = '{
        6'd0, 6'd8, 6'd10, 6'd11, 6'd16, 6'd20, 6'd22, 6'd24, 6'd30, 6'd32};
    logic [39:0] extended_a;
    logic [39:0] extended_b;
    logic [39:0] extended_sum;
    assign extended_sum = extended_a + extended_b;
    generate
        for (genvar i = 0; i < 9; i++) begin : segment
            localparam logic [5:0] LO = BOUNDARY[i];
            localparam logic [5:0] LEN = BOUNDARY[i+1] - LO;
            localparam logic [5:0] EXT = LO + 6'(i);
            assign extended_a[EXT +: LEN] = a[5'(LO) +: LEN];
            assign extended_b[EXT +: LEN] = b[5'(LO) +: LEN];
            assign sum[5'(LO) +: LEN] = extended_sum[EXT +: LEN];
            if (i < 8) begin : guard
                assign extended_a[EXT+LEN] = carry_enable[i];
                assign extended_b[EXT+LEN] = 1'b0;
            end
        end
    endgenerate
endmodule : uddc_simd_add32
