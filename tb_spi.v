`timescale 1ns/1ps
module tb_spi;
    localparam HALF = 4;               // clocks per half SCLK period

    reg        clk = 0, rst_n = 0;
    reg        start = 0;
    reg  [7:0] m_tx = 0;               // master's byte to send
    reg  [7:0] s_tx = 0;               // slave's reply byte
    wire       sclk, mosi, miso, cs_n;
    wire [7:0] m_rx, s_rx;
    wire       busy, done, s_valid;

    integer errors = 0;
    integer valid_cnt = 0;             // counts slave rx_valid pulses
    integer i;

    always #5 clk = ~clk;              // 100 MHz

    spi_master #(.CLKS_PER_HALF(HALF)) u_m (
        .clk(clk), .rst_n(rst_n), .start(start), .tx_data(m_tx), .miso(miso),
        .sclk(sclk), .mosi(mosi), .cs_n(cs_n),
        .rx_data(m_rx), .busy(busy), .done(done));

    spi_slave u_s (
        .clk(clk), .rst_n(rst_n), .sclk(sclk), .cs_n(cs_n), .mosi(mosi),
        .miso(miso), .tx_data(s_tx), .rx_data(s_rx), .rx_valid(s_valid));

    always @(posedge clk) if (s_valid) valid_cnt <= valid_cnt + 1;

    // One full-duplex transfer, then check both directions
    task xfer(input [7:0] mb, input [7:0] sb);
        integer prev;
        begin
            prev = valid_cnt;
            @(posedge clk);
            m_tx  <= mb;
            s_tx  <= sb;
            start <= 1'b1;
            @(posedge clk);
            start <= 1'b0;

            while (!done) @(posedge clk);          // wait for master to finish
            repeat (2) @(posedge clk);             // let outputs settle

            if (m_rx !== sb || s_rx !== mb || (valid_cnt - prev) != 1 || cs_n !== 1'b1) begin
                $display("FAIL: master sent %h slave sent %h | master got %h slave got %h | valid pulses=%0d",
                         mb, sb, m_rx, s_rx, valid_cnt - prev);
                errors = errors + 1;
            end else
                $display("PASS: master sent %h slave sent %h | master got %h slave got %h",
                         mb, sb, m_rx, s_rx);
        end
    endtask

    initial begin
        $dumpfile("spi.vcd");
        $dumpvars(0, tb_spi);

        #50 rst_n = 1;
        repeat (5) @(posedge clk);

        // Directed corner cases
        xfer(8'h00, 8'hFF);
        xfer(8'hFF, 8'h00);
        xfer(8'hA5, 8'h5A);
        xfer(8'h5A, 8'hA5);
        xfer(8'h01, 8'h80);
        xfer(8'h80, 8'h01);

        // Random tests
        for (i = 0; i < 50; i = i + 1)
            xfer($random & 8'hFF, $random & 8'hFF);

        if (errors == 0) $display("\n*** ALL TESTS PASSED ***");
        else             $display("\n*** %0d TESTS FAILED ***", errors);
        $finish;
    end

    initial begin                      // watchdog
        #5_000_000;
        $display("TIMEOUT");
        $finish;
    end
endmodule
