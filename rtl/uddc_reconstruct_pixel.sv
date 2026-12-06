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

    localparam logic [3:0][8:0] PLANE_BASE [0:15] = '{
        {9'd0, 9'd0, 9'd0, 9'd0},  // Format 0
        {9'd0, 9'd0, 9'd0, 9'd0},  // Format 1
        {9'd0, 9'd0, 9'd0, 9'd0},  // Format 2
        {9'd0, 9'd0, 9'd0, 9'd0},  // Format 3
        {9'd384, 9'd256, 9'd128, 9'd0},  // Format 4
        {9'd384, 9'd256, 9'd128, 9'd0},  // Format 5
        {9'd0, 9'd0, 9'd256, 9'd0},  // Format 6
        {9'd0, 9'd0, 9'd256, 9'd0},  // Format 7
        {9'd0, 9'd0, 9'd384, 9'd0},  // Format 8
        {9'd0, 9'd352, 9'd176, 9'd0},  // Format 9
        {9'd384, 9'd256, 9'd128, 9'd0},  // Format A
        {9'd480, 9'd320, 9'd160, 9'd0},  // Format B
        {9'd0, 9'd0, 9'd256, 9'd0},  // Format C
        {9'd0, 9'd320, 9'd256, 9'd0},  // Format D
        {9'd0, 9'd352, 9'd192, 9'd0},  // Format E
        {9'd0, 9'd0, 9'd0, 9'd0}};  // Format F

    localparam logic [3:0][6:0] PIXEL_OFFSET [0:15] = '{
        {7'd0, 7'd0, 7'd0, 7'd0},  // Format 0
        {7'd0, 7'd0, 7'd0, 7'd0},  // Format 1
        {7'd0, 7'd0, 7'd0, 7'd0},  // Format 2
        {7'd0, 7'd0, 7'd0, 7'd0},  // Format 3
        {7'd48, 7'd32, 7'd16, 7'd0},  // Format 4
        {7'd96, 7'd64, 7'd32, 7'd0},  // Format 5
        {7'd0, 7'd0, 7'd8, 7'd0},  // Format 6
        {7'd0, 7'd0, 7'd16, 7'd0},  // Format 7
        {7'd0, 7'd0, 7'd24, 7'd0},  // Format 8
        {7'd0, 7'd22, 7'd11, 7'd0},  // Format 9
        {7'd24, 7'd16, 7'd8, 7'd0},  // Format A
        {7'd30, 7'd20, 7'd10, 7'd0},  // Format B
        {7'd0, 7'd0, 7'd32, 7'd0},  // Format C
        {7'd0, 7'd40, 7'd32, 7'd0},  // Format D
        {7'd0, 7'd64, 7'd32, 7'd0},  // Format E
        {7'd0, 7'd0, 7'd0, 7'd0}};  // Format F

    localparam logic [7:0] PIXEL_WIDTH [0:15] = '{
        8'd0,  // Format 0
        8'd8,  // Format 1
        8'd16,  // Format 2
        8'd32,  // Format 3
        8'd64,  // Format 4
        8'd128,  // Format 5
        8'd16,  // Format 6
        8'd32,  // Format 7
        8'd32,  // Format 8
        8'd32,  // Format 9
        8'd32,  // Format A
        8'd32,  // Format B
        8'd64,  // Format C
        8'd64,  // Format D
        8'd96,  // Format E
        8'd0};  // Format F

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
