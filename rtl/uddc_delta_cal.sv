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
        input logic [3:0][31:0] s_anchors,
        input logic [511:0] s_deltas,
        input logic [6:0] s_size_bytes,
        input logic s_error,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic m_decor,
        output logic [511:0] m_planes,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );

    import uddc_format_pkg::*;

    localparam logic [31:0] PIPELINE_STAGES = 4;
    localparam logic [31:0] LAST_STAGE = PIPELINE_STAGES - 1;
    logic [511:0] stage_sums [0:LAST_STAGE];
    logic [3:0][31:0] stage_anchors [0:LAST_STAGE];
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
    assign m_decor = stage_decor[LAST_STAGE];
    assign m_size_bytes = stage_size_bytes[LAST_STAGE];
    assign m_error = stage_error[LAST_STAGE];
    always_comb begin
        m_planes = '0;
        for (logic [2:0] c = '0; c < 3'd4; c++) begin
            automatic logic [5:0] width = SAMPLE_WIDTH[m_fmt][c[1:0]];
            for (logic [6:0] k = '0; k < 7'd64; k++) begin
                automatic logic [8:0] pos = PLANE_BASE[m_fmt][c[1:0]] + 9'(k)*9'(width);
                automatic logic [31:0] value = 32'(stage_sums[LAST_STAGE] >> pos) +
                                               stage_anchors[LAST_STAGE][c[1:0]];
                if (!m_error && k < SAMPLES[m_fmt][c[1:0]])
                    for (logic [5:0] b = '0; b < 6'd32; b++)
                        if (b < width) m_planes[pos+9'(b)] = value[b[4:0]];
            end
        end
    end

    // The first register performs distance-1 accumulation directly. There is
    // no separate register that only copies input deltas before computation.
    for (genvar stage_index = 0; stage_index < PIPELINE_STAGES; stage_index++) begin : prefix_stage
        logic [511:0] next_sums;
        logic [3:0][31:0] next_anchors;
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
            assign input_sums = s_deltas;
            assign next_anchors = s_error ? '0 : s_anchors;
            assign next_format_id = s_error ? '0 : s_fmt;
            assign next_unit_id = s_unit_id;
            assign next_package_id = s_pkg_id;
            assign next_decor = s_decor;
            assign next_error = s_error;
            assign next_size_bytes = s_size_bytes;
        end else begin : following_stage
            assign input_valid = stage_valid[stage_index-1];
            assign input_sums = stage_sums[stage_index-1];
            assign next_anchors = stage_anchors[stage_index-1];
            assign next_format_id = stage_format_id[stage_index-1];
            assign next_unit_id = stage_unit_id[stage_index-1];
            assign next_package_id = stage_package_id[stage_index-1];
            assign next_decor = stage_decor[stage_index-1];
            assign next_error = stage_error[stage_index-1];
            assign next_size_bytes = stage_size_bytes[stage_index-1];
        end
        localparam logic [6:0] DISTANCE = 7'd1 << stage_index;
        always_comb begin
            next_sums = '0;
            for (logic [2:0] c = '0; c < 3'd4; c++) begin
                automatic logic [5:0] width = SAMPLE_WIDTH[next_format_id][c[1:0]];
                automatic logic [8:0] base = PLANE_BASE[next_format_id][c[1:0]];
                automatic logic [3:0] row_width = ROW_WIDTH[next_format_id];
                for (logic [6:0] k = '0; k < 7'd64; k++) begin
                    // Walk left to column zero, then up one row per remaining step.
                    automatic logic [6:0] column = k & (7'(row_width)-7'd1);
                    automatic logic [6:0] depth = next_format_id == 4'he || DISTANCE <= column ?
                        DISTANCE : column + (DISTANCE-column)*7'(row_width);
                    automatic logic [6:0] parent = k < depth ? '0 : k-depth;
                    automatic logic [8:0] pos = base + 9'(k)*9'(width);
                    automatic logic [8:0] parent_pos = base + 9'(parent)*9'(width);
                    automatic logic [31:0] sum_value = 32'(input_sums >> pos) + 32'(input_sums >> parent_pos);
                    if (!next_error && k < SAMPLES[next_format_id][c[1:0]])
                        for (logic [5:0] b = '0; b < 6'd32; b++)
                            if (b < width) next_sums[pos+9'(b)] = sum_value[b[4:0]];
                end
            end
        end
        logic output_ready;
        if (stage_index == LAST_STAGE) begin : last_ready
            assign output_ready = m_ready;
        end else begin : following_ready
            assign output_ready = stage_ready[stage_index+1];
        end
        // Payload order (MSB to LSB) follows the named port concatenations.
        de_rs_reg #(.NORST(1), .PLD_W(512+128+4+UNIT_ID_W+1+1+1+7)) u_slice (
            .aclk_i(clk), .aresetn_i(rst_n),
            .valid_i(input_valid), .ready_o(stage_ready[stage_index]),
            .ready_i(output_ready), .valid_o(stage_valid[stage_index]),
            .payload_i({next_sums, next_anchors, next_format_id, next_unit_id, next_package_id, next_decor, next_error, next_size_bytes}),
            .payload_o({stage_sums[stage_index], stage_anchors[stage_index], stage_format_id[stage_index], stage_unit_id[stage_index], stage_package_id[stage_index], stage_decor[stage_index], stage_error[stage_index], stage_size_bytes[stage_index]})
        );

    end
endmodule : uddc_delta_cal
