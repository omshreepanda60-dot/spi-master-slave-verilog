// SPI slave, Mode 0, 8-bit, MSB first.
// Runs on its own system clock and synchronizes the SPI pins into it,
// so the system clock must be at least ~4x faster than SCLK.
module spi_slave (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       sclk,            // from master (asynchronous to clk)
    input  wire       cs_n,            // from master (asynchronous to clk)
    input  wire       mosi,            // from master (asynchronous to clk)
    output reg        miso,            // to master
    input  wire [7:0] tx_data,         // byte this slave will send back
    output reg  [7:0] rx_data,         // byte received from master
    output reg        rx_valid         // 1-cycle pulse: rx_data is new
);
    // ---- Synchronizers: bring async inputs into the clk domain ----
    reg [2:0] sclk_sync;               // 3 flops so we can detect edges
    reg [2:0] cs_sync;
    reg [1:0] mosi_sync;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sclk_sync <= 3'b000;       // SCLK idles low
            cs_sync   <= 3'b111;       // CS idles high (inactive)
            mosi_sync <= 2'b00;
        end else begin
            sclk_sync <= {sclk_sync[1:0], sclk};   // shift new sample in
            cs_sync   <= {cs_sync[1:0],   cs_n};
            mosi_sync <= {mosi_sync[0],   mosi};
        end
    end

    // Edge detection: compare newer synced bit [1] with older bit [2]
    wire sclk_rise  = (sclk_sync[2:1] == 2'b01);   // 0 -> 1
    wire sclk_fall  = (sclk_sync[2:1] == 2'b10);   // 1 -> 0
    wire cs_active  = ~cs_sync[1];                 // low = selected
    wire mosi_s     = mosi_sync[1];                // synced MOSI

    reg [7:0] rx_shift;
    reg [7:0] tx_shift;
    reg [2:0] bit_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            rx_shift <= 8'd0; tx_shift <= 8'd0; bit_cnt <= 3'd0;
            miso <= 1'b0; rx_data <= 8'd0; rx_valid <= 1'b0;
        end else begin
            rx_valid <= 1'b0;                      // default: 1-cycle pulse

            if (!cs_active) begin
                // Not selected: get ready for the next transfer
                bit_cnt  <= 3'd0;
                tx_shift <= tx_data;               // load reply byte
                miso     <= tx_data[7];            // MSB must be ready before 1st clock
            end else begin
                if (sclk_rise) begin               // master samples/slave samples here
                    rx_shift <= {rx_shift[6:0], mosi_s};
                    bit_cnt  <= bit_cnt + 3'd1;
                    if (bit_cnt == 3'd7) begin     // 8th bit just arrived
                        rx_data  <= {rx_shift[6:0], mosi_s};
                        rx_valid <= 1'b1;
                    end
                end
                if (sclk_fall) begin               // change MISO on falling edge
                    miso     <= tx_shift[6];       // next bit (bit 7 already sent)
                    tx_shift <= {tx_shift[6:0], 1'b0};
                end
            end
        end
    end
endmodule
