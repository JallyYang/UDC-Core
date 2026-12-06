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
    logic [511:0] planes_by_format [0:15];
    assign restored_planes = planes_by_format[s_fmt];
    generate
        for (genvar fmt = 0; fmt < 16; fmt++) begin : color_format
            if (fmt == 4 || fmt == 5 || fmt == 9 || fmt == 10 || fmt == 11) begin : decorrelated
                localparam logic [5:0] GREEN_WIDTH = SAMPLE_WIDTH[fmt][1];
                for (genvar c = 0; c < CHANNELS[fmt]; c++) begin : channel
                    localparam logic [5:0] WIDTH = SAMPLE_WIDTH[fmt][c];
                    for (genvar k = 0; k < SAMPLES[fmt][c]; k++) begin : sample
                        localparam logic [8:0] POS = PLANE_BASE[fmt][c] + 9'(k)*9'(WIDTH);
                        if (c == 0 || c == 2) begin : restore_color
                            localparam logic [8:0] SRC = PLANE_BASE[fmt][1] + 9'(k)*9'(GREEN_WIDTH);
                            logic [GREEN_WIDTH-1:0] green;
                            assign green = s_planes[SRC +: GREEN_WIDTH];
                            assign planes_by_format[fmt][POS +: WIDTH] = s_planes[POS +: WIDTH] +
                                WIDTH'(green >> ((fmt == 9 && c == 2) ? 1 : 0));
                        end else begin : copy_channel
                            assign planes_by_format[fmt][POS +: WIDTH] = s_planes[POS +: WIDTH];
                        end
                    end
                end
            end else begin : bypass
                assign planes_by_format[fmt] = s_planes;
            end
        end
    endgenerate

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
