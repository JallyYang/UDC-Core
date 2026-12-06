module uddc_reconstruct_pixel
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
        input logic [511:0] s_planes,
        input logic [6:0] s_size_bytes,
        input logic s_error,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic [511:0] m_raw,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );

    import uddc_format_pkg::*;

    localparam logic [31:0] OUTPUT_WIDTH = UNIT_ID_W+1+4+7+1+512;

    logic [511:0] pixels;
    logic [511:0] pixels_by_format [0:15];
    assign pixels = pixels_by_format[s_fmt];
    generate
        for (genvar fmt = 0; fmt < 16; fmt++) begin : pixel_format
            if (CHANNELS[fmt] == 0) begin : reserved_format
                assign pixels_by_format[fmt] = '0;
            end
            for (genvar c = 0; c < CHANNELS[fmt]; c++) begin : channel
                localparam logic [5:0] WIDTH = SAMPLE_WIDTH[fmt][c];
                for (genvar k = 0; k < SAMPLES[fmt][c]; k++) begin : sample
                    localparam logic [8:0] SRC = PLANE_BASE[fmt][c] + 9'(k)*9'(WIDTH);
                    localparam logic [8:0] DST = fmt == 14 ? 9'((3*k+c)*32) :
                        9'(k)*9'(PIXEL_WIDTH[fmt]) + 9'(PIXEL_OFFSET[fmt][c]);
                    assign pixels_by_format[fmt][DST +: WIDTH] = s_planes[SRC +: WIDTH];
                end
            end
        end
    endgenerate

    // Payload order (MSB to LSB) follows the named port concatenations.
    de_rs_reg #(.NORST(1), .PLD_W(OUTPUT_WIDTH)) u_output_slice (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(s_valid), .ready_o(s_ready),
        .ready_i(m_ready), .valid_o(m_valid),
        .payload_i({s_unit_id, s_pkg_id, s_error ? '0 : s_fmt, s_size_bytes, s_error, s_error ? '0 : pixels}),
        .payload_o({m_unit_id, m_pkg_id, m_fmt, m_size_bytes, m_error, m_raw})
    );

endmodule : uddc_reconstruct_pixel
