module uddc_simd_test;
    localparam int CUTS [0:7] = '{8,10,11,16,20,22,24,30};
    logic [31:0] a, b, sum, expected;
    logic [7:0] en;
    logic carry;
    logic clk, rst_n, valid, ready, done;
    logic [3:0] fmt, result_fmt;
    logic decor;
    logic [511:0] samples, pixels, answer;
    logic [511:0] expected_pixels [0:3];
    logic [3:0] expected_fmt [0:3];
    int fd, count, fields;
    string path;

    uddc_simd_add32 add32 (.a(a), .b(b), .carry_enable(en), .sum(sum));
    uddc_delta_cal pipe_dut (
        .clk(clk), .rst_n(rst_n), .s_valid(valid), .s_ready(ready),
        .s_unit_id('0), .s_pkg_id('0), .s_fmt(fmt), .s_decor(decor),
        .s_samples(samples), .s_size_bytes('0), .s_error('0),
        .m_valid(done), .m_ready(1'b1), .m_unit_id(), .m_pkg_id(),
        .m_fmt(result_fmt), .m_pixels(pixels), .m_size_bytes(), .m_error()
    );

    initial begin
        clk = 0;
        rst_n = 0;
        valid = 0;
        // Independent bitwise carry recurrence, including all long carry chains.
        for (int mode = 0; mode < 256; mode++) begin
            en = mode[7:0];
            for (int t = 0; t < 64; t++) begin
                a = t < 32 ? '1 : $urandom;
                b = t < 32 ? (32'd1 << t) : $urandom;
                carry = 0;
                for (int i = 0; i < 32; i++) begin
                    for (int j = 0; j < 8; j++)
                        if (i == CUTS[j] && !en[j]) carry = 0;
                    expected[i] = a[i] ^ b[i] ^ carry;
                    carry = (a[i] & b[i]) | ((a[i] ^ b[i]) & carry);
                end
                #1;
                if (sum !== expected) $fatal(1, "SIMD mask=%h a=%h b=%h", en, a, b);
            end
        end
        $display("PASS SIMD 256 masks, 16384 additions");
        if (!$value$plusargs("vectors=%s", path)) $fatal(1, "Missing vectors");
        fd = $fopen(path, "r");
        if (fd == 0) $fatal(1, "Cannot open vectors");
        #1; clk = 1; #1; clk = 0; rst_n = 1;
        count = 0;
        // One input per cycle. The fourth registered stage produces the result.
        for (int cycle = 0; cycle < 3584 + 4; cycle++) begin
            fields = $fscanf(fd, "%h %h %h %h", fmt, decor, samples, answer);
            valid = fields == 4;
            if (valid != (cycle < 3584)) $fatal(1, "Bad vector count");
            #1;
            if (!ready || done != (cycle >= 4)) $fatal(1, "Latency at cycle %0d", cycle);
            if (done) begin
                if (pixels !== expected_pixels[cycle%4] || result_fmt !== expected_fmt[cycle%4])
                    $fatal(1, "Pixel mismatch fmt=%0d vector=%0d", result_fmt, cycle-4);
                count++;
            end
            expected_pixels[cycle%4] = answer;
            expected_fmt[cycle%4] = fmt;
            clk = 1; #1; clk = 0;
        end
        $fclose(fd);
        $display("PASS %0d full-width packed vectors, all formats and both decor settings", count);
        $finish;
    end
endmodule
