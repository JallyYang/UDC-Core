`ifndef UDDC_PARSE_OFFSET_REG
`define UDDC_PARSE_OFFSET_REG 1
`endif
`ifndef UDDC_PARSE_INDEX_REG
`define UDDC_PARSE_INDEX_REG 1
`endif
`ifndef UDDC_PARSE_LAYOUT_REG
`define UDDC_PARSE_LAYOUT_REG 1
`endif

module uddc_channel_split
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic OFFSET_REGISTERED = `UDDC_PARSE_OFFSET_REG,
        parameter logic INDEX_REGISTERED = `UDDC_PARSE_INDEX_REG,
        parameter logic LAYOUT_REGISTERED = `UDDC_PARSE_LAYOUT_REG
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
    // Compact index metadata: four starts in the index window and four strategy bits.
    localparam logic [31:0] INDEX_BITS = METADATA_BITS+28+4+7+1;
    localparam logic [31:0] OFFSET_BITS = INDEX_BITS+8*7;
    localparam logic [31:0] LAYOUT_BITS = (METADATA_BITS-10)+28+4+4*8+8*10+7+1;
    localparam logic [31:0] PACKAGE_TAGS = 2 * (2**UNIT_ID_W);

    logic [UNIT_ID_W-1:0] header_unit_id;
    logic header_package_id;
    logic header_final_snapshot;
    logic [767:0] header_region;
    logic [9:0] header_region_bits;
    logic [9:0] header_available_bits;
    logic [6:0] header_size_bits;
    logic [3:0] header_format_id;
    logic header_decor;
    logic [3:0] header_strategy;
    logic header_error;
    logic [3:0][6:0] header_index_start;
    logic [6:0] index_next_end;
    logic index_next_error;
    logic [UNIT_ID_W-1:0] index_unit_id;
    logic index_package_id;
    logic index_final_snapshot;
    logic [767:0] index_region;
    logic [9:0] index_region_bits;
    logic [9:0] index_available_bits;
    logic [3:0] index_format_id;
    logic index_decor;
    logic [3:0][6:0] index_field_start;
    logic [3:0] index_strategy;
    logic [6:0] index_end;
    logic index_error;
    logic [7:0][6:0] offset_next_group_length;
    logic [UNIT_ID_W-1:0] offset_unit_id;
    logic offset_package_id;
    logic offset_final_snapshot;
    logic [767:0] offset_region;
    logic [9:0] offset_region_bits;
    logic [9:0] offset_available_bits;
    logic [3:0] offset_format_id;
    logic offset_decor;
    logic [3:0][6:0] offset_index_start;
    logic [3:0] offset_strategy;
    logic [6:0] offset_index_end;
    logic offset_error;
    logic [7:0][6:0] offset_group_length;
    logic [3:0][7:0] layout_next_anchor_start;
    logic [7:0][9:0] layout_next_window_start;
    logic [6:0] layout_next_size_bytes;
    logic layout_next_error;
    logic [UNIT_ID_W-1:0] layout_unit_id;
    logic layout_package_id;
    logic layout_final_snapshot;
    logic [767:0] layout_region;
    logic [9:0] layout_region_bits;
    logic [3:0] layout_format_id;
    logic layout_decor;
    logic [3:0][6:0] layout_index_start;
    logic [3:0] layout_strategy;
    logic [3:0][7:0] layout_anchor_start;
    logic [7:0][9:0] layout_window_start;
    logic [6:0] layout_size_bytes;
    logic layout_error;
    logic [3:0] parsed_format_id;
    logic parsed_decor;
    logic [3:0][31:0] parsed_anchors;
    logic [511:0] parsed_samples;
    logic [6:0] parsed_size_bytes;
    logic parsed_error;
    logic index_valid;
    logic index_ready;
    logic offset_valid;
    logic offset_ready;
    logic layout_valid;
    logic layout_ready;
    logic output_ready;
    logic emit_result;
    logic snapshot_consumed;
    logic [PACKAGE_TAGS-1:0] result_sent;
    logic [UNIT_ID_W:0] snapshot_tag;

    logic [9:0] input_available_bits;
    logic [191:0] header_edge;
    logic [2:0] header_channels;
    logic [3:0][5:0] header_sample_widths;
    logic [3:0][6:0] header_sample_counts;
    logic [3:0][6:0] index_lengths;
    logic [3:0][6:0] index_preceding;
    logic [3:0][5:0] anchor_widths;
    logic [3:0][7:0] anchor_preceding;
    logic [7:0] anchors_end;
    logic [9:0] layout_used_bits;
    logic [191:0] layout_edge;
    logic [3:0][5:0] layout_sample_widths;
    logic [15:0][7:0][6:0] scan_lengths;
    logic [8:0][9:0] group_prefix;
    logic [9:0] reverse_base;
    logic [7:0][9:0] forward_start;
    logic [7:0][9:0] reverse_start;
    logic [7:0][9:0] length_scan [0:3];
    logic [15:0][7:0][9:0] window_addresses;
    logic [7:0][7:0][1:0][31:0] expanded_pairs;
    logic [1:0][7:0][7:0][5:0] window_pair_width;
    logic [7:0][3:0] length_single;
    logic [7:0] narrow_nonzero;
    logic bad_index;
    logic [15:0][511:0] format_samples;

    // Decode the occupied region and read the fixed header slices.
    assign header_unit_id = s_unit_id;
    assign header_package_id = s_pkg_id;
    assign header_final_snapshot = s_final;
    assign header_region = s_region;
    always_comb begin
        case (s_cbmd)
            4'd1: header_region_bits = 10'd256;
            4'd2, 4'd3, 4'd4: header_region_bits = 10'd512;
            4'd5: header_region_bits = 10'd768;
            default: header_region_bits = '0;
        endcase
    end
    assign input_available_bits = {s_available_bytes, 3'b0};
    assign header_available_bits = input_available_bits > header_region_bits ?
        header_region_bits : input_available_bits;

    // Header and indexes fit in the outer 107 bits. The longest header,
    // indexes and anchors together use 179 bits of the 192-bit edge.
    always_comb begin
        if (!s_pkg_id) begin
            header_edge = s_region[191:0];
        end else begin
            case (header_region_bits)
                10'd256: header_edge = s_region[255:64];
                10'd512: header_edge = s_region[511:320];
                default: header_edge = s_region[767:576];
            endcase
        end
    end
    assign header_format_id = s_pkg_id ? header_edge[189:186] : header_edge[5:2];
    always_comb begin
        case (header_format_id)
            4'd1, 4'd2, 4'd3: header_channels = 3'd1;
            4'd6, 4'd7, 4'd8, 4'd12: header_channels = 3'd2;
            4'd9, 4'd13, 4'd14: header_channels = 3'd3;
            4'd4, 4'd5, 4'd10, 4'd11: header_channels = 3'd4;
            default: header_channels = '0;
        endcase
    end
    assign header_decor = (s_pkg_id ? header_edge[185] : header_edge[6]) &&
        (header_format_id == 4'd4 || header_format_id == 4'd5 ||
         header_format_id == 4'd9 || header_format_id == 4'd10 || header_format_id == 4'd11);
    assign header_strategy = s_pkg_id ?
        {header_edge[181], header_edge[182], header_edge[183], header_edge[184]} :
        header_edge[10:7];
    assign header_size_bits = 7'd7 + 7'(header_channels);
    assign header_error = header_region_bits == 0 || header_channels == 0 ||
        (s_pkg_id ? header_edge[191:190] != 2'b0 : header_edge[1:0] != 2'b0) ||
        (s_pkg_id ? header_available_bits < header_region_bits :
                    header_available_bits < 10'(header_size_bits));

    // Compute each channel's index field from its length and the preceding
    // lengths. Within either package direction, index zero is at the low end.
    assign header_sample_widths = FORMAT_WIDTHS[header_format_id];
    assign header_sample_counts = FORMAT_SAMPLE_COUNTS[header_format_id];
    assign index_preceding[0] = '0;
    assign index_preceding[1] = index_lengths[0];
    assign index_preceding[2] = index_lengths[0] + index_lengths[1];
    assign index_preceding[3] = index_preceding[2] + index_lengths[2];
    assign index_next_end = header_size_bits + index_preceding[2] +
        (index_lengths[2] + index_lengths[3]);
    assign index_next_error = header_error ||
        (!s_pkg_id && 10'(index_next_end) > header_available_bits);

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : index_channel
            logic [5:0] sample_width;
            logic [6:0] sample_count;
            logic [2:0] index_width;
            logic [6:0] index_count;
            logic [6:0] start_from_edge;
            logic [6:0] index_start;
            assign sample_width = header_sample_widths[channel];
            assign sample_count = header_sample_counts[channel];
            assign index_width = sample_width == 6'd32 ? 3'd5 :
                (sample_width >= 6'd16 ? 3'd4 : 3'd3);
            assign index_count = header_strategy[channel] ? sample_count >> 1 : 7'd1;
            assign index_lengths[channel] = sample_count == 0 ? 7'd0 :
                index_count * 7'(index_width);
            assign start_from_edge = header_size_bits + index_preceding[channel];
            assign index_start = s_pkg_id ? 7'd107-start_from_edge-index_lengths[channel] :
                start_from_edge;
            assign header_index_start[channel] = index_start;
        end
    endgenerate

    // Place all anchors first, followed by the channel delta fields. Anchor
    // addresses are local to the edge window; delta addresses span the region.
    assign anchor_widths = FORMAT_WIDTHS[offset_format_id];
    assign anchor_preceding[0] = '0;
    assign anchor_preceding[1] = 8'(anchor_widths[0]);
    assign anchor_preceding[2] = 8'(anchor_widths[0]) + 8'(anchor_widths[1]);
    assign anchor_preceding[3] = anchor_preceding[2] + 8'(anchor_widths[2]);
    assign anchors_end = 8'(offset_index_end) + anchor_preceding[3] + 8'(anchor_widths[3]);
    assign layout_used_bits = 10'(anchors_end) + group_prefix[8];
    assign layout_next_window_start = window_addresses[offset_format_id];
    // The fields are contiguous. For pkg1 the header already required the
    // complete region, so the total length also checks the low boundary.
    assign layout_next_error = offset_error || layout_used_bits == 0 ||
        layout_used_bits > offset_region_bits || layout_used_bits > offset_available_bits;
    assign layout_next_size_bytes = 7'((layout_used_bits + 10'd7) >> 3);

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : layout_channel
            logic [7:0] anchor_start_from_edge;
            logic [7:0] anchor_end_from_edge;
            assign anchor_start_from_edge = 8'(offset_index_end) + anchor_preceding[channel];
            assign anchor_end_from_edge = anchor_start_from_edge + 8'(anchor_widths[channel]);
            assign layout_next_anchor_start[channel] = anchor_widths[channel] == 0 ? 8'd0 :
                (offset_package_id ? 8'd192-anchor_end_from_edge : anchor_start_from_edge);
        end
    endgenerate

    // Extract anchors from the edge and deltas from adjacent 32-bit words.
    always_comb begin
        if (!layout_package_id) begin
            layout_edge = layout_region[191:0];
        end else begin
            case (layout_region_bits)
                10'd256: layout_edge = layout_region[255:64];
                10'd512: layout_edge = layout_region[511:320];
                default: layout_edge = layout_region[767:576];
            endcase
        end
    end
    assign layout_sample_widths = FORMAT_WIDTHS[layout_format_id];
    generate
        for (genvar channel = 0; channel < 4; channel++) begin : extract_anchor
            logic [31:0] mask;
            assign mask = 32'hffff_ffff >> (6'd32-layout_sample_widths[channel]);
            assign parsed_anchors[channel] = layout_error ? '0 :
                32'(layout_edge >> layout_anchor_start[channel]) & mask;
        end
    endgenerate

    // Decode the original indexes at OFFSET and EXTRACT. No expanded widths
    // cross a register. The format-dependent connections below are fixed slices.
    generate
        for (genvar pass = 0; pass < 2; pass++) begin : decode_indexes
            logic [3:0] fmt;
            logic [3:0] strategy;
            logic [3:0][6:0] starts;
            logic [106:0] edge_indexes;
            logic [3:0][31:0][5:0] widths;
            logic [3:0][31:0] invalid;
            logic [7:0][7:0][5:0] routed_widths [0:15];
            logic [7:0][3:0] routed_single [0:15];

            if (pass == 0) begin : for_lengths
                assign fmt = index_format_id;
                assign strategy = index_strategy;
                assign starts = index_field_start;
                assign bad_index = |invalid;
                always_comb begin
                    if (!index_package_id) edge_indexes = index_region[106:0];
                    else begin
                        case (index_region_bits)
                            10'd256: edge_indexes = index_region[255 -: 107];
                            10'd512: edge_indexes = index_region[511 -: 107];
                            default: edge_indexes = index_region[767 -: 107];
                        endcase
                    end
                end
            end else begin : for_samples
                assign fmt = layout_format_id;
                assign strategy = layout_strategy;
                assign starts = layout_index_start;
                assign edge_indexes = layout_package_id ? layout_edge[191 -: 107] : layout_edge[106:0];
            end

            for (genvar channel = 0; channel < 4; channel++) begin : decode_channel
                localparam logic [5:0] MAX_PAIRS = channel == 0 ? 6'd32 : (channel == 1 ? 6'd16 : 6'd8);
                logic [5:0] sample_width;
                logic [2:0] index_bits;
                logic [4:0] terminal;
                logic [159:0] field;
                assign sample_width = FORMAT_WIDTHS[fmt][channel];
                assign index_bits = sample_width == 32 ? 3'd5 : (sample_width >= 16 ? 3'd4 : 3'd3);
                assign terminal = (5'b1 << index_bits) - 5'd1;
                assign field = 160'(edge_indexes >> starts[channel]);
                for (genvar pair_id = 0; pair_id < 32; pair_id++) begin : decode_pair
                    if (pair_id < MAX_PAIRS) begin : present
                        logic [4:0] code;
                        logic [4:0] pair_code;
                        logic [5:0] width;
                        assign pair_code = index_bits == 5 ? field[5*pair_id +: 5] :
                            (index_bits == 4 ? 5'(field[4*pair_id +: 4]) : 5'(field[3*pair_id +: 3]));
                        assign code = strategy[channel] ? pair_code : field[4:0] & terminal;
                        assign width = code == 0 ? 6'd0 :
                            (code == terminal ? sample_width : 6'(code) + 6'd1);
                        assign widths[channel][pair_id] = width;
                        if (pass == 0 && channel == 3 && pair_id < 8) begin : narrow_code
                            // Both global and pair strategies have already selected code.
                            assign narrow_nonzero[pair_id] = code == 5'd1;
                        end
                        assign invalid[channel][pair_id] = pair_id < (FORMAT_SAMPLE_COUNTS[fmt][channel] >> 1) &&
                            (width > sample_width || (code == terminal && sample_width <= 6'(terminal)));
                    end else begin : unused
                        assign widths[channel][pair_id] = '0;
                        assign invalid[channel][pair_id] = 1'b0;
                    end
                end
            end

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
                if (pass == 1) begin : pixel_roots
                    for (genvar c = 0; c < 4; c++) begin : anchor_slot
                        if (WIDTHS[c] != 0) begin : used_plane
                            assign format_samples[fmt_id][BASE[c] +: WIDTHS[c]] =
                                parsed_anchors[c][WIDTHS[c]-1:0];
                        end
                    end
                    if (fmt_id == 0 || fmt_id == 15) begin : invalid_format
                        assign format_samples[fmt_id] = '0;
                    end
                end

                for (genvar g = 0; g < 8; g++) begin : map_group
                    localparam logic [5:0] FIRST = GROUP_PAIR_BEGIN[fmt_id][g];
                    localparam logic [5:0] LIMIT = GROUP_PAIR_BEGIN[fmt_id][g+1];
                    localparam logic [2:0] SLOT = GROUP_WINDOW[fmt_id][g];
                    localparam logic [1:0] C = FIRST < FIRST1 ? 0 : FIRST < FIRST2 ? 1 : FIRST < FIRST3 ? 2 : 3;
                    localparam logic [5:0] W = WIDTHS[C];
                    localparam logic [5:0] CHANNEL_END = CHANNEL_FIRST[C] + 6'(COUNTS[C] >> 1);

                    if (pass == 0) begin : route_length
                        if (FIRST == LIMIT) begin : unused_window
                            assign scan_lengths[fmt_id][g] = '0;
                            assign window_addresses[fmt_id][SLOT] = '0;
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
                                            assign scan_lengths[fmt_id][g] = offset_package_id ?
                                                offset_group_length[REVERSE_SLOT] : offset_group_length[SLOT];
                                            assign window_addresses[fmt_id][SLOT] = offset_package_id ?
                                                reverse_start[MIRROR] : forward_start[g];
                                        end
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
                            assign routed_widths[fmt_id][SLOT][p] = widths[C][PAIR_ID];
                            if (pass == 0 && p < 4) begin : length_lane
                                assign routed_single[fmt_id][SLOT][p] = SINGLE;
                            end
                            if (pass == 1) begin : unpack_pair
                                localparam logic [8:0] POS = BASE[C] + 9'(SAMPLE)*STRIDE;
                                assign format_samples[fmt_id][POS +: W] = expanded_pairs[SLOT][p][0][W-1:0];
                                if (!SINGLE) begin : second_member
                                    assign format_samples[fmt_id][POS+STRIDE +: W] = expanded_pairs[SLOT][p][1][W-1:0];
                                end
                            end
                        end else begin : inactive
                            assign routed_widths[fmt_id][SLOT][p] = '0;
                            if (pass == 0 && p < 4) begin : length_lane
                                assign routed_single[fmt_id][SLOT][p] = 1'b0;
                            end
                        end
                    end
                end
            end
            assign window_pair_width[pass] = routed_widths[fmt];
            if (pass == 0) begin : length_flags
                assign length_single = routed_single[fmt];
            end
        end
    endgenerate

    // Scan from the package edge. pkg1 visits groups within each channel
    // in reverse order, so its low address includes the current length.
    assign reverse_base = offset_region_bits - 10'(anchors_end);
    assign group_prefix[0] = '0;
    generate
        for (genvar g = 0; g < 8; g++) begin : group_scan
            assign length_scan[0][g] = 10'(scan_lengths[offset_format_id][g]);
            for (genvar level = 0; level < 3; level++) begin : level_sum
                if (g >= (1 << level)) begin : add_prior_group
                    assign length_scan[level+1][g] = length_scan[level][g] + length_scan[level][g-(1<<level)];
                end
                else begin : pass_group
                    assign length_scan[level+1][g] = length_scan[level][g];
                end
            end
            assign group_prefix[g+1] = length_scan[3][g];
            assign forward_start[g] = 10'(anchors_end) + group_prefix[g];
            assign reverse_start[g] = reverse_base - group_prefix[g+1];
        end
    endgenerate

    generate
        for (genvar slot = 0; slot < 8; slot++) begin : extract_window
            localparam logic [6:0] BITS = WINDOW_BITS[slot];
            localparam logic [31:0] WORDS = BITS == 64 ? 32'd3 : 32'd4;
            logic [23:0][WORDS*32-1:0] candidates;
            logic [(23+WORDS)*32-1:0] padded_region;
            logic [9:0] address;
            logic [BITS-1:0] aligned;
            assign padded_region = {{(WORDS-1)*32{1'b0}},layout_region};
            for (genvar word_id = 0; word_id < 24; word_id++) begin : source_word
                assign candidates[word_id] = padded_region[word_id*32 +: WORDS*32];
            end
            assign address = layout_window_start[slot];
            assign aligned = BITS'(candidates[address[9:5]] >> address[4:0]);

            // S1: only format 11 C3 in slot 7 can exceed four pairs.
            logic [3:0][6:0] pair_lengths;
            logic [6:0] normal_length;
            for (genvar p = 0; p < 4; p++) begin : length_pair
                logic [5:0] w;
                assign w = window_pair_width[0][slot][p];
                assign pair_lengths[p] = length_single[slot][p] ? 7'(w) : {w,1'b0};
            end
            assign normal_length = (pair_lengths[0] + pair_lengths[1]) +
                                   (pair_lengths[2] + pair_lengths[3]);
            if (slot == 7) begin : narrow_channel
                // Legal widths are 0 and 2. Seven full pairs weigh four bits
                // each, the last singleton two. Invalid codes still set bad_index.
                logic [2:0] count;
                logic [1:0] first;
                logic [1:0] second;
                logic [1:0] low;
                assign first = 2'(narrow_nonzero[0]) + 2'(narrow_nonzero[1]) + 2'(narrow_nonzero[2]);
                assign second = 2'(narrow_nonzero[3]) + 2'(narrow_nonzero[4]) + 2'(narrow_nonzero[5]);
                assign low = 2'(first[0]) + 2'(second[0]) + 2'(narrow_nonzero[6]);
                assign count[0] = low[0];
                assign count[2:1] = 2'(first[1]) + 2'(second[1]) + 2'(low[1]);
                assign offset_next_group_length[slot] = index_format_id == 4'd11 ?
                    {2'b00,count,narrow_nonzero[7],1'b0} : normal_length;
            end else begin : regular_channel
                assign offset_next_group_length[slot] = normal_length;
            end

            // S3: a singleton is always last. Every predecessor contributes
            // twice its width, so scan half-offsets and wire the low bit to 0.
            localparam logic [3:0] PAIRS = WINDOW_PAIRS[slot];
            localparam logic [31:0] LEVELS = PAIRS == 8 ? 32'd3 : 32'd2;
            logic [PAIRS-1:0][5:0] width_scan [0:LEVELS];
            for (genvar p = 0; p < PAIRS; p++) begin : extract_pair
                logic [5:0] width;
                logic [6:0] local_start;
                logic [63:0] pair_data;
                logic [31:0] mask;
                logic [4:0] sign_index;
                assign width = window_pair_width[1][slot][p];
                assign width_scan[0][p] = width;
                for (genvar level = 0; level < LEVELS; level++) begin : sum_level
                    if (p >= (1 << level)) begin : add_prior_pair
                        assign width_scan[level+1][p] = width_scan[level][p] + width_scan[level][p-(1<<level)];
                    end else begin : pass_pair
                        assign width_scan[level+1][p] = width_scan[level][p];
                    end
                end
                if (p == 0) begin : first_pair
                    assign local_start = '0;
                end else begin : later_pair
                    assign local_start = {width_scan[LEVELS][p-1],1'b0};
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
                    assign expanded_pairs[slot][p][member] = (bits & mask) | ({32{sign_fill}} & ~mask);
                end
            end
        end
    endgenerate

    assign parsed_error = layout_error;
    assign parsed_format_id = parsed_error ? 4'd0 : layout_format_id;
    assign parsed_decor = !parsed_error && layout_decor;
    assign parsed_size_bytes = parsed_error ? 7'd0 : layout_size_bytes;
    assign parsed_samples = parsed_error ? 512'd0 : format_samples[layout_format_id];

    // Stage payload order: tag/final, region and limits, format/decor,
    // index locations/strategies, then the stage-specific layout/error fields.
    uddc_parse_stage #(.REGISTERED(INDEX_REGISTERED), .DATA_WIDTH(INDEX_BITS)) u_indexes (
        .clk(clk), .rst_n(rst_n), .s_valid(s_valid), .s_ready(s_ready),
        .s_data({
            header_unit_id,
            header_package_id,
            header_final_snapshot,
            header_region,
            header_region_bits,
            header_available_bits,
            header_format_id,
            header_decor,
            header_index_start,
            header_strategy,
            index_next_end,
            index_next_error
        }),
        .m_valid(index_valid), .m_ready(index_ready), .m_data({
            index_unit_id,
            index_package_id,
            index_final_snapshot,
            index_region,
            index_region_bits,
            index_available_bits,
            index_format_id,
            index_decor,
            index_field_start,
            index_strategy,
            index_end,
            index_error
        })
    );
    uddc_parse_stage #(.REGISTERED(OFFSET_REGISTERED), .DATA_WIDTH(OFFSET_BITS)) u_offsets (
        .clk(clk), .rst_n(rst_n), .s_valid(index_valid), .s_ready(index_ready),
        .s_data({
            index_unit_id,
            index_package_id,
            index_final_snapshot,
            index_region,
            index_region_bits,
            index_available_bits,
            index_format_id,
            index_decor,
            index_field_start,
            index_strategy,
            index_end,
            index_error || bad_index,
            offset_next_group_length
        }),
        .m_valid(offset_valid), .m_ready(offset_ready), .m_data({
            offset_unit_id,
            offset_package_id,
            offset_final_snapshot,
            offset_region,
            offset_region_bits,
            offset_available_bits,
            offset_format_id,
            offset_decor,
            offset_index_start,
            offset_strategy,
            offset_index_end,
            offset_error,
            offset_group_length
        })
    );
    uddc_parse_stage #(.REGISTERED(LAYOUT_REGISTERED), .DATA_WIDTH(LAYOUT_BITS)) u_layout (
        .clk(clk), .rst_n(rst_n), .s_valid(offset_valid), .s_ready(offset_ready),
        .s_data({
            offset_unit_id,
            offset_package_id,
            offset_final_snapshot,
            offset_region,
            offset_region_bits,
            offset_format_id,
            offset_decor,
            offset_index_start,
            offset_strategy,
            layout_next_anchor_start,
            layout_next_window_start,
            layout_next_size_bytes,
            layout_next_error
        }),
        .m_valid(layout_valid), .m_ready(layout_ready), .m_data({
            layout_unit_id,
            layout_package_id,
            layout_final_snapshot,
            layout_region,
            layout_region_bits,
            layout_format_id,
            layout_decor,
            layout_index_start,
            layout_strategy,
            layout_anchor_start,
            layout_window_start,
            layout_size_bytes,
            layout_error
        })
    );
    assign snapshot_tag = {layout_unit_id, layout_package_id};
    assign emit_result = (!parsed_error || layout_final_snapshot) && !result_sent[snapshot_tag];
    assign layout_ready = !emit_result || output_ready;
    assign snapshot_consumed = layout_valid && layout_ready;

    // Consuming the final snapshot clears suppression, even after early success.
    generate
        for (genvar tag = 0; tag < PACKAGE_TAGS; tag++) begin : package_tag
            always_ff @(posedge clk or negedge rst_n) begin
                if (!rst_n) result_sent[tag] <= 1'b0;
                else if (snapshot_consumed && snapshot_tag == (UNIT_ID_W+1)'(tag)) begin
                    if (layout_final_snapshot) result_sent[tag] <= 1'b0;
                    else if (emit_result) result_sent[tag] <= 1'b1;
                end
            end
        end
    endgenerate

    // Payload order (MSB to LSB) follows the named port concatenations.
    de_rs_reg #(.NORST(1), .PLD_W(UNIT_ID_W+1+4+1+512+7+1)) u_output_slice (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(layout_valid && emit_result), .ready_o(output_ready),
        .ready_i(m_ready), .valid_o(m_valid),
        .payload_i({layout_unit_id, layout_package_id, parsed_format_id, parsed_decor, parsed_samples, parsed_size_bytes, parsed_error}),
        .payload_o({m_unit_id, m_pkg_id, m_fmt, m_decor, m_samples, m_size_bytes, m_error})
    );
endmodule : uddc_channel_split
