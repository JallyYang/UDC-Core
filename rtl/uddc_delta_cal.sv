module uddc_delta_cal
    #(
        parameter logic [31:0] UNIT_ID_W = 4
    )
    (
        input logic clk,
        input logic rst_n,
        input logic s_valid,
        output logic s_ready,
        input logic [UNIT_ID_W - 1:0] s_unit_id,
        input logic s_pkg_id,
        input logic [3:0] s_fmt,
        input logic s_decor,
        input logic [511:0] s_samples,
        input logic [6:0] s_size_bytes,
        input logic s_error,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic [511:0] m_pixels,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );

    localparam logic [2:0] CHANNELS [0:15] = '{
        3'd0,  // Format 0
        3'd1,  // Format 1
        3'd1,  // Format 2
        3'd1,  // Format 3
        3'd4,  // Format 4
        3'd4,  // Format 5
        3'd2,  // Format 6
        3'd2,  // Format 7
        3'd2,  // Format 8
        3'd3,  // Format 9
        3'd4,  // Format A
        3'd4,  // Format B
        3'd2,  // Format C
        3'd3,  // Format D
        3'd3,  // Format E
        3'd0};  // Format F

    localparam logic [3:0][5:0] SAMPLE_WIDTH [0:15] = '{
        {6'd0, 6'd0, 6'd0, 6'd0},  // Format 0
        {6'd0, 6'd0, 6'd0, 6'd8},  // Format 1
        {6'd0, 6'd0, 6'd0, 6'd16},  // Format 2
        {6'd0, 6'd0, 6'd0, 6'd32},  // Format 3
        {6'd16, 6'd16, 6'd16, 6'd16},  // Format 4
        {6'd32, 6'd32, 6'd32, 6'd32},  // Format 5
        {6'd0, 6'd0, 6'd8, 6'd8},  // Format 6
        {6'd0, 6'd0, 6'd16, 6'd16},  // Format 7
        {6'd0, 6'd0, 6'd8, 6'd24},  // Format 8
        {6'd0, 6'd10, 6'd11, 6'd11},  // Format 9
        {6'd8, 6'd8, 6'd8, 6'd8},  // Format A
        {6'd2, 6'd10, 6'd10, 6'd10},  // Format B
        {6'd0, 6'd0, 6'd32, 6'd32},  // Format C
        {6'd0, 6'd24, 6'd8, 6'd32},  // Format D
        {6'd0, 6'd32, 6'd32, 6'd32},  // Format E
        {6'd0, 6'd0, 6'd0, 6'd0}};  // Format F

    localparam logic [3:0][6:0] SAMPLES [0:15] = '{
        {7'd0, 7'd0, 7'd0, 7'd0},  // Format 0
        {7'd0, 7'd0, 7'd0, 7'd64},  // Format 1
        {7'd0, 7'd0, 7'd0, 7'd32},  // Format 2
        {7'd0, 7'd0, 7'd0, 7'd16},  // Format 3
        {7'd8, 7'd8, 7'd8, 7'd8},  // Format 4
        {7'd4, 7'd4, 7'd4, 7'd4},  // Format 5
        {7'd0, 7'd0, 7'd32, 7'd32},  // Format 6
        {7'd0, 7'd0, 7'd16, 7'd16},  // Format 7
        {7'd0, 7'd0, 7'd16, 7'd16},  // Format 8
        {7'd0, 7'd16, 7'd16, 7'd16},  // Format 9
        {7'd16, 7'd16, 7'd16, 7'd16},  // Format A
        {7'd16, 7'd16, 7'd16, 7'd16},  // Format B
        {7'd0, 7'd0, 7'd8, 7'd8},  // Format C
        {7'd0, 7'd8, 7'd8, 7'd8},  // Format D
        {7'd0, 7'd5, 7'd5, 7'd6},  // Format E
        {7'd0, 7'd0, 7'd0, 7'd0}};  // Format F

    localparam logic [3:0] ROW_WIDTH [0:15] = '{
        4'd1,  // Format 0
        4'd8,  // Format 1
        4'd8,  // Format 2
        4'd4,  // Format 3
        4'd4,  // Format 4
        4'd2,  // Format 5
        4'd8,  // Format 6
        4'd4,  // Format 7
        4'd4,  // Format 8
        4'd4,  // Format 9
        4'd4,  // Format A
        4'd4,  // Format B
        4'd4,  // Format C
        4'd4,  // Format D
        4'd1,  // Format E
        4'd1};  // Format F

    localparam logic [31:0] PIPELINE_STAGES = 4;
    localparam logic [31:0] LAST_STAGE = PIPELINE_STAGES - 1;
    logic [511:0] stage_sums [0:LAST_STAGE];
    logic [3:0] stage_format_id [0:LAST_STAGE];
    logic [UNIT_ID_W-1:0] stage_unit_id [0:LAST_STAGE];
    logic stage_package_id [0:LAST_STAGE];
    logic stage_decor [0:LAST_STAGE];
    logic stage_error [0:LAST_STAGE];
    logic [6:0] stage_size_bytes [0:LAST_STAGE];
    logic [LAST_STAGE:0] stage_valid;
    logic [LAST_STAGE:0] stage_ready;

    assign s_ready = stage_ready[0];
    assign m_valid = stage_valid[LAST_STAGE];
    assign m_unit_id = stage_unit_id[LAST_STAGE];
    assign m_pkg_id = stage_package_id[LAST_STAGE];
    assign m_fmt = stage_format_id[LAST_STAGE];
    assign m_size_bytes = stage_size_bytes[LAST_STAGE];
    assign m_error = stage_error[LAST_STAGE];
    assign m_pixels = stage_sums[LAST_STAGE];

    // The first register performs distance-1 accumulation directly. There is
    // no separate register that only copies packed samples before computation.
    generate
        for (genvar stage_index = 0; stage_index < PIPELINE_STAGES; stage_index++) begin : prefix_stage
            logic [511:0] next_sums;
            logic [3:0] next_format_id;
            logic [UNIT_ID_W-1:0] next_unit_id;
            logic next_package_id;
            logic next_decor;
            logic next_error;
            logic [6:0] next_size_bytes;
            logic input_valid;
            logic [511:0] input_sums;
            if (stage_index == 0) begin : first_stage
                assign input_valid = s_valid;
                assign input_sums = s_samples;
                assign next_format_id = s_error ? '0 : s_fmt;
                assign next_unit_id = s_unit_id;
                assign next_package_id = s_pkg_id;
                assign next_decor = s_decor;
                assign next_error = s_error;
                assign next_size_bytes = s_size_bytes;
            end else begin : following_stage
                assign input_valid = stage_valid[stage_index-1];
                assign input_sums = stage_sums[stage_index-1];
                assign next_format_id = stage_format_id[stage_index-1];
                assign next_unit_id = stage_unit_id[stage_index-1];
                assign next_package_id = stage_package_id[stage_index-1];
                assign next_decor = stage_decor[stage_index-1];
                assign next_error = stage_error[stage_index-1];
                assign next_size_bytes = stage_size_bytes[stage_index-1];
            end
            localparam logic [6:0] DISTANCE = 7'd1 << stage_index;
            logic [511:0] operand_by_format [0:15];
            logic [511:0] operand_b;
            logic [511:0] packed_sum;
            assign operand_b = operand_by_format[next_format_id];
            assign next_sums = next_error || next_format_id == 0 || next_format_id == 15 ? '0 : packed_sum;

            // Only the second operand is format-routed. The anchor already
            // occupies sample zero and must never be added twice.
            for (genvar fmt = 0; fmt < 16; fmt++) begin : prediction_format
                localparam logic [3:0][5:0] W = SAMPLE_WIDTH[fmt];
                localparam logic [8:0] BASE1 = 9'(W[0]);
                localparam logic [8:0] BASE2 = BASE1 + 9'(W[1]);
                localparam logic [8:0] BASE3 = BASE2 + 9'(W[2]);
                localparam logic [3:0][8:0] BASE = {BASE3,BASE2,BASE1,9'd0};
                localparam logic [8:0] STRIDE = BASE3 + 9'(W[3]);
                localparam logic COLOR = fmt == 4 || fmt == 5 || fmt == 9 || fmt == 10 || fmt == 11;
                if (CHANNELS[fmt] == 0) begin : reserved_format
                    assign operand_by_format[fmt] = '0;
                end
                for (genvar c = 0; c < CHANNELS[fmt]; c++) begin : channel
                    localparam logic [5:0] WIDTH = W[c];
                    for (genvar k = 0; k < SAMPLES[fmt][c]; k++) begin : sample
                        localparam logic [8:0] POS = BASE[c] + 9'(k)*STRIDE;
                        // Follow the predecessor chain left, then up. Format 14
                        // has row width one, so each step moves one sample.
                        localparam logic [6:0] COLUMN = 7'(k) & (7'(ROW_WIDTH[fmt])-7'd1);
                        localparam logic [6:0] DEPTH = DISTANCE <= COLUMN ?
                            DISTANCE : COLUMN + (DISTANCE-COLUMN)*7'(ROW_WIDTH[fmt]);
                        if (k >= DEPTH) begin : add_parent
                            localparam logic [8:0] SRC = BASE[c] + (9'(k)-9'(DEPTH))*STRIDE;
                            assign operand_by_format[fmt][POS +: WIDTH] = input_sums[SRC +: WIDTH];
                        end else if (stage_index == LAST_STAGE && COLOR && (c == 0 || c == 2)) begin : restore_color
                            // All color formats finish prediction by S6. For
                            // format 9 C2 use the upper ten of eleven green bits.
                            localparam logic [8:0] GREEN = BASE1 + 9'(k)*STRIDE +
                                ((fmt == 9 && c == 2) ? 9'd1 : 9'd0);
                            assign operand_by_format[fmt][POS +: WIDTH] =
                                next_decor ? input_sums[GREEN +: WIDTH] : '0;
                        end else begin : bypass
                            assign operand_by_format[fmt][POS +: WIDTH] = '0;
                        end
                    end
                end
            end

            // Bits 0..7 pass the carries into bits 8,10,11,16,20,22,24,30.
            // Format 13 alternates one 32-bit channel and an 8+24 word.
            for (genvar word_id = 0; word_id < 16; word_id++) begin : word_add
                localparam logic [8:0] START = 9'(word_id*32);
                logic [7:0] carry_enable;
                always_comb begin
                    case (next_format_id)
                        4'd1, 4'd6, 4'd10: carry_enable = 8'hb6; // 8+8+8+8
                        4'd2, 4'd4, 4'd7:  carry_enable = 8'hf7; // 16+16
                        4'd8:  carry_enable = 8'hbf; // 24+8
                        4'd9:  carry_enable = 8'hdb; // 11+11+10
                        4'd11: carry_enable = 8'h6d; // 10+10+10+2
                        4'd13: carry_enable = word_id % 2 == 0 ? 8'hff : 8'hfe;
                        default: carry_enable = 8'hff; // 32
                    endcase
                end
                uddc_simd_add32 u_add (
                    .a(input_sums[START +: 32]),
                    .b(operand_b[START +: 32]),
                    .carry_enable(carry_enable),
                    .sum(packed_sum[START +: 32])
                );
            end
            logic output_ready;
            if (stage_index == LAST_STAGE) begin : last_ready
                assign output_ready = m_ready;
            end else begin : following_ready
                assign output_ready = stage_ready[stage_index+1];
            end
            // Payload order (MSB to LSB) follows the named port concatenations.
            de_rs_reg #(.NORST(1), .PLD_W(512+4+UNIT_ID_W+1+1+1+7)) u_slice (
                .aclk_i(clk), .aresetn_i(rst_n),
                .valid_i(input_valid), .ready_o(stage_ready[stage_index]),
                .ready_i(output_ready), .valid_o(stage_valid[stage_index]),
                .payload_i({next_sums, next_format_id, next_unit_id, next_package_id, next_decor, next_error, next_size_bytes}),
                .payload_o({stage_sums[stage_index], stage_format_id[stage_index], stage_unit_id[stage_index], stage_package_id[stage_index], stage_decor[stage_index], stage_error[stage_index], stage_size_bytes[stage_index]})
            );

        end
    endgenerate
endmodule : uddc_delta_cal
