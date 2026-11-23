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
        parameter bit OFFSET_REGISTERED = `UDDC_PARSE_OFFSET_REG,
        parameter bit INDEX_REGISTERED = `UDDC_PARSE_INDEX_REG,
        parameter bit LAYOUT_REGISTERED = `UDDC_PARSE_LAYOUT_REG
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

    function automatic logic [2:0] channels(input logic [3:0] f);
        case (f)
            1, 2, 3: begin
                return 1;
            end
            6, 7, 8, 12: begin
                return 2;
            end
            9, 13, 14: begin
                return 3;
            end
            4, 5, 10, 11: begin
                return 4;
            end
            default: begin
                return 0;
            end
        endcase
    endfunction

    function automatic logic [5:0] width_of(
        input logic [3:0] f,
        input logic [2:0] c
    );
        if (c >= channels(f)) begin
            return 0;
        end
        case (f)
            1, 6, 10: begin
                return 8;
            end
            2, 4, 7: begin
                return 16;
            end
            3, 5, 12, 14: begin
                return 32;
            end
            8: begin
                return c == 0 ? 24 : 8;
            end
            9: begin
                return c == 2 ? 10 : 11;
            end
            11: begin
                return c == 3 ? 2 : 10;
            end
            13: begin
                case (c)
                    0: begin
                        return 32;
                    end
                    1: begin
                        return 8;
                    end
                    default: begin
                        return 24;
                    end
                endcase
            end
            default: begin
                return 0;
            end
        endcase
    endfunction

    function automatic logic [6:0] samples(
        input logic [3:0] f,
        input logic [2:0] c
    );
        if (c >= channels(f)) begin
            return 0;
        end
        case (f)
            1: begin
                return 64;
            end
            2, 6: begin
                return 32;
            end
            3, 7, 8, 9, 10, 11: begin
                return 16;
            end
            4, 12, 13: begin
                return 8;
            end
            5: begin
                return 4;
            end
            14: begin
                return c == 0 ? 6 : 5;
            end
            default: begin
                return 0;
            end
        endcase
    endfunction

    function automatic bit can_decor(input logic [3:0] f);
        return f == 4 || f == 5 || f == 9 || f == 10 || f == 11;
    endfunction

    function automatic logic [8:0] plane_base(
        input logic [3:0] f,
        input logic [2:0] c
    );
        logic [8:0] v;
        v = 0;
        for (logic [2:0] j = 0; j < 4; j++) begin
            if (j < c) begin
                v += 9'(width_of(f, j)) * 9'(samples(f, j));
            end
        end
        return v;
    endfunction

    function automatic logic [2:0] index_bits(input logic [5:0] w);
        return w == 32 ? 5 : (w >= 16 ? 4 : 3);
    endfunction

    function automatic logic signed [6:0] decode_width(
        input logic [4:0] ix,
        input logic [5:0] w
    );
        logic [2:0] ib;
        logic [4:0] terminal;
        logic signed [6:0] dw;
        ib = index_bits(w);
        terminal = (5'b1 << ib) - 5'd1;
        dw = -7'sd1;
        if (ix == 0) begin
            dw = 0;
        end
        else begin
            if (ix > 0 && ix < terminal) begin
                dw = $signed({2'b0,ix}) + 7'sd1;
            end
            else begin
                if (ix == terminal && w > 6'(terminal)) begin
                    dw = $signed({1'b0,w});
                end
            end
        end
        if (dw > $signed({1'b0,w})) begin
            dw = -7'sd1;
        end
        return dw;
    endfunction

    function automatic logic [31:0] mask_w(input logic [5:0] w);
        return w == 32 ? 32'hffffffff : ((32'h1 << w) - 1);
    endfunction

    function automatic logic [511:0] set_sample(
        input logic [511:0] v,
        input logic [8:0] pos,
        input logic [5:0] w,
        input logic [31:0] x
    );
        logic [511:0] result;
        logic [9:0] bit_position;
        result = v;
        // Only the low w bits are stored: modulo 2**w wrap is intentional.
        for (logic [5:0] b = 0; b < 6'd32; b++) begin
            bit_position = 10'(pos) + 10'(b);
            if (b < w && bit_position < 10'd512)
                result[bit_position[8:0]] = x[b[4:0]];
        end
        return result;
    endfunction

    function automatic logic [7:0] occupied_bytes(input logic [3:0] cbmd);
        case (cbmd)
            1: begin
                return 32;
            end
            2, 3, 4: begin
                return 64;
            end
            5: begin
                return 96;
            end
            0: begin
                return 128;
            end
            default: begin
                return 0;
            end
        endcase
    endfunction

    // The longest header plus indexes is 107 bits (four 8- or 10-bit
    // channels). The longest header plus indexes plus anchors is 179 bits
    // (four 32-bit channels). Both are contained in the outer 192 bits.
    function automatic logic [191:0] package_edge(
        input logic [767:0] region,
        input logic [9:0] region_bits,
        input logic reverse
    );
        if (!reverse) return region[191:0];
        case (region_bits)
            10'd256: return region[255:64];
            10'd512: return region[511:320];
            default: return region[767:576];
        endcase
    endfunction

    // Select two adjacent words with the coarse address, then use only
    // the five low address bits to align a field of up to 32 bits.
    function automatic logic [31:0] read_delta(
        input logic [767:0] region,
        input logic [9:0] position
    );
        logic [24:0][31:0] words;
        logic [23:0][63:0] pairs;
        logic [63:0] word_pair;
        words = {32'b0,region};
        for (logic [4:0] word_index = 0; word_index < 5'd24; word_index++)
            pairs[word_index] = {words[word_index+5'd1],words[word_index]};
        word_pair = pairs[position[9:5]];
        return 32'(word_pair >> position[4:0]);
    endfunction

    localparam logic [31:0] METADATA_BITS = UNIT_ID_W+1+1+768+10+10+4+1;
    localparam logic [31:0] HEADER_BITS = METADATA_BITS+7+4+1;
    localparam logic [31:0] WIDTH_BITS = 4*63*6;
    localparam logic [31:0] INDEX_RESULT_BITS = WIDTH_BITS+7+1;
    localparam logic [31:0] INDEX_BITS = METADATA_BITS+INDEX_RESULT_BITS;
    localparam logic [31:0] PREFIX_BITS = 4*64*10;
    localparam logic [31:0] OFFSET_BITS = INDEX_BITS+PREFIX_BITS;
    localparam logic [31:0] LAYOUT_RESULT_BITS = 4*8+4*10+4*63*10+7+1;
    localparam logic [31:0] LAYOUT_BITS = METADATA_BITS+WIDTH_BITS+LAYOUT_RESULT_BITS;
    localparam logic [31:0] PARSED_BITS = 4+1+128+512+7+1;

    function automatic logic [HEADER_BITS-1:0] parse_header();
        logic [UNIT_ID_W-1:0] result_unit_id;
        logic result_package_id;
        logic result_final_snapshot;
        logic [767:0] result_region;
        logic [9:0] result_region_bits;
        logic [9:0] result_available_bits;
        logic [6:0] result_header_bits;
        logic [3:0] result_format_id;
        logic result_decor;
        logic [3:0] result_strategy;
        logic result_error;
        logic [191:0] edge_data;
        logic [2:0] channel_count;
        logic [6:0] header_length;

        result_unit_id = s_unit_id;
        result_package_id = s_pkg_id;
        result_final_snapshot = s_final;
        result_region = s_region;
        result_region_bits = 10'(occupied_bytes(s_cbmd)) << 3;
        result_available_bits = {s_available_bytes,3'b0};
        if (result_available_bits > result_region_bits)
            result_available_bits = result_region_bits;

        edge_data = package_edge(s_region,result_region_bits,s_pkg_id);
        result_format_id = s_pkg_id ? edge_data[189:186] : edge_data[5:2];
        result_decor = (s_pkg_id ? edge_data[185] : edge_data[6]) && can_decor(result_format_id);
        result_strategy = s_pkg_id ? {edge_data[181],edge_data[182],edge_data[183],edge_data[184]} : edge_data[10:7];
        channel_count = channels(result_format_id);
        header_length = 7'd7 + 7'(channel_count);
        result_header_bits = header_length;
        result_error = s_cbmd < 4'd1 || s_cbmd > 4'd5 || channel_count == 0 ||
            (s_pkg_id ? edge_data[191:190] != 2'b0 : edge_data[1:0] != 2'b0) ||
            (s_pkg_id ? result_available_bits < result_region_bits :
                result_available_bits < 10'(header_length));
        return {
            result_unit_id,
            result_package_id,
            result_final_snapshot,
            result_region,
            result_region_bits,
            result_available_bits,
            result_header_bits,
            result_format_id,
            result_decor,
            result_strategy,
            result_error
        };
    endfunction

    function automatic logic [INDEX_RESULT_BITS-1:0] parse_indexes(
        input logic header_package_id,
        input logic [767:0] header_region,
        input logic [9:0] header_region_bits,
        input logic [9:0] header_available_bits,
        input logic [6:0] header_size_bits,
        input logic [3:0] header_format_id,
        input logic [3:0] header_strategy,
        input logic header_error
    );
        logic [3:0][62:0][5:0] result_widths;
        logic [3:0][6:0] lengths;
        logic [3:0][6:0] preceding;
        logic [191:0] edge_data;
        logic [106:0] index_window;
        logic [95:0] field_value;
        logic [6:0] total_length;
        logic [6:0] start_bit;
        logic [6:0] result_index_end;
        logic [2:0] index_width;
        logic [6:0] index_count;
        logic [159:0] index_fields;
        logic [4:0] index_value;
        logic signed [6:0] delta_width;
        logic bad;

        result_widths = '0;
        lengths = '0;
        edge_data = package_edge(header_region,header_region_bits,header_package_id);
        index_window = header_package_id ? edge_data[191:85] : edge_data[106:0];
        for (logic [2:0] channel = 0; channel < 3'd4; channel++) begin
            if (channel < channels(header_format_id)) begin
                index_width = index_bits(width_of(header_format_id,channel));
                index_count = header_strategy[channel[1:0]] ? samples(header_format_id,channel) >> 1 : 7'd1;
                lengths[channel] = index_count * 7'(index_width);
            end
        end
        preceding[0] = '0;
        preceding[1] = lengths[0];
        preceding[2] = lengths[0] + lengths[1];
        preceding[3] = preceding[2] + lengths[2];
        total_length = (lengths[0] + lengths[1]) + (lengths[2] + lengths[3]);
        result_index_end = header_size_bits+total_length;
        bad = header_error || (!header_package_id && 10'(result_index_end) > header_available_bits);

        for (logic [2:0] channel = 0; channel < 3'd4; channel++) begin
            if (channel < channels(header_format_id)) begin
                start_bit = header_size_bits + preceding[channel];
                if (header_package_id) start_bit = 7'd107-start_bit-lengths[channel];
                field_value = 96'(index_window >> start_bit);
                index_fields = {64'b0,field_value};
                index_width = index_bits(width_of(header_format_id,channel));
                for (logic [5:0] sample_index = 0; sample_index < 6'd63; sample_index++) begin
                    if (7'(sample_index) < samples(header_format_id,channel)-7'd1) begin
                        if (!header_strategy[channel[1:0]])
                            index_value = field_value[4:0] & (5'h1f >> (3'd5-index_width));
                        else begin
                            case (index_width)
                                3'd3: index_value = {2'b0,index_fields[8'(sample_index >> 1)*8'd3 +: 3]};
                                3'd4: index_value = {1'b0,index_fields[8'(sample_index >> 1)*8'd4 +: 4]};
                                default: index_value = index_fields[8'(sample_index >> 1)*8'd5 +: 5];
                            endcase
                        end
                        delta_width = decode_width(index_value,width_of(header_format_id,channel));
                        if (delta_width < 0) bad = 1'b1;
                        else result_widths[channel][sample_index] = 6'(delta_width);
                    end
                end
            end
        end
        return {result_widths,result_index_end,bad};
    endfunction

    function automatic logic [3:0][63:0][9:0] calculate_partial_offsets(
        input logic [3:0][62:0][5:0] widths
    );
        logic [9:0] prefix [0:3][0:3][0:63];
        logic [3:0][63:0][9:0] result;
        for (logic [2:0] channel = 0; channel < 4; channel++) begin
            for (logic [6:0] sample_index = 0; sample_index < 64; sample_index++) begin
                prefix[0][channel[1:0]][sample_index[5:0]] = '0;
                if (sample_index < 63)
                    prefix[0][channel[1:0]][sample_index[5:0]] = 10'(widths[channel][sample_index]);
            end
        end
        // Distances 1, 2 and 4 form the first three combinational levels.
        for (logic [1:0] level = 0; level < 3; level++) begin
            for (logic [2:0] channel = 0; channel < 4; channel++) begin
                for (logic [6:0] sample_index = 0; sample_index < 64; sample_index++) begin
                    prefix[level+2'd1][channel[1:0]][sample_index[5:0]] = prefix[level][channel[1:0]][sample_index[5:0]];
                    if (sample_index >= (7'd1 << level))
                        prefix[level+2'd1][channel[1:0]][sample_index[5:0]] = prefix[level][channel[1:0]][sample_index[5:0]] +
                            prefix[level][channel[1:0]][6'(sample_index-(7'd1 << level))];
                end
            end
        end
        for (logic [2:0] channel = 0; channel < 4; channel++) begin
            for (logic [6:0] sample_index = 0; sample_index < 64; sample_index++)
                result[channel][sample_index] = prefix[3][channel[1:0]][sample_index[5:0]];
        end
        return result;
    endfunction

    function automatic logic [LAYOUT_RESULT_BITS-1:0] calculate_layout(
        input logic [3:0][63:0][9:0] arg_prefix_partial,
        input logic [3:0] arg_format_id,
        input logic arg_package_id,
        input logic [9:0] arg_region_bits,
        input logic [9:0] arg_available_bits,
        input logic [6:0] arg_index_end,
        input logic arg_error
    );
        logic [3:0][7:0] result_anchor_start;
        logic [3:0][9:0] result_delta_start;
        logic [3:0][62:0][9:0] result_delta_offset;
        logic [6:0] result_size_bytes;
        logic result_error;
        logic [9:0] prefix [0:3][0:3][0:63];
        logic [3:0][5:0] anchor_width;
        logic [3:0][7:0] anchor_preceding;
        logic [3:0][9:0] delta_length;
        logic [3:0][9:0] delta_preceding;
        logic [7:0] index_end;
        logic [7:0] anchors_end;
        logic [7:0] anchor_end;
        logic [9:0] delta_end;
        logic [9:0] used_bits;

        result_anchor_start = '0;
        result_delta_start = '0;
        result_delta_offset = '0;
        anchor_width = '0;
        delta_length = '0;
        index_end = 8'(arg_index_end);

        for (logic [2:0] channel = 0; channel < 4; channel++) begin
            for (logic [6:0] sample_index = 0; sample_index < 64; sample_index++)
                prefix[0][channel[1:0]][sample_index[5:0]] = arg_prefix_partial[channel][sample_index];
        end
        // Complete the remaining distances 8, 16 and 32 after OFFSET_REG.
        for (logic [1:0] level = 0; level < 3; level++) begin
            for (logic [2:0] channel = 0; channel < 4; channel++) begin
                for (logic [6:0] sample_index = 0; sample_index < 64; sample_index++) begin
                    prefix[level+2'd1][channel[1:0]][sample_index[5:0]] = prefix[level][channel[1:0]][sample_index[5:0]];
                    if (sample_index >= (7'd8 << level))
                        prefix[level+2'd1][channel[1:0]][sample_index[5:0]] = prefix[level][channel[1:0]][sample_index[5:0]] +
                            prefix[level][channel[1:0]][6'(sample_index-(7'd8 << level))];
                end
            end
        end
        for (logic [2:0] channel = 0; channel < 3'd4; channel++) begin
            if (channel < channels(arg_format_id)) begin
                anchor_width[channel] = width_of(arg_format_id,channel);
                delta_length[channel] = prefix[3][channel[1:0]][63];
            end
        end
        anchor_preceding[0] = '0;
        anchor_preceding[1] = 8'(anchor_width[0]);
        anchor_preceding[2] = 8'(anchor_width[0]) + 8'(anchor_width[1]);
        anchor_preceding[3] = anchor_preceding[2] + 8'(anchor_width[2]);
        anchors_end = index_end + anchor_preceding[3] + 8'(anchor_width[3]);

        delta_preceding[0] = '0;
        delta_preceding[1] = delta_length[0];
        delta_preceding[2] = delta_length[0] + delta_length[1];
        delta_preceding[3] = delta_preceding[2] + delta_length[2];
        used_bits = 10'(anchors_end) + delta_preceding[2] + (delta_length[2] + delta_length[3]);

        for (logic [2:0] channel = 0; channel < 3'd4; channel++) begin
            if (channel < channels(arg_format_id)) begin
                anchor_end = index_end + anchor_preceding[channel] + 8'(anchor_width[channel]);
                result_anchor_start[channel] = arg_package_id ? 8'd192-anchor_end :
                    index_end+anchor_preceding[channel];
                delta_end = 10'(anchors_end) + delta_preceding[channel] + delta_length[channel];
                result_delta_start[channel] = arg_package_id ? arg_region_bits-delta_end :
                    10'(anchors_end)+delta_preceding[channel];
                for (logic [5:0] sample_index = 1; sample_index < 6'd63; sample_index++)
                    result_delta_offset[channel][sample_index] = prefix[3][channel[1:0]][sample_index-6'd1];
            end
        end
        // All fields are contiguous. For pkg1, header parsing already
        // required the full region; the total length checks the low end.
        result_error = arg_error || used_bits == 0 ||
            used_bits > arg_region_bits || used_bits > arg_available_bits;
        result_size_bytes = 7'((used_bits+10'd7) >> 3);
        return {result_anchor_start,result_delta_start,result_delta_offset,result_size_bytes,result_error};
    endfunction

    function automatic logic [PARSED_BITS-1:0] extract_samples(
        input logic [767:0] arg_region,
        input logic [9:0] arg_region_bits,
        input logic arg_package_id,
        input logic [3:0] arg_format_id,
        input logic arg_decor,
        input logic [3:0][62:0][5:0] arg_widths,
        input logic [3:0][7:0] arg_anchor_start,
        input logic [3:0][9:0] arg_delta_start,
        input logic [3:0][62:0][9:0] arg_delta_offset,
        input logic [6:0] arg_size_bytes,
        input logic arg_error
    );
        logic [3:0] result_format_id;
        logic result_decor;
        logic [3:0][31:0] result_anchors;
        logic [511:0] result_deltas;
        logic [6:0] result_size_bytes;
        logic result_error;
        logic [31:0] value;
        logic [5:0] width;
        logic [5:0] delta_width;
        logic [9:0] position;
        logic [8:0] plane_start;
        logic [191:0] edge_data;
        result_format_id = '0;
        result_decor = '0;
        result_anchors = '0;
        result_deltas = '0;
        result_size_bytes = '0;
        result_error = '0;
        result_error = arg_error;
        edge_data = package_edge(arg_region,arg_region_bits,arg_package_id);
        if (!arg_error) begin
            result_format_id = arg_format_id;
            result_decor = arg_decor;
            result_size_bytes = arg_size_bytes;
            for (logic [2:0] channel = 0; channel < 4; channel++) begin
                if (channel < channels(result_format_id)) begin
                    width = width_of(result_format_id,channel);
                    plane_start = plane_base(result_format_id,channel);
                    result_anchors[channel] = 32'(edge_data >> arg_anchor_start[channel]) & mask_w(width);
                    for (logic [5:0] sample_index = 0; sample_index < 6'd63; sample_index++) begin
                        if (7'(sample_index) < samples(result_format_id,channel)-7'd1) begin
                            delta_width = arg_widths[channel][sample_index];
                            position = arg_delta_start[channel] + arg_delta_offset[channel][sample_index];
                            value = '0;
                            if (delta_width > 0) begin
                                value = read_delta(arg_region,position) & mask_w(delta_width);
                                value = $unsigned($signed(value << (6'd32-delta_width)) >>> (6'd32-delta_width));
                            end
                            result_deltas = set_sample(result_deltas,plane_start+(9'(sample_index)+9'd1)*9'(width),width,value);
                        end
                    end
                end
            end
        end
        return {result_format_id,result_decor,result_anchors,result_deltas,result_size_bytes,result_error};
    endfunction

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
    localparam logic [31:0] PACKAGE_TAGS = 2 * (2**UNIT_ID_W);
    logic [PACKAGE_TAGS-1:0] result_sent;
    logic [UNIT_ID_W:0] snapshot_tag;

    // Function return orders match the named concatenations below.
    assign {
        header_unit_id,
        header_package_id,
        header_final_snapshot,
        header_region,
        header_region_bits,
        header_available_bits,
        header_size_bits,
        header_format_id,
        header_decor,
        header_strategy,
        header_error
    } = parse_header();
    assign {index_next_widths,index_next_end,index_next_error} =
        parse_indexes(header_package_id,header_region,header_region_bits,header_available_bits,header_size_bits,header_format_id,header_strategy,header_error);
    assign offset_next_prefix_partial = calculate_partial_offsets(index_widths);
    assign {
        layout_next_anchor_start,
        layout_next_delta_start,
        layout_next_delta_offset,
        layout_next_size_bytes,
        layout_next_error
    } =
        calculate_layout(offset_prefix_partial,offset_format_id,offset_package_id,offset_region_bits,offset_available_bits,offset_index_end,offset_error);
    assign {parsed_format_id,parsed_decor,parsed_anchors,parsed_deltas,parsed_size_bytes,parsed_error} =
        extract_samples(layout_region,layout_region_bits,layout_package_id,layout_format_id,layout_decor,layout_widths,layout_anchor_start,layout_delta_start,layout_delta_offset,layout_size_bytes,layout_error);
    // Header parsing shares the index stage. The moved register now divides
    // the six offset-prefix levels into two groups of three.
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
    for (genvar tag = 0; tag < PACKAGE_TAGS; tag++) begin : package_tag
        always_ff @(posedge clk or negedge rst_n) begin
            if (!rst_n) result_sent[tag] <= 1'b0;
            else if (snapshot_consumed && snapshot_tag == (UNIT_ID_W+1)'(tag)) begin
                if (layout_final_snapshot) result_sent[tag] <= 1'b0;
                else if (emit_result) result_sent[tag] <= 1'b1;
            end
        end
    end

    // Payload order (MSB to LSB) follows the named port concatenations.
    de_rs_reg #(.NORST(1), .PLD_W(UNIT_ID_W+1+4+1+128+512+7+1)) u_output_slice (
        .aclk_i(clk), .aresetn_i(rst_n),
        .valid_i(layout_valid && emit_result), .ready_o(output_ready),
        .ready_i(m_ready), .valid_o(m_valid),
        .payload_i({layout_unit_id, layout_package_id, parsed_format_id, parsed_decor, parsed_anchors, parsed_deltas, parsed_size_bytes, parsed_error}),
        .payload_o({m_unit_id, m_pkg_id, m_fmt, m_decor, m_anchors, m_deltas, m_size_bytes, m_error})
    );
endmodule : uddc_channel_split
