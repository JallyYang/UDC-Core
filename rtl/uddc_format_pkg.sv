package uddc_format_pkg;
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

    localparam logic [8:0] PLANE_BASE [0:15] [0:3] = '{
        '{9'd0, 9'd0, 9'd0, 9'd0},  // Format 0
        '{9'd0, 9'd0, 9'd0, 9'd0},  // Format 1
        '{9'd0, 9'd0, 9'd0, 9'd0},  // Format 2
        '{9'd0, 9'd0, 9'd0, 9'd0},  // Format 3
        '{9'd0, 9'd128, 9'd256, 9'd384},  // Format 4
        '{9'd0, 9'd128, 9'd256, 9'd384},  // Format 5
        '{9'd0, 9'd256, 9'd0, 9'd0},  // Format 6
        '{9'd0, 9'd256, 9'd0, 9'd0},  // Format 7
        '{9'd0, 9'd384, 9'd0, 9'd0},  // Format 8
        '{9'd0, 9'd176, 9'd352, 9'd0},  // Format 9
        '{9'd0, 9'd128, 9'd256, 9'd384},  // Format A
        '{9'd0, 9'd160, 9'd320, 9'd480},  // Format B
        '{9'd0, 9'd256, 9'd0, 9'd0},  // Format C
        '{9'd0, 9'd256, 9'd320, 9'd0},  // Format D
        '{9'd0, 9'd192, 9'd352, 9'd0},  // Format E
        '{9'd0, 9'd0, 9'd0, 9'd0}};  // Format F

    localparam logic [6:0] PIXEL_OFFSET [0:15] [0:3] = '{
        '{7'd0, 7'd0, 7'd0, 7'd0},  // Format 0
        '{7'd0, 7'd0, 7'd0, 7'd0},  // Format 1
        '{7'd0, 7'd0, 7'd0, 7'd0},  // Format 2
        '{7'd0, 7'd0, 7'd0, 7'd0},  // Format 3
        '{7'd0, 7'd16, 7'd32, 7'd48},  // Format 4
        '{7'd0, 7'd32, 7'd64, 7'd96},  // Format 5
        '{7'd0, 7'd8, 7'd0, 7'd0},  // Format 6
        '{7'd0, 7'd16, 7'd0, 7'd0},  // Format 7
        '{7'd0, 7'd24, 7'd0, 7'd0},  // Format 8
        '{7'd0, 7'd11, 7'd22, 7'd0},  // Format 9
        '{7'd0, 7'd8, 7'd16, 7'd24},  // Format A
        '{7'd0, 7'd10, 7'd20, 7'd30},  // Format B
        '{7'd0, 7'd32, 7'd0, 7'd0},  // Format C
        '{7'd0, 7'd32, 7'd40, 7'd0},  // Format D
        '{7'd0, 7'd32, 7'd64, 7'd0},  // Format E
        '{7'd0, 7'd0, 7'd0, 7'd0}};  // Format F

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

endpackage
