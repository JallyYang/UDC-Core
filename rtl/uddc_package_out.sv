module uddc_package_out
    #(
        parameter logic [31:0] UNIT_ID_W = 4,
        parameter logic [31:0] UNIT_SLOTS = 8
    )
    (
        input logic clk,
        input logic rst_n,
        input logic ctx_valid,
        output logic ctx_ready,
        input logic [UNIT_ID_W - 1:0] ctx_unit_id,
        input logic [3:0] ctx_cbmd,
        input logic [1023:0] ctx_raw,
        input logic pkg_valid,
        output logic pkg_ready,
        input logic [UNIT_ID_W - 1:0] pkg_unit_id,
        input logic pkg_pkg_id,
        input logic [3:0] pkg_fmt,
        input logic [511:0] pkg_raw,
        input logic [6:0] pkg_size_bytes,
        input logic pkg_error,
        input logic clear_valid,
        output logic clear_ready,
        input logic [UNIT_ID_W - 1:0] clear_unit_id,
        input logic [1023:0] clear_raw,
        output logic m_valid,
        input logic m_ready,
        output logic [255:0] m_data,
        output logic m_sop,
        output logic m_last,
        output logic m_error,
        output logic retire_valid,
        output logic [UNIT_ID_W - 1:0] retire_unit_id
    );

    logic [UNIT_SLOTS - 1:0] live;
    logic [UNIT_SLOTS - 1:0] clear_done;
    logic [1:0] done[0:UNIT_SLOTS - 1];
    logic [1:0] errors[0:UNIT_SLOTS - 1];
    logic [1023:0] raw_mem[0:UNIT_SLOTS - 1];
    logic [3:0] mode_mem[0:UNIT_SLOTS - 1];
    logic [3:0] fmt0[0:UNIT_SLOTS - 1];
    logic [3:0] fmt1[0:UNIT_SLOTS - 1];
    logic [6:0] size0[0:UNIT_SLOTS - 1];
    logic [6:0] size1[0:UNIT_SLOTS - 1];
    logic [UNIT_ID_W - 1:0] order_mem[0:UNIT_SLOTS - 1];
    localparam logic [31:0] SLOT_W = UNIT_SLOTS > 1 ? $clog2(UNIT_SLOTS) : 1;
    localparam logic [SLOT_W-1:0] LAST_SLOT = SLOT_W'(UNIT_SLOTS - 1);
    logic [SLOT_W-1:0] head;
    logic [SLOT_W-1:0] tail;
    localparam logic [31:0] COUNT_W = $clog2(UNIT_SLOTS + 1);
    logic [COUNT_W-1:0] count;
    localparam logic [31:0] STREAM_DATA_BITS = 256;
    localparam logic [31:0] STREAM_BYTES = STREAM_DATA_BITS / 8;
    localparam logic [31:0] UNIT_BEATS = 1024 / STREAM_DATA_BITS;
    localparam logic [31:0] BEAT_WIDTH = $clog2(UNIT_BEATS);
    localparam logic [BEAT_WIDTH - 1:0] LAST_UNIT_BEAT = BEAT_WIDTH'(UNIT_BEATS - 1);
    logic [BEAT_WIDTH - 1:0] beat;
    logic [UNIT_ID_W - 1:0] head_id;
    logic available;
    logic unit_error;
    logic push;
    logic pop;

    localparam logic [31:0] ID_COMPARE_W = UNIT_ID_W > 32 ? UNIT_ID_W : 32;
    logic [SLOT_W-1:0] head_slot;
    assign head_slot = SLOT_W'(head_id);
    logic [SLOT_W-1:0] ctx_slot;
    assign ctx_slot = SLOT_W'(ctx_unit_id);
    logic [SLOT_W-1:0] pkg_slot;
    assign pkg_slot = SLOT_W'(pkg_unit_id);
    logic [SLOT_W-1:0] clear_slot;
    assign clear_slot = SLOT_W'(clear_unit_id);

    assign head_id = count != 0 ? order_mem[head] : '0;
    assign ctx_ready = count < COUNT_W'(UNIT_SLOTS) && ID_COMPARE_W'(ctx_unit_id) < ID_COMPARE_W'(UNIT_SLOTS) &&
        !live[ctx_slot];
    assign pkg_ready = ID_COMPARE_W'(pkg_unit_id) < ID_COMPARE_W'(UNIT_SLOTS) &&
        live[pkg_slot] && !done[pkg_slot][pkg_pkg_id];
    assign clear_ready = ID_COMPARE_W'(clear_unit_id) < ID_COMPARE_W'(UNIT_SLOTS) &&
        live[clear_slot] && !clear_done[clear_slot];
    assign push = ctx_valid && ctx_ready;
    assign pop = m_valid && m_ready && m_last;
    assign retire_valid = pop;
    assign retire_unit_id = head_id;
    logic [1:0] head_packages_done;
    logic [1:0] head_package_errors;
    logic [3:0] head_format0;
    logic [3:0] head_format1;
    logic [6:0] head_size0;
    logic [6:0] head_size1;
    logic [1023:0] head_raw_data;

    logic [7:0] total_bytes;
    logic sizes_valid;
    assign total_bytes = {1'b0,head_size0} + {1'b0,head_size1};
    always_comb begin
        case (mode_mem[head_slot])
            4'd1: sizes_valid = total_bytes <= 8'd32;
            4'd2: sizes_valid = total_bytes > 8'd32 && total_bytes <= 8'd64 &&
                                 head_size0 <= 7'd32 && head_size1 <= 7'd32;
            4'd3: sizes_valid = total_bytes > 8'd32 && total_bytes <= 8'd64 &&
                                 head_size0 < 7'd32 && head_size1 > 7'd32;
            4'd4: sizes_valid = total_bytes > 8'd32 && total_bytes <= 8'd64 &&
                                 head_size1 < 7'd32 && head_size0 > 7'd32;
            4'd5: sizes_valid = total_bytes > 8'd64 && total_bytes <= 8'd96;
            default: sizes_valid = 1'b0;
        endcase
        if (head_size0 == '0 || head_size1 == '0) sizes_valid = 1'b0;
    end

    // Include an accepted package in the head-unit view immediately. The
    // same package is still written to the cache at the next edge. If the
    // output stalls, that cached copy preserves data and status unchanged.
    always_comb begin
        available = 0;
        if (count != 0) begin
            if (mode_mem[head_slot] == 0) begin
                available = 1;
            end else begin
                if (mode_mem[head_slot] >= 6) begin
                    available = clear_done[head_slot];
                end else begin
                    available = &head_packages_done;
                end
            end
        end
    end

    always_comb begin
        head_format0 = '0;
        if (count != 0) begin
            head_format0 = fmt0[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                if (pkg_pkg_id) begin
                end else begin
                    head_format0 = pkg_fmt;
                end
            end
        end
    end

    always_comb begin
        head_format1 = '0;
        if (count != 0) begin
            head_format1 = fmt1[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                if (pkg_pkg_id) begin
                    head_format1 = pkg_fmt;
                end
            end
        end
    end

    always_comb begin
        head_package_errors = '0;
        if (count != 0) begin
            head_package_errors = errors[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                head_package_errors[pkg_pkg_id] = pkg_error;
            end
        end
    end

    always_comb begin
        head_packages_done = '0;
        if (count != 0) begin
            head_packages_done = done[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                head_packages_done[pkg_pkg_id] = 1;
            end
        end
    end

    always_comb begin
        head_raw_data = '0;
        if (count != 0) begin
            head_raw_data = raw_mem[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                if (pkg_pkg_id) begin
                    head_raw_data[1023:512] = pkg_raw;
                end else begin
                    head_raw_data[511:0] = pkg_raw;
                end
            end
        end
    end

    always_comb begin
        head_size0 = '0;
        if (count != 0) begin
            head_size0 = size0[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                if (pkg_pkg_id) begin
                end else begin
                    head_size0 = pkg_size_bytes;
                end
            end
        end
    end

    always_comb begin
        head_size1 = '0;
        if (count != 0) begin
            head_size1 = size1[head_slot];
            if (pkg_valid && pkg_ready && pkg_unit_id == head_id) begin
                if (pkg_pkg_id) begin
                    head_size1 = pkg_size_bytes;
                end
            end
        end
    end

    always_comb begin
        unit_error = 0;
        if (count != 0) begin
            if (mode_mem[head_slot] == 0) begin
            end else begin
                if (mode_mem[head_slot] >= 6) begin
                end else begin
                    if (available) begin
                        unit_error = (|head_package_errors) || head_format0 != head_format1 ||
                        !sizes_valid;
                    end
                end
            end
        end
    end
    assign m_valid = available;
    assign m_sop = beat == 0;
    assign m_last = beat == LAST_UNIT_BEAT;
    assign m_error = unit_error;
    assign m_data = unit_error || count == 0 ? '0 : head_raw_data[32'(beat) * STREAM_DATA_BITS +: STREAM_DATA_BITS];

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            live <= '0;
        end
        else begin
            if (push) begin
                live[ctx_slot] <= 1;
            end
            if (m_valid && m_ready) begin
                if (m_last) begin
                    live[head_slot] <= 0;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            clear_done <= '0;
        end
        else begin
            if (push) begin
                clear_done[ctx_slot] <= 0;
            end
            if (clear_valid && clear_ready) begin
                clear_done[clear_slot] <= 1;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            head <= 0;
        end
        else begin
            if (m_valid && m_ready) begin
                if (m_last) begin
                    head <= head == LAST_SLOT ? '0 : head + 1'b1;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tail <= 0;
        end
        else begin
            if (push) begin
                tail <= tail == LAST_SLOT ? '0 : tail + 1'b1;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            count <= 0;
        end
        else begin
            case ({push, pop})
                2'b10: begin
                    count <= count + 1;
                end
                2'b01: begin
                    count <= count - 1;
                end
                default: begin
                end
            endcase
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            beat <= 0;
        end
        else begin
            if (m_valid && m_ready) begin
                if (m_last) begin
                    beat <= 0;
                end
                else begin
                    beat <= beat + 1'b1;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            done <= '{default: '0};
        end
        else begin
            if (push) begin
                done[ctx_slot] <= 0;
            end
            if (pkg_valid && pkg_ready) begin
                done[pkg_slot][pkg_pkg_id] <= 1;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            errors <= '{default: '0};
        end
        else begin
            if (push) begin
                errors[ctx_slot] <= 0;
            end
            if (pkg_valid && pkg_ready) begin
                errors[pkg_slot][pkg_pkg_id] <= pkg_error;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (push) begin
                raw_mem[ctx_slot] <= ctx_raw;
            end
            if (pkg_valid && pkg_ready) begin
                if (pkg_pkg_id) begin
                    raw_mem[pkg_slot][1023:512] <= pkg_raw;
                end
                else begin
                    raw_mem[pkg_slot][511:0] <= pkg_raw;
                end
            end
            if (clear_valid && clear_ready) begin
                raw_mem[clear_slot] <= clear_raw;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (push) begin
                mode_mem[ctx_slot] <= ctx_cbmd;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (push) begin
                order_mem[tail] <= ctx_unit_id;
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (pkg_valid && pkg_ready) begin
                if (pkg_pkg_id) begin
                    size1[pkg_slot] <= pkg_size_bytes;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (pkg_valid && pkg_ready) begin
                if (pkg_pkg_id) begin
                    fmt1[pkg_slot] <= pkg_fmt;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (pkg_valid && pkg_ready) begin
                if (pkg_pkg_id) begin
                end
                else begin
                    size0[pkg_slot] <= pkg_size_bytes;
                end
            end
        end
    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
        end
        else begin
            if (pkg_valid && pkg_ready) begin
                if (pkg_pkg_id) begin
                end
                else begin
                    fmt0[pkg_slot] <= pkg_fmt;
                end
            end
        end
    end
endmodule : uddc_package_out
