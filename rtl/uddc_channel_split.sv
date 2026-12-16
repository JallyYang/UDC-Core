module uddc_channel_split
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
        input logic [3:0] s_cbmd,
        input logic [767:0] s_region,
        input logic [6:0] s_available_bytes,
        input logic s_final,
        output logic m_valid,
        input logic m_ready,
        output logic [UNIT_ID_W - 1:0] m_unit_id,
        output logic m_pkg_id,
        output logic [3:0] m_fmt,
        output logic m_decor,
        output logic [511:0] m_samples,
        output logic [6:0] m_size_bytes,
        output logic m_error
    );

    localparam logic [3:0][5:0] FORMAT_WIDTHS [0:15] = '{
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

    localparam logic [3:0][6:0] FORMAT_SAMPLE_COUNTS [0:15] = '{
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

    // Logical groups follow channel order. Packed rows below list groups from
    // high to low, with the exclusive package end at the left of each boundary row.
    localparam logic [8:0][5:0] GROUP_PAIR_BEGIN [0:15] = '{
        {6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0} /* fmt 0 */,
        {6'd32, 6'd28, 6'd24, 6'd20, 6'd16, 6'd12, 6'd8, 6'd4, 6'd0} /* fmt 1 */,
        {6'd16, 6'd14, 6'd12, 6'd10, 6'd8, 6'd6, 6'd4, 6'd2, 6'd0} /* fmt 2 */,
        {6'd8, 6'd7, 6'd6, 6'd5, 6'd4, 6'd3, 6'd2, 6'd1, 6'd0} /* fmt 3 */,
        {6'd16, 6'd14, 6'd12, 6'd10, 6'd8, 6'd6, 6'd4, 6'd2, 6'd0} /* fmt 4 */,
        {6'd8, 6'd7, 6'd6, 6'd5, 6'd4, 6'd3, 6'd2, 6'd1, 6'd0} /* fmt 5 */,
        {6'd32, 6'd28, 6'd24, 6'd20, 6'd16, 6'd12, 6'd8, 6'd4, 6'd0} /* fmt 6 */,
        {6'd16, 6'd14, 6'd12, 6'd10, 6'd8, 6'd6, 6'd4, 6'd2, 6'd0} /* fmt 7 */,
        {6'd16, 6'd12, 6'd8, 6'd6, 6'd5, 6'd4, 6'd3, 6'd2, 6'd0} /* fmt 8 */,
        {6'd24, 6'd20, 6'd16, 6'd13, 6'd11, 6'd8, 6'd5, 6'd3, 6'd0} /* fmt 9 */,
        {6'd32, 6'd28, 6'd24, 6'd20, 6'd16, 6'd12, 6'd8, 6'd4, 6'd0} /* fmt 10 */,
        {6'd32, 6'd24, 6'd21, 6'd19, 6'd16, 6'd12, 6'd8, 6'd4, 6'd0} /* fmt 11 */,
        {6'd8, 6'd7, 6'd6, 6'd5, 6'd4, 6'd3, 6'd2, 6'd1, 6'd0} /* fmt 12 */,
        {6'd12, 6'd10, 6'd9, 6'd8, 6'd4, 6'd3, 6'd2, 6'd1, 6'd0} /* fmt 13 */,
        {6'd7, 6'd7, 6'd6, 6'd5, 6'd4, 6'd3, 6'd2, 6'd1, 6'd0} /* fmt 14 */,
        {6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0, 6'd0} /* fmt 15 */
    };
    // Physical window number for each logical group, including unused groups.
    localparam logic [7:0][2:0] GROUP_WINDOW [0:15] = '{
        {3'd7, 3'd6, 3'd5, 3'd4, 3'd3, 3'd2, 3'd1, 3'd0} /* fmt 0 */,
        {3'd7, 3'd6, 3'd5, 3'd4, 3'd3, 3'd2, 3'd1, 3'd0} /* fmt 1 */,
        {3'd7, 3'd6, 3'd5, 3'd4, 3'd3, 3'd2, 3'd1, 3'd0} /* fmt 2 */,
        {3'd7, 3'd6, 3'd5, 3'd4, 3'd3, 3'd2, 3'd1, 3'd0} /* fmt 3 */,
        {3'd7, 3'd3, 3'd6, 3'd2, 3'd5, 3'd1, 3'd4, 3'd0} /* fmt 4 */,
        {3'd7, 3'd3, 3'd6, 3'd2, 3'd5, 3'd1, 3'd4, 3'd0} /* fmt 5 */,
        {3'd7, 3'd5, 3'd4, 3'd3, 3'd6, 3'd2, 3'd1, 3'd0} /* fmt 6 */,
        {3'd7, 3'd5, 3'd4, 3'd3, 3'd6, 3'd2, 3'd1, 3'd0} /* fmt 7 */,
        {3'd3, 3'd2, 3'd1, 3'd7, 3'd6, 3'd5, 3'd4, 3'd0} /* fmt 8 */,
        {3'd1, 3'd0, 3'd5, 3'd7, 3'd3, 3'd4, 3'd6, 3'd2} /* fmt 9 */,
        {3'd7, 3'd3, 3'd6, 3'd2, 3'd5, 3'd1, 3'd4, 3'd0} /* fmt 10 */,
        {3'd7, 3'd5, 3'd6, 3'd4, 3'd3, 3'd1, 3'd2, 3'd0} /* fmt 11 */,
        {3'd7, 3'd5, 3'd4, 3'd3, 3'd6, 3'd2, 3'd1, 3'd0} /* fmt 12 */,
        {3'd0, 3'd6, 3'd5, 3'd4, 3'd7, 3'd3, 3'd2, 3'd1} /* fmt 13 */,
        {3'd7, 3'd5, 3'd4, 3'd3, 3'd2, 3'd6, 3'd1, 3'd0} /* fmt 14 */,
        {3'd7, 3'd6, 3'd5, 3'd4, 3'd3, 3'd2, 3'd1, 3'd0} /* fmt 15 */
    };
    localparam logic [6:0] WINDOW_BITS [0:7] = '{7'd96, 7'd80, 7'd72, 7'd72, 7'd64, 7'd64, 7'd64, 7'd64};
    localparam logic [3:0] WINDOW_PAIRS [0:7] = '{4'd4, 4'd4, 4'd4, 4'd4, 4'd4, 4'd4, 4'd4, 4'd8};
    localparam logic [31:0] METADATA_BITS = UNIT_ID_W+1+1+768+10+10+4+1;
    // Lane 4*slot+p holds a six-bit width. Only slot 7 uses p=4..7.
    localparam logic [31:0] PAIR_BITS = 36*6;
    localparam logic [31:0] S0_BITS = METADATA_BITS+28+4+7+1;
    localparam logic [31:0] S1_BITS = METADATA_BITS+PAIR_BITS+7+1+8*7;
    localparam logic [31:0] S2_BITS = (METADATA_BITS-10)+PAIR_BITS+4*8+8*10+7+1;
    localparam logic [31:0] S3_BITS = UNIT_ID_W+1+1+4+1+4*32+576+PAIR_BITS+20*6+7+1;
    localparam logic [31:0] S4_BITS = UNIT_ID_W+1+4+1+512+7+1;
    localparam logic [31:0] WINDOW_BASE [0:7] = '{0,96,176,248,320,384,448,512};
    localparam logic [31:0] PACKAGE_TAGS = 2 * (2**UNIT_ID_W);

    logic [UNIT_ID_W-1:0] s0_unit_id_next;
    logic s0_package_id_next;
    logic s0_final_snapshot_next;
    logic [767:0] s0_region_next;
    logic [9:0] s0_region_bits_next;
    logic [9:0] s0_available_bits_next;
    logic [6:0] s0_header_size_bits;
    logic [3:0] s0_format_id_next;
    logic s0_decor_next;
    logic [3:0] s0_strategy_next;
    logic s0_header_error;
    logic [3:0][6:0] s0_index_start_next;
    logic [6:0] s0_index_end_next;
    logic s0_error_next;
    logic [UNIT_ID_W-1:0] s0_unit_id;
    logic s0_package_id;
    logic s0_final_snapshot;
    logic [767:0] s0_region;
    logic [9:0] s0_region_bits;
    logic [9:0] s0_available_bits;
    logic [3:0] s0_format_id;
    logic s0_decor;
    logic [3:0][6:0] s0_index_start;
    logic [3:0] s0_strategy;
    logic [6:0] s0_index_end;
    logic s0_error;
    logic [35:0][5:0] s1_pair_width_next;
    logic [35:0][5:0] s1_pair_width;
    logic s1_error_next;
    logic [7:0][6:0] s1_window_length_next;
    logic [UNIT_ID_W-1:0] s1_unit_id;
    logic s1_package_id;
    logic s1_final_snapshot;
    logic [767:0] s1_region;
    logic [9:0] s1_region_bits;
    logic [9:0] s1_available_bits;
    logic [3:0] s1_format_id;
    logic s1_decor;
    logic [6:0] s1_index_end;
    logic s1_error;
    logic [7:0][6:0] s1_window_length;
    logic [3:0][7:0] s2_anchor_start_next;
    logic [7:0][9:0] s2_window_addr_next;
    logic [6:0] s2_size_bytes_next;
    logic s2_error_next;
    logic [UNIT_ID_W-1:0] s2_unit_id;
    logic s2_package_id;
    logic s2_final_snapshot;
    logic [767:0] s2_region;
    logic [9:0] s2_region_bits;
    logic [3:0] s2_format_id;
    logic s2_decor;
    logic [35:0][5:0] s2_pair_width;
    logic [3:0][7:0] s2_anchor_start;
    logic [7:0][9:0] s2_window_addr;
    logic [6:0] s2_size_bytes;
    logic s2_error;

    logic [UNIT_ID_W-1:0] s3_unit_id;
    logic s3_package_id;
    logic s3_final_snapshot;
    logic [3:0] s3_format_id;
    logic s3_decor;
    logic [3:0][31:0] s3_anchors_next;
    logic [3:0][31:0] s3_anchors;
    logic [575:0] s3_window_data_next;
    logic [575:0] s3_window_data;
    logic [35:0][5:0] s3_pair_width;
    logic [19:0][5:0] s3_half_offset_next;
    logic [19:0][5:0] s3_half_offset;
    logic [6:0] s3_size_bytes;
    logic s3_error;
    logic s3_valid;
    logic s3_ready;

    logic [3:0] s4_format_id_next;
    logic s4_decor_next;
    logic [511:0] s4_samples_next;
    logic [6:0] s4_size_bytes_next;
    logic s4_valid_next;
    logic s4_input_ready;
    logic s0_valid;
    logic s0_ready;
    logic s1_valid;
    logic s1_ready;
    logic s2_valid;
    logic s2_ready;
    logic emit_result;
    logic snapshot_consumed;
    logic [PACKAGE_TAGS-1:0] result_sent;
    logic [UNIT_ID_W:0] snapshot_tag;

    logic [9:0] s0_input_available_bits;
    logic [191:0] s0_header_edge;
    logic [2:0] s0_header_channels;
    logic [3:0][5:0] s0_header_sample_widths;
    logic [3:0][6:0] s0_header_sample_counts;
    logic [3:0][6:0] s0_index_lengths;
    logic [3:0][6:0] s0_index_preceding;
    logic [3:0][5:0] s2_anchor_widths;
    logic [3:0][7:0] s2_anchor_preceding;
    logic [7:0] s2_anchors_end;
    logic [9:0] s2_used_bits;
    logic [191:0] s3_edge;
    logic [3:0][5:0] s3_sample_widths;
    logic [15:0][7:0][6:0] s2_scan_lengths;
    logic [8:0][9:0] s2_group_prefix;
    logic [9:0] s2_reverse_base;
    logic [7:0][9:0] s2_forward_start;
    logic [7:0][9:0] s2_reverse_start;
    logic [7:0][9:0] s2_length_scan [0:3];
    logic [15:0][7:0][9:0] s2_window_addresses;
    logic [35:0][1:0][31:0] s4_expanded_pairs;
    logic [7:0][3:0] s1_length_single;
    logic [7:0] s1_narrow_nonzero;
    logic [15:0][511:0] s4_format_samples;

    // S0: find index locations at the selected package edge.
    assign s0_unit_id_next = s_unit_id;
    assign s0_package_id_next = s_pkg_id;
    assign s0_final_snapshot_next = s_final;
    assign s0_region_next = s_region;
    always_comb begin
        case (s_cbmd)
            4'd1: s0_region_bits_next = 10'd256;
            4'd2, 4'd3, 4'd4: s0_region_bits_next = 10'd512;
            4'd5: s0_region_bits_next = 10'd768;
            default: s0_region_bits_next = '0;
        endcase
    end
    assign s0_input_available_bits = {s_available_bytes, 3'b0};
    assign s0_available_bits_next = s0_input_available_bits > s0_region_bits_next ?
        s0_region_bits_next : s0_input_available_bits;

    // Header and indexes fit in the outer 107 bits. The longest header,
    // indexes and anchors together use 179 bits of the 192-bit edge.
    always_comb begin
        if (!s_pkg_id) begin
            s0_header_edge = s_region[191:0];
        end else begin
            case (s0_region_bits_next)
                10'd256: s0_header_edge = s_region[255:64];
                10'd512: s0_header_edge = s_region[511:320];
                default: s0_header_edge = s_region[767:576];
            endcase
        end
    end
    assign s0_format_id_next = s_pkg_id ? s0_header_edge[189:186] : s0_header_edge[5:2];
    always_comb begin
        case (s0_format_id_next)
            4'd1, 4'd2, 4'd3: s0_header_channels = 3'd1;
            4'd6, 4'd7, 4'd8, 4'd12: s0_header_channels = 3'd2;
            4'd9, 4'd13, 4'd14: s0_header_channels = 3'd3;
            4'd4, 4'd5, 4'd10, 4'd11: s0_header_channels = 3'd4;
            default: s0_header_channels = '0;
        endcase
    end
    assign s0_decor_next = (s_pkg_id ? s0_header_edge[185] : s0_header_edge[6]) &&
        (s0_format_id_next == 4'd4 || s0_format_id_next == 4'd5 ||
         s0_format_id_next == 4'd9 || s0_format_id_next == 4'd10 || s0_format_id_next == 4'd11);
    assign s0_strategy_next = s_pkg_id ?
        {s0_header_edge[181], s0_header_edge[182], s0_header_edge[183], s0_header_edge[184]} :
        s0_header_edge[10:7];
    assign s0_header_size_bits = 7'd7 + 7'(s0_header_channels);
    assign s0_header_error = s0_region_bits_next == 0 || s0_header_channels == 0 ||
        (s_pkg_id ? s0_header_edge[191:190] != 2'b0 : s0_header_edge[1:0] != 2'b0) ||
        (s_pkg_id ? s0_available_bits_next < s0_region_bits_next :
                    s0_available_bits_next < 10'(s0_header_size_bits));

    // Compute each channel's index field from its length and the preceding
    // lengths. Within either package direction, index zero is at the low end.
    assign s0_header_sample_widths = FORMAT_WIDTHS[s0_format_id_next];
    assign s0_header_sample_counts = FORMAT_SAMPLE_COUNTS[s0_format_id_next];
    assign s0_index_preceding[0] = '0;
    assign s0_index_preceding[1] = s0_index_lengths[0];
    assign s0_index_preceding[2] = s0_index_lengths[0] + s0_index_lengths[1];
    assign s0_index_preceding[3] = s0_index_preceding[2] + s0_index_lengths[2];
    assign s0_index_end_next = s0_header_size_bits + s0_index_preceding[2] +
        (s0_index_lengths[2] + s0_index_lengths[3]);
    assign s0_error_next = s0_header_error ||
        (!s_pkg_id && 10'(s0_index_end_next) > s0_available_bits_next);

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : index_channel
            logic [5:0] sample_width;
            logic [6:0] sample_count;
            logic [2:0] index_width;
            logic [6:0] index_count;
            logic [6:0] start_from_edge;
            logic [6:0] index_start;
            assign sample_width = s0_header_sample_widths[channel];
            assign sample_count = s0_header_sample_counts[channel];
            assign index_width = sample_width == 6'd32 ? 3'd5 :
                (sample_width >= 6'd16 ? 3'd4 : 3'd3);
            assign index_count = s0_strategy_next[channel] ? sample_count >> 1 : 7'd1;
            assign s0_index_lengths[channel] = sample_count == 0 ? 7'd0 :
                index_count * 7'(index_width);
            assign start_from_edge = s0_header_size_bits + s0_index_preceding[channel];
            assign index_start = s_pkg_id ? 7'd107-start_from_edge-s0_index_lengths[channel] :
                start_from_edge;
            assign s0_index_start_next[channel] = index_start;
        end
    endgenerate

    // S1: decode each index once. The same routed widths feed the length
    // adders and the S1 payload, so a stall cannot separate them.
    logic [106:0] s1_edge_indexes;
    logic [3:0][31:0][5:0] s1_widths;
    logic [3:0][31:0] s1_invalid;
    logic [35:0][5:0] s1_routed_widths [0:15];
    logic [7:0][3:0] s1_routed_single [0:15];

    assign s1_error_next = s0_error || (|s1_invalid);
    always_comb begin
        if (!s0_package_id) s1_edge_indexes = s0_region[106:0];
        else begin
            case (s0_region_bits)
                10'd256: s1_edge_indexes = s0_region[255 -: 107];
                10'd512: s1_edge_indexes = s0_region[511 -: 107];
                default: s1_edge_indexes = s0_region[767 -: 107];
            endcase
        end
    end

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : decode_channel
            localparam logic [5:0] MAX_PAIRS = channel == 0 ? 6'd32 : (channel == 1 ? 6'd16 : 6'd8);
            logic [5:0] sample_width;
            logic [2:0] index_bits;
            logic [4:0] terminal;
            logic [159:0] field;
            assign sample_width = FORMAT_WIDTHS[s0_format_id][channel];
            assign index_bits = sample_width == 32 ? 3'd5 : (sample_width >= 16 ? 3'd4 : 3'd3);
            assign terminal = (5'b1 << index_bits) - 5'd1;
            assign field = 160'(s1_edge_indexes >> s0_index_start[channel]);
            for (genvar pair_id = 0; pair_id < 32; pair_id++) begin : decode_pair
                if (pair_id < MAX_PAIRS) begin : present
                    logic [4:0] code;
                    logic [4:0] pair_code;
                    logic [5:0] width;
                    assign pair_code = index_bits == 5 ? field[5*pair_id +: 5] :
                        (index_bits == 4 ? 5'(field[4*pair_id +: 4]) : 5'(field[3*pair_id +: 3]));
                    assign code = s0_strategy[channel] ? pair_code : field[4:0] & terminal;
                    assign width = code == 0 ? 6'd0 :
                        (code == terminal ? sample_width : 6'(code) + 6'd1);
                    assign s1_widths[channel][pair_id] = width;
                    if (channel == 3 && pair_id < 8) begin : narrow_code
                        // Both global and pair strategies have already selected code.
                        assign s1_narrow_nonzero[pair_id] = code == 5'd1;
                    end
                    assign s1_invalid[channel][pair_id] = pair_id < (FORMAT_SAMPLE_COUNTS[s0_format_id][channel] >> 1) &&
                        (width > sample_width || (code == terminal && sample_width <= 6'(terminal)));
                end else begin : unused
                    assign s1_widths[channel][pair_id] = '0;
                    assign s1_invalid[channel][pair_id] = 1'b0;
                end
            end
        end
    endgenerate

    // Format constants wire logical group/pair numbers to physical slots.
    // Only the final format selectors depend on the live stage's format.
    generate
        for (genvar fmt_id = 0; fmt_id < 16; fmt_id++) begin : map_format
            localparam logic [3:0][6:0] COUNTS = FORMAT_SAMPLE_COUNTS[fmt_id];
            localparam logic [3:0][5:0] WIDTHS = FORMAT_WIDTHS[fmt_id];
            localparam logic [5:0] FIRST1 = 6'(COUNTS[0] >> 1);
            localparam logic [5:0] FIRST2 = FIRST1 + 6'(COUNTS[1] >> 1);
            localparam logic [5:0] FIRST3 = FIRST2 + 6'(COUNTS[2] >> 1);
            localparam logic [3:0][5:0] CHANNEL_FIRST = {FIRST3,FIRST2,FIRST1,6'd0};
            // Pack directly in raw pixel order, including format 14's final C0.
            localparam logic [8:0] BASE1 = 9'(WIDTHS[0]);
            localparam logic [8:0] BASE2 = BASE1 + 9'(WIDTHS[1]);
            localparam logic [8:0] BASE3 = BASE2 + 9'(WIDTHS[2]);
            localparam logic [3:0][8:0] BASE = {BASE3,BASE2,BASE1,9'd0};
            localparam logic [8:0] STRIDE = BASE3 + 9'(WIDTHS[3]);
            for (genvar c = 0; c < 4; c++) begin : anchor_slot
                if (WIDTHS[c] != 0) begin : used_plane
                    assign s4_format_samples[fmt_id][BASE[c] +: WIDTHS[c]] =
                        s3_anchors[c][WIDTHS[c]-1:0];
                end
            end
            if (fmt_id == 0 || fmt_id == 15) begin : invalid_format
                assign s4_format_samples[fmt_id] = '0;
            end

            for (genvar g = 0; g < 8; g++) begin : map_group
                localparam logic [5:0] FIRST = GROUP_PAIR_BEGIN[fmt_id][g];
                localparam logic [5:0] LIMIT = GROUP_PAIR_BEGIN[fmt_id][g+1];
                localparam logic [2:0] SLOT = GROUP_WINDOW[fmt_id][g];
                localparam logic [1:0] C = FIRST < FIRST1 ? 0 : FIRST < FIRST2 ? 1 : FIRST < FIRST3 ? 2 : 3;
                localparam logic [5:0] W = WIDTHS[C];
                localparam logic [5:0] CHANNEL_END = CHANNEL_FIRST[C] + 6'(COUNTS[C] >> 1);

                if (FIRST == LIMIT) begin : unused_window
                    assign s2_scan_lengths[fmt_id][g] = '0;
                    assign s2_window_addresses[fmt_id][SLOT] = '0;
                end
                else begin : address
                    // Find the inclusive channel bounds at elaboration. Mirroring
                    // twice restores the original physical window assignment.
                    for (genvar lo = 0; lo <= g; lo++) begin : lower_bound
                        if (GROUP_PAIR_BEGIN[fmt_id][lo] == CHANNEL_FIRST[C]) begin : channel_first
                            for (genvar hi = g; hi < 8; hi++) begin : upper_bound
                                if (GROUP_PAIR_BEGIN[fmt_id][hi] < CHANNEL_END &&
                                    GROUP_PAIR_BEGIN[fmt_id][hi+1] == CHANNEL_END) begin : channel_last
                                    localparam logic [2:0] MIRROR = 3'(lo + hi - g);
                                    localparam logic [2:0] REVERSE_SLOT = GROUP_WINDOW[fmt_id][MIRROR];
                                    assign s2_scan_lengths[fmt_id][g] = s1_package_id ?
                                        s1_window_length[REVERSE_SLOT] : s1_window_length[SLOT];
                                    assign s2_window_addresses[fmt_id][SLOT] = s1_package_id ?
                                        s2_reverse_start[MIRROR] : s2_forward_start[g];
                                end
                            end
                        end
                    end
                end

                for (genvar p = 0; p < 8; p++) begin : map_pair
                    if (FIRST+p < LIMIT) begin : active
                        localparam logic [5:0] PAIR_ID = FIRST + 6'(p) - CHANNEL_FIRST[C];
                        localparam logic [6:0] SAMPLE = 7'd1 + 7'(PAIR_ID)*7'd2;
                        localparam logic SINGLE = SAMPLE+1 == COUNTS[C];
                        assign s1_routed_widths[fmt_id][4*SLOT+p] = s1_widths[C][PAIR_ID];
                        if (p < 4) begin : length_lane
                            assign s1_routed_single[fmt_id][SLOT][p] = SINGLE;
                        end
                        localparam logic [8:0] POS = BASE[C] + 9'(SAMPLE)*STRIDE;
                        assign s4_format_samples[fmt_id][POS +: W] = s4_expanded_pairs[4*SLOT+p][0][W-1:0];
                        if (!SINGLE) begin : second_member
                            assign s4_format_samples[fmt_id][POS+STRIDE +: W] = s4_expanded_pairs[4*SLOT+p][1][W-1:0];
                        end
                    end else if (p < WINDOW_PAIRS[SLOT]) begin : inactive
                        assign s1_routed_widths[fmt_id][4*SLOT+p] = '0;
                        if (p < 4) begin : length_lane
                            assign s1_routed_single[fmt_id][SLOT][p] = 1'b0;
                        end
                    end
                end
            end
        end
    endgenerate
    assign s1_pair_width_next = s1_routed_widths[s0_format_id];
    assign s1_length_single = s1_routed_single[s0_format_id];

    generate
        for (genvar slot = 0; slot < 8; slot++) begin : window_length
            // S1: only format 11 C3 in slot 7 can exceed four pairs.
            logic [3:0][6:0] pair_lengths;
            logic [6:0] normal_length;
            for (genvar p = 0; p < 4; p++) begin : length_pair
                logic [5:0] w;
                assign w = s1_pair_width_next[4*slot+p];
                assign pair_lengths[p] = s1_length_single[slot][p] ? 7'(w) : {w,1'b0};
            end
            assign normal_length = (pair_lengths[0] + pair_lengths[1]) +
                                   (pair_lengths[2] + pair_lengths[3]);
            if (slot == 7) begin : narrow_channel
                // Legal widths are 0 and 2. Seven full pairs weigh four bits
                // each, the last singleton two. Invalid codes still set s1_invalid.
                logic [2:0] count;
                logic [1:0] first;
                logic [1:0] second;
                logic [1:0] low;
                assign first = 2'(s1_narrow_nonzero[0]) + 2'(s1_narrow_nonzero[1]) + 2'(s1_narrow_nonzero[2]);
                assign second = 2'(s1_narrow_nonzero[3]) + 2'(s1_narrow_nonzero[4]) + 2'(s1_narrow_nonzero[5]);
                assign low = 2'(first[0]) + 2'(second[0]) + 2'(s1_narrow_nonzero[6]);
                assign count[0] = low[0];
                assign count[2:1] = 2'(first[1]) + 2'(second[1]) + 2'(low[1]);
                assign s1_window_length_next[slot] = s0_format_id == 4'd11 ?
                    {2'b00,count,s1_narrow_nonzero[7],1'b0} : normal_length;
            end else begin : regular_channel
                assign s1_window_length_next[slot] = normal_length;
            end
        end
    endgenerate

    // S2: calculate absolute window addresses and validate the package.
    // Place all anchors first, followed by the channel delta fields. Anchor
    // addresses are local to the edge window; delta addresses span the region.
    assign s2_anchor_widths = FORMAT_WIDTHS[s1_format_id];
    assign s2_anchor_preceding[0] = '0;
    assign s2_anchor_preceding[1] = 8'(s2_anchor_widths[0]);
    assign s2_anchor_preceding[2] = 8'(s2_anchor_widths[0]) + 8'(s2_anchor_widths[1]);
    assign s2_anchor_preceding[3] = s2_anchor_preceding[2] + 8'(s2_anchor_widths[2]);
    assign s2_anchors_end = 8'(s1_index_end) + s2_anchor_preceding[3] + 8'(s2_anchor_widths[3]);
    assign s2_used_bits = 10'(s2_anchors_end) + s2_group_prefix[8];
    assign s2_window_addr_next = s2_window_addresses[s1_format_id];
    // The fields are contiguous. For pkg1 the header already required the
    // complete region, so the total length also checks the low boundary.
    assign s2_error_next = s1_error || s2_used_bits == 0 ||
        s2_used_bits > s1_region_bits || s2_used_bits > s1_available_bits;
    assign s2_size_bytes_next = 7'((s2_used_bits + 10'd7) >> 3);

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : layout_channel
            logic [7:0] anchor_start_from_edge;
            logic [7:0] anchor_end_from_edge;
            assign anchor_start_from_edge = 8'(s1_index_end) + s2_anchor_preceding[channel];
            assign anchor_end_from_edge = anchor_start_from_edge + 8'(s2_anchor_widths[channel]);
            assign s2_anchor_start_next[channel] = s2_anchor_widths[channel] == 0 ? 8'd0 :
                (s1_package_id ? 8'd192-anchor_end_from_edge : anchor_start_from_edge);
        end
    endgenerate

    // Scan from the package edge. pkg1 visits groups within each channel
    // in reverse order, so its low address includes the current length.
    assign s2_reverse_base = s1_region_bits - 10'(s2_anchors_end);
    assign s2_group_prefix[0] = '0;
    generate
        for (genvar g = 0; g < 8; g++) begin : group_scan
            assign s2_length_scan[0][g] = 10'(s2_scan_lengths[s1_format_id][g]);
            for (genvar level = 0; level < 3; level++) begin : level_sum
                if (g >= (1 << level)) begin : add_prior_group
                    assign s2_length_scan[level+1][g] = s2_length_scan[level][g] + s2_length_scan[level][g-(1<<level)];
                end
                else begin : pass_group
                    assign s2_length_scan[level+1][g] = s2_length_scan[level][g];
                end
            end
            assign s2_group_prefix[g+1] = s2_length_scan[3][g];
            assign s2_forward_start[g] = 10'(s2_anchors_end) + s2_group_prefix[g];
            assign s2_reverse_start[g] = s2_reverse_base - s2_group_prefix[g+1];
        end
    endgenerate

    // S3: capture anchors and the eight aligned windows in parallel with
    // the pair prefix sums. The 768-bit input region ends here.
    always_comb begin
        if (!s2_package_id) begin
            s3_edge = s2_region[191:0];
        end else begin
            case (s2_region_bits)
                10'd256: s3_edge = s2_region[255:64];
                10'd512: s3_edge = s2_region[511:320];
                default: s3_edge = s2_region[767:576];
            endcase
        end
    end
    assign s3_sample_widths = FORMAT_WIDTHS[s2_format_id];
    generate
        for (genvar channel = 0; channel < 4; channel++) begin : extract_anchor
            logic [31:0] mask;
            assign mask = 32'hffff_ffff >> (6'd32-s3_sample_widths[channel]);
            assign s3_anchors_next[channel] = s2_error ? '0 :
                32'(s3_edge >> s2_anchor_start[channel]) & mask;
        end
    endgenerate
    generate
        for (genvar slot = 0; slot < 8; slot++) begin : extract_window
            localparam logic [6:0] BITS = WINDOW_BITS[slot];
            localparam logic [31:0] WORDS = BITS == 64 ? 32'd3 : 32'd4;
            logic [23:0][WORDS*32-1:0] candidates;
            logic [(23+WORDS)*32-1:0] padded_region;
            logic [9:0] address;
            localparam logic [31:0] BASE = WINDOW_BASE[slot];
            assign padded_region = {{(WORDS-1)*32{1'b0}},s2_region};
            for (genvar word_id = 0; word_id < 24; word_id++) begin : source_word
                assign candidates[word_id] = padded_region[word_id*32 +: WORDS*32];
            end
            assign address = s2_window_addr[slot];
            assign s3_window_data_next[BASE +: BITS] = BITS'(candidates[address[9:5]] >> address[4:0]);

            // Each preceding full pair contributes twice its width. Store
            // half-offsets only for p>=2. Slots 0..6 need two each, slot 7 six.
            localparam logic [3:0] PAIRS = WINDOW_PAIRS[slot];
            localparam logic [31:0] LEVELS = PAIRS == 8 ? 32'd3 : 32'd2;
            logic [PAIRS-1:0][5:0] width_scan [0:LEVELS];
            for (genvar p = 0; p < PAIRS; p++) begin : pair_prefix
                assign width_scan[0][p] = s2_pair_width[4*slot+p];
                for (genvar level = 0; level < LEVELS; level++) begin : sum_level
                    if (p >= (1 << level)) begin : add_prior_pair
                        assign width_scan[level+1][p] = width_scan[level][p] + width_scan[level][p-(1<<level)];
                    end else begin : pass_pair
                        assign width_scan[level+1][p] = width_scan[level][p];
                    end
                end
                if (p >= 2) begin : store_offset
                    assign s3_half_offset_next[2*slot+p-2] = width_scan[LEVELS][p-1];
                end
            end
        end
    endgenerate

    // S4: local offsets, widths and data all come from the same S3 head.
    generate
        for (genvar slot = 0; slot < 8; slot++) begin : extract_delta
            localparam logic [6:0] BITS = WINDOW_BITS[slot];
            localparam logic [31:0] BASE = WINDOW_BASE[slot];
            localparam logic [3:0] PAIRS = WINDOW_PAIRS[slot];
            logic [BITS-1:0] aligned;
            assign aligned = s3_window_data[BASE +: BITS];
            for (genvar p = 0; p < PAIRS; p++) begin : extract_pair
                logic [5:0] width;
                logic [6:0] local_start;
                logic [63:0] pair_data;
                logic [31:0] mask;
                logic [4:0] sign_index;
                assign width = s3_pair_width[4*slot+p];
                if (p == 0) begin : first_pair
                    assign local_start = '0;
                end else if (p == 1) begin : second_pair
                    assign local_start = {s3_pair_width[4*slot],1'b0};
                end else begin : later_pair
                    assign local_start = {s3_half_offset[2*slot+p-2],1'b0};
                end
                assign pair_data = 64'(aligned >> local_start);
                assign mask = 32'hffff_ffff >> (6'd32-width);
                assign sign_index = 5'(width-6'd1);
                for (genvar member = 0; member < 2; member++) begin : signed_delta
                    logic [31:0] bits;
                    logic sign_fill;
                    if (member == 0) begin : low_member
                        assign bits = pair_data[31:0];
                    end else begin : high_member
                        assign bits = 32'(pair_data >> width);
                    end
                    assign sign_fill = width != 0 && bits[sign_index];
                    assign s4_expanded_pairs[4*slot+p][member] = (bits & mask) | ({32{sign_fill}} & ~mask);
                end
            end
        end
    endgenerate

    assign s4_format_id_next = s3_error ? 4'd0 : s3_format_id;
    assign s4_decor_next = !s3_error && s3_decor;
    assign s4_size_bytes_next = s3_error ? 7'd0 : s3_size_bytes;
    assign s4_samples_next = s3_error ? 512'd0 : s4_format_samples[s3_format_id];

    // Consume the S3 head exactly once. Only a new response needs space
    // in S4. A duplicate final snapshot still clears the suppression bit.
    assign snapshot_tag = {s3_unit_id, s3_package_id};
    assign emit_result = (!s3_error || s3_final_snapshot) && !result_sent[snapshot_tag];
    assign s3_ready = !emit_result || s4_input_ready;
    assign snapshot_consumed = s3_valid && s3_ready;
    assign s4_valid_next = s3_valid && emit_result;

    generate
        for (genvar tag = 0; tag < PACKAGE_TAGS; tag++) begin : package_tag
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) result_sent[tag] <= 1'b0;
                else if (snapshot_consumed && snapshot_tag == (UNIT_ID_W+1)'(tag)) begin
                    if (s3_final_snapshot) result_sent[tag] <= 1'b0;
                    else if (emit_result) result_sent[tag] <= 1'b1;
                end
            end
        end
    endgenerate

    // Each payload lists fields from MSB to LSB in the same order at both ports.
    de_rs_reg #(.NORST(1), .PLD_W(S0_BITS)) u_s0_find_index (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(s_valid), .ready_o(s_ready),
        .valid_o(s0_valid), .ready_i(s0_ready),
        .payload_i({
            s0_unit_id_next, s0_package_id_next, s0_final_snapshot_next,
            s0_region_next, s0_region_bits_next, s0_available_bits_next, s0_format_id_next, s0_decor_next,
            s0_index_start_next, s0_strategy_next, s0_index_end_next, s0_error_next
        }),
        .payload_o({
            s0_unit_id, s0_package_id, s0_final_snapshot,
            s0_region, s0_region_bits, s0_available_bits, s0_format_id, s0_decor,
            s0_index_start, s0_strategy, s0_index_end, s0_error
        })
    );

    de_rs_reg #(.NORST(1), .PLD_W(S1_BITS)) u_s1_index_to_window_length (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(s0_valid), .ready_o(s0_ready),
        .valid_o(s1_valid), .ready_i(s1_ready),
        .payload_i({
            s0_unit_id, s0_package_id, s0_final_snapshot,
            s0_region, s0_region_bits, s0_available_bits, s0_format_id, s0_decor,
            s1_pair_width_next, s0_index_end, s1_error_next, s1_window_length_next
        }),
        .payload_o({
            s1_unit_id, s1_package_id, s1_final_snapshot,
            s1_region, s1_region_bits, s1_available_bits, s1_format_id, s1_decor,
            s1_pair_width, s1_index_end, s1_error, s1_window_length
        })
    );

    de_rs_reg #(.NORST(1), .PLD_W(S2_BITS)) u_s2_cal_window_addr (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(s1_valid), .ready_o(s1_ready),
        .valid_o(s2_valid), .ready_i(s2_ready),
        .payload_i({
            s1_unit_id, s1_package_id, s1_final_snapshot,
            s1_region, s1_region_bits, s1_format_id, s1_decor,
            s1_pair_width, s2_anchor_start_next, s2_window_addr_next, s2_size_bytes_next, s2_error_next
        }),
        .payload_o({
            s2_unit_id, s2_package_id, s2_final_snapshot,
            s2_region, s2_region_bits, s2_format_id, s2_decor,
            s2_pair_width, s2_anchor_start, s2_window_addr, s2_size_bytes, s2_error
        })
    );

    de_rs_reg #(.NORST(1), .PLD_W(S3_BITS)) u_s3_extract_window (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(s2_valid), .ready_o(s2_ready),
        .valid_o(s3_valid), .ready_i(s3_ready),
        .payload_i({
            s2_unit_id, s2_package_id, s2_final_snapshot, s2_format_id, s2_decor,
            s3_anchors_next, s3_window_data_next, s2_pair_width, s3_half_offset_next, s2_size_bytes, s2_error
        }),
        .payload_o({
            s3_unit_id, s3_package_id, s3_final_snapshot, s3_format_id, s3_decor,
            s3_anchors, s3_window_data, s3_pair_width, s3_half_offset, s3_size_bytes, s3_error
        })
    );

    de_rs_reg #(.NORST(1), .PLD_W(S4_BITS)) u_s4_extract_delta (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(s4_valid_next), .ready_o(s4_input_ready),
        .valid_o(m_valid), .ready_i(m_ready),
        .payload_i({
            s3_unit_id, s3_package_id, s4_format_id_next, s4_decor_next,
            s4_samples_next, s4_size_bytes_next, s3_error
        }),
        .payload_o({
            m_unit_id, m_pkg_id, m_fmt, m_decor,
            m_samples, m_size_bytes, m_error
        })
    );

endmodule : uddc_channel_split
