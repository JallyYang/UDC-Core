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
        output logic [3:0][31:0] m_anchors,
        output logic [511:0] m_deltas,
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

    // Maximum active delta lanes per channel across the format tables.
    localparam logic [3:0][5:0] CHANNEL_MAX_DELTAS = {6'd15, 6'd15, 6'd31, 6'd63};
    localparam logic [31:0] METADATA_BITS = UNIT_ID_W+1+1+768+10+10+4+1;
    localparam logic [31:0] WIDTH_BITS = 4*63*6;
    localparam logic [31:0] INDEX_BITS = METADATA_BITS+WIDTH_BITS+7+1;
    localparam logic [31:0] PREFIX_BITS = 4*64*10;
    localparam logic [31:0] OFFSET_BITS = INDEX_BITS+PREFIX_BITS;
    localparam logic [31:0] LAYOUT_BITS = METADATA_BITS+WIDTH_BITS+4*8+4*10+4*63*10+7+1;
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
    logic [3:0][62:0][5:0] index_next_widths;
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
    logic [3:0][62:0][5:0] index_widths;
    logic [6:0] index_end;
    logic index_error;
    logic [3:0][63:0][9:0] offset_next_prefix_partial;
    logic [UNIT_ID_W-1:0] offset_unit_id;
    logic offset_package_id;
    logic offset_final_snapshot;
    logic [767:0] offset_region;
    logic [9:0] offset_region_bits;
    logic [9:0] offset_available_bits;
    logic [3:0] offset_format_id;
    logic offset_decor;
    logic [3:0][62:0][5:0] offset_widths;
    logic [6:0] offset_index_end;
    logic offset_error;
    logic [3:0][63:0][9:0] offset_prefix_partial;
    logic [3:0][7:0] layout_next_anchor_start;
    logic [3:0][9:0] layout_next_delta_start;
    logic [3:0][62:0][9:0] layout_next_delta_offset;
    logic [6:0] layout_next_size_bytes;
    logic layout_next_error;
    logic [UNIT_ID_W-1:0] layout_unit_id;
    logic layout_package_id;
    logic layout_final_snapshot;
    logic [767:0] layout_region;
    logic [9:0] layout_region_bits;
    logic [9:0] layout_available_bits;
    logic [3:0] layout_format_id;
    logic layout_decor;
    logic [3:0][62:0][5:0] layout_widths;
    logic [3:0][7:0] layout_anchor_start;
    logic [3:0][9:0] layout_delta_start;
    logic [3:0][62:0][9:0] layout_delta_offset;
    logic [6:0] layout_size_bytes;
    logic layout_error;
    logic [3:0] parsed_format_id;
    logic parsed_decor;
    logic [3:0][31:0] parsed_anchors;
    logic [511:0] parsed_deltas;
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
    logic [106:0] index_window;
    logic [3:0][6:0] index_lengths;
    logic [3:0][6:0] index_preceding;
    logic [3:0][62:0] invalid_indexes;
    logic [3:0][63:0][9:0] prefix_widths;
    logic [3:0][63:0][9:0] prefix_sums_1;
    logic [3:0][63:0][9:0] prefix_sums_2;
    logic [3:0][63:0][9:0] prefix_sums_8;
    logic [3:0][63:0][9:0] prefix_sums_16;
    logic [3:0][63:0][9:0] layout_prefix;
    logic [3:0][5:0] anchor_widths;
    logic [3:0][7:0] anchor_preceding;
    logic [7:0] anchors_end;
    logic [3:0][9:0] delta_lengths;
    logic [3:0][9:0] delta_preceding;
    logic [9:0] layout_used_bits;
    logic [191:0] layout_edge;
    logic [3:0][5:0] layout_sample_widths;
    logic [24:0][31:0] layout_words;
    logic [23:0][63:0] layout_word_pairs;
    logic [3:0][62:0][31:0] expanded_deltas;
    logic [15:0][511:0] format_deltas;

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
    assign index_window = s_pkg_id ? header_edge[191:85] : header_edge[106:0];
    assign index_preceding[0] = '0;
    assign index_preceding[1] = index_lengths[0];
    assign index_preceding[2] = index_lengths[0] + index_lengths[1];
    assign index_preceding[3] = index_preceding[2] + index_lengths[2];
    assign index_next_end = header_size_bits + index_preceding[2] +
        (index_lengths[2] + index_lengths[3]);
    assign index_next_error = header_error ||
        (!s_pkg_id && 10'(index_next_end) > header_available_bits) || (|invalid_indexes);

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : index_channel
            logic [5:0] sample_width;
            logic [6:0] sample_count;
            logic [2:0] index_width;
            logic [6:0] index_count;
            logic [6:0] start_from_edge;
            logic [6:0] index_start;
            logic [159:0] index_field;
            logic [4:0] terminal_index;
            logic [4:0] global_index;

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
            assign index_field = {64'b0, 96'(index_window >> index_start)};
            assign terminal_index = (5'b1 << index_width) - 5'd1;
            assign global_index = index_field[4:0] & terminal_index;

            for (genvar sample = 0; sample < 63; sample++) begin : delta_index
                if (sample < CHANNEL_MAX_DELTAS[channel]) begin : active_lane
                    localparam logic [5:0] PAIR = 6'(sample / 2);
                    logic applicable;
                    logic [4:0] pair_index;
                    logic [4:0] width_index;
                    logic [5:0] ordinary_width;
                    logic valid_width;

                    assign applicable = sample_count > 7'(sample + 1);
                    assign pair_index = index_width == 3'd3 ? {2'b0, index_field[PAIR*3 +: 3]} :
                        (index_width == 3'd4 ? {1'b0, index_field[PAIR*4 +: 4]} :
                         index_field[PAIR*5 +: 5]);
                    assign width_index = header_strategy[channel] ? pair_index : global_index;
                    assign ordinary_width = 6'(width_index) + 6'd1;
                    assign valid_width = width_index == 0 ||
                        (width_index < terminal_index && ordinary_width <= sample_width) ||
                        (width_index == terminal_index && sample_width > 6'(terminal_index));
                    assign invalid_indexes[channel][sample] = applicable && !valid_width;
                    assign index_next_widths[channel][sample] =
                        !applicable || !valid_width || width_index == 0 ? 6'd0 :
                        (width_index == terminal_index ? sample_width : ordinary_width);
                end else begin : unused_lane
                    assign invalid_indexes[channel][sample] = 1'b0;
                    assign index_next_widths[channel][sample] = '0;
                end
            end
        end
    endgenerate

    // All channels and sample positions within a level are independent.
    // The last three levels read the selected OFFSET boundary.
    generate
        for (genvar channel = 0; channel < 4; channel++) begin : prefix_channel
            for (genvar sample = 0; sample < 64; sample++) begin : prefix_sample
                if (sample < 63) begin : width_input
                    assign prefix_widths[channel][sample] = 10'(index_widths[channel][sample]);
                end else begin : zero_input
                    assign prefix_widths[channel][sample] = '0;
                end

                if (sample >= 1) begin : distance_1
                    assign prefix_sums_1[channel][sample] =
                        prefix_widths[channel][sample] + prefix_widths[channel][sample-1];
                end else begin : pass_1
                    assign prefix_sums_1[channel][sample] = prefix_widths[channel][sample];
                end
                if (sample >= 2) begin : distance_2
                    assign prefix_sums_2[channel][sample] =
                        prefix_sums_1[channel][sample] + prefix_sums_1[channel][sample-2];
                end else begin : pass_2
                    assign prefix_sums_2[channel][sample] = prefix_sums_1[channel][sample];
                end
                if (sample >= 4) begin : distance_4
                    assign offset_next_prefix_partial[channel][sample] =
                        prefix_sums_2[channel][sample] + prefix_sums_2[channel][sample-4];
                end else begin : pass_4
                    assign offset_next_prefix_partial[channel][sample] = prefix_sums_2[channel][sample];
                end

                if (sample >= 8) begin : distance_8
                    assign prefix_sums_8[channel][sample] =
                        offset_prefix_partial[channel][sample] + offset_prefix_partial[channel][sample-8];
                end else begin : pass_8
                    assign prefix_sums_8[channel][sample] = offset_prefix_partial[channel][sample];
                end
                if (sample >= 16) begin : distance_16
                    assign prefix_sums_16[channel][sample] =
                        prefix_sums_8[channel][sample] + prefix_sums_8[channel][sample-16];
                end else begin : pass_16
                    assign prefix_sums_16[channel][sample] = prefix_sums_8[channel][sample];
                end
                if (sample >= 32) begin : distance_32
                    assign layout_prefix[channel][sample] =
                        prefix_sums_16[channel][sample] + prefix_sums_16[channel][sample-32];
                end else begin : pass_32
                    assign layout_prefix[channel][sample] = prefix_sums_16[channel][sample];
                end
            end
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
    assign delta_preceding[0] = '0;
    assign delta_preceding[1] = delta_lengths[0];
    assign delta_preceding[2] = delta_lengths[0] + delta_lengths[1];
    assign delta_preceding[3] = delta_preceding[2] + delta_lengths[2];
    assign layout_used_bits = 10'(anchors_end) + delta_preceding[2] +
        (delta_lengths[2] + delta_lengths[3]);
    // The fields are contiguous. For pkg1 the header already required the
    // complete region, so the total length also checks the low boundary.
    assign layout_next_error = offset_error || layout_used_bits == 0 ||
        layout_used_bits > offset_region_bits || layout_used_bits > offset_available_bits;
    assign layout_next_size_bytes = 7'((layout_used_bits + 10'd7) >> 3);

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : layout_channel
            logic [7:0] anchor_start_from_edge;
            logic [7:0] anchor_end_from_edge;
            logic [9:0] delta_start_from_edge;
            logic [9:0] delta_end_from_edge;

            assign delta_lengths[channel] = anchor_widths[channel] == 0 ? 10'd0 :
                layout_prefix[channel][63];
            assign anchor_start_from_edge = 8'(offset_index_end) + anchor_preceding[channel];
            assign anchor_end_from_edge = anchor_start_from_edge + 8'(anchor_widths[channel]);
            assign delta_start_from_edge = 10'(anchors_end) + delta_preceding[channel];
            assign delta_end_from_edge = delta_start_from_edge + delta_lengths[channel];

            assign layout_next_anchor_start[channel] = anchor_widths[channel] == 0 ? 8'd0 :
                (offset_package_id ? 8'd192-anchor_end_from_edge : anchor_start_from_edge);
            assign layout_next_delta_start[channel] = anchor_widths[channel] == 0 ? 10'd0 :
                (offset_package_id ? offset_region_bits-delta_end_from_edge : delta_start_from_edge);
            assign layout_next_delta_offset[channel][0] = '0;
            for (genvar sample = 1; sample < 63; sample++) begin : delta_offset
                assign layout_next_delta_offset[channel][sample] = anchor_widths[channel] == 0 ?
                    10'd0 : layout_prefix[channel][sample-1];
            end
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
    assign layout_words = {32'b0, layout_region};
    generate
        for (genvar word_index = 0; word_index < 24; word_index++) begin : adjacent_words
            assign layout_word_pairs[word_index] = {layout_words[word_index+1], layout_words[word_index]};
        end
    endgenerate

    generate
        for (genvar channel = 0; channel < 4; channel++) begin : extract_channel
            logic [31:0] anchor;
            logic [31:0] anchor_mask;

            assign anchor = 32'(layout_edge >> layout_anchor_start[channel]);
            assign anchor_mask = 32'hffff_ffff >> (6'd32-layout_sample_widths[channel]);
            assign parsed_anchors[channel] = parsed_error ? 32'd0 : anchor & anchor_mask;

            for (genvar sample = 0; sample < 63; sample++) begin : delta_sample
                if (sample < CHANNEL_MAX_DELTAS[channel]) begin : active_lane
                    logic [5:0] width;
                    logic [9:0] position;
                    logic [63:0] word_pair;
                    logic [31:0] aligned;
                    logic [5:0] sign_shift;

                    assign width = layout_widths[channel][sample];
                    assign position = layout_delta_start[channel] + layout_delta_offset[channel][sample];
                    assign word_pair = layout_word_pairs[position[9:5]];
                    assign aligned = 32'(word_pair >> position[4:0]);
                    // The left shift discards bits above the encoded width. The
                    // arithmetic right shift sign-extends the remaining field.
                    assign sign_shift = 6'd32 - width;
                    assign expanded_deltas[channel][sample] = width == 0 ? 32'd0 :
                        $unsigned($signed(aligned << sign_shift) >>> sign_shift);
                end else begin : unused_lane
                    assign expanded_deltas[channel][sample] = '0;
                end
            end
        end
    endgenerate

    // Wire each format's output planes at elaboration. Slot zero of each
    // plane is reserved for the separate anchor; the remaining slots get
    // the low SAMPLE_WIDTH bits of each sign-extended delta.
    generate
        for (genvar format_id = 0; format_id < 16; format_id++) begin : pack_format
            localparam logic [3:0][5:0] SAMPLE_WIDTHS = FORMAT_WIDTHS[format_id];
            localparam logic [3:0][6:0] SAMPLE_COUNTS = FORMAT_SAMPLE_COUNTS[format_id];
            localparam logic [10:0] PLANE0_BITS = 11'(SAMPLE_WIDTHS[0]) * 11'(SAMPLE_COUNTS[0]);
            localparam logic [10:0] PLANE1_BITS = 11'(SAMPLE_WIDTHS[1]) * 11'(SAMPLE_COUNTS[1]);
            localparam logic [10:0] PLANE2_BITS = 11'(SAMPLE_WIDTHS[2]) * 11'(SAMPLE_COUNTS[2]);
            localparam logic [10:0] PLANE3_BITS = 11'(SAMPLE_WIDTHS[3]) * 11'(SAMPLE_COUNTS[3]);
            localparam logic [3:0][10:0] PLANE_BASES =
                {PLANE0_BITS+PLANE1_BITS+PLANE2_BITS, PLANE0_BITS+PLANE1_BITS, PLANE0_BITS, 11'd0};
            localparam logic [10:0] FORMAT_BITS = PLANE0_BITS+PLANE1_BITS+PLANE2_BITS+PLANE3_BITS;

            for (genvar channel = 0; channel < 4; channel++) begin : output_plane
                if (SAMPLE_COUNTS[channel] != 0) begin : active_plane
                    localparam logic [5:0] SAMPLE_WIDTH = SAMPLE_WIDTHS[channel];

                    assign format_deltas[format_id][9'(PLANE_BASES[channel]) +: SAMPLE_WIDTH] = '0;
                    for (genvar sample = 1; sample < SAMPLE_COUNTS[channel]; sample++) begin : output_sample
                        localparam logic [8:0] POSITION = 9'(PLANE_BASES[channel]) + 9'(sample)*9'(SAMPLE_WIDTH);

                        assign format_deltas[format_id][POSITION +: SAMPLE_WIDTH] =
                            expanded_deltas[channel][sample-1][SAMPLE_WIDTH-1:0];
                    end
                end
            end
            if (FORMAT_BITS < 11'd512) begin : unused_bits
                assign format_deltas[format_id][511:9'(FORMAT_BITS)] = '0;
            end
        end
    endgenerate

    assign parsed_error = layout_error;
    assign parsed_format_id = parsed_error ? 4'd0 : layout_format_id;
    assign parsed_decor = !parsed_error && layout_decor;
    assign parsed_size_bytes = parsed_error ? 7'd0 : layout_size_bytes;
    assign parsed_deltas = parsed_error ? 512'd0 : format_deltas[layout_format_id];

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
            index_next_widths,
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
            index_widths,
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
            index_widths,
            index_end,
            index_error,
            offset_next_prefix_partial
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
            offset_widths,
            offset_index_end,
            offset_error,
            offset_prefix_partial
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
            offset_available_bits,
            offset_format_id,
            offset_decor,
            offset_widths,
            layout_next_anchor_start,
            layout_next_delta_start,
            layout_next_delta_offset,
            layout_next_size_bytes,
            layout_next_error
        }),
        .m_valid(layout_valid), .m_ready(layout_ready), .m_data({
            layout_unit_id,
            layout_package_id,
            layout_final_snapshot,
            layout_region,
            layout_region_bits,
            layout_available_bits,
            layout_format_id,
            layout_decor,
            layout_widths,
            layout_anchor_start,
            layout_delta_start,
            layout_delta_offset,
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
    de_rs_reg #(.NORST(1), .PLD_W(UNIT_ID_W+1+4+1+128+512+7+1)) u_output_slice (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(layout_valid && emit_result), .ready_o(output_ready),
        .ready_i(m_ready), .valid_o(m_valid),
        .payload_i({layout_unit_id, layout_package_id, parsed_format_id, parsed_decor, parsed_anchors, parsed_deltas, parsed_size_bytes, parsed_error}),
        .payload_o({m_unit_id, m_pkg_id, m_fmt, m_decor, m_anchors, m_deltas, m_size_bytes, m_error})
    );
endmodule : uddc_channel_split
