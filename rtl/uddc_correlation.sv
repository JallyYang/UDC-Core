module uddc_correlation
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic REGISTER_OUTPUT = 1'b1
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
        input logic [511:0] s_planes,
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

    localparam logic [31:0] OUTPUT_WIDTH = UNIT_ID_W+1+4+1+7+1+512;

    logic [511:0] restored_planes;
    always_comb begin
        restored_planes = s_planes;
        if (s_fmt inside {4'd4,4'd5,4'd9,4'd10,4'd11}) begin
            for (logic [1:0] c = '0; c < 2'd3; c++) begin
                automatic logic [5:0] width = SAMPLE_WIDTH[s_fmt][c];
                automatic logic [5:0] green_width = SAMPLE_WIDTH[s_fmt][1];
                for (logic [4:0] k = '0; k < 5'd16; k++) begin
                    automatic logic [8:0] dst = PLANE_BASE[s_fmt][c] + 9'(k)*9'(width);
                    automatic logic [8:0] src = PLANE_BASE[s_fmt][1] + 9'(k)*9'(green_width);
                    automatic logic [31:0] green = 32'(s_planes >> src) & ((32'd1 << green_width)-32'd1);
                    automatic logic [31:0] value = 32'(s_planes >> dst) +
                        ((s_fmt == 4'd9 && c == 2'd2) ? green >> 1 : green);
                    if (c != 2'd1 && 7'(k) < SAMPLES[s_fmt][c])
                        for (logic [5:0] b = '0; b < 6'd32; b++)
                            if (b < width) restored_planes[dst+9'(b)] = value[b[4:0]];
                end
            end
        end
    end

    // Pixel reconstruction can capture color recovery in its own output
    // register: the intervening transpose is routing, not another sum stage.
    generate
        if (REGISTER_OUTPUT) begin : registered_output
            // Payload order (MSB to LSB) follows the named port concatenations.
            de_rs_reg #(.NORST(1), .PLD_W(OUTPUT_WIDTH)) u_output_slice (
                .aclk_i(clk), .aresetn_i(rst_n),
                .valid_i(s_valid), .ready_o(s_ready),
                .ready_i(m_ready), .valid_o(m_valid),
                .payload_i({s_unit_id, s_pkg_id, s_error ? '0 : s_fmt, s_error ? 1'b0 : s_decor, s_size_bytes, s_error, s_error ? '0 :
                                            (s_decor ? restored_planes : s_planes)}),
                .payload_o({m_unit_id, m_pkg_id, m_fmt, m_decor, m_size_bytes, m_error, m_planes})
            );

        end else begin : direct_output
            assign s_ready = m_ready;
            assign m_valid = s_valid;
            assign m_unit_id = s_unit_id;
            assign m_pkg_id = s_pkg_id;
            assign m_fmt = s_error ? '0 : s_fmt;
            assign m_decor = s_error ? 1'b0 : s_decor;
            assign m_size_bytes = s_size_bytes;
            assign m_error = s_error;
            assign m_planes = s_error ? '0 :
                (s_decor ? restored_planes : s_planes);
        end
    endgenerate
endmodule : uddc_correlation
