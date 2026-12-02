// SPI master, Mode 0 (CPOL=0, CPHA=0), 8-bit, MSB first
module spi_master #(
    parameter CLKS_PER_HALF = 4        // system clocks per HALF of one SCLK period
)(
    input  wire       clk,
    input  wire       rst_n,           // active-low async reset
    input  wire       start,           // 1-cycle pulse: begin a transfer
    input  wire [7:0] tx_data,         // byte to send to the slave
    input  wire       miso,            // serial data from slave
    output reg        sclk,            // SPI clock (idles low)
    output reg        mosi,            // serial data to slave
    output reg        cs_n,            // chip select, active low
    output reg  [7:0] rx_data,         // byte received from the slave
    output reg        busy,            // high during a transfer
    output reg        done             // 1-cycle pulse when transfer ends
);
    localparam IDLE = 2'd0, TRANSFER = 2'd1, FINISH = 2'd2;

    reg [1:0]  state;
    reg [7:0]  tx_shift;               // remaining bits to send
    reg [7:0]  rx_shift;               // bits received so far
    reg [2:0]  bit_cnt;                // which bit (0..7) we are on
    reg [15:0] clk_cnt;                // counts clocks inside a half period

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= IDLE;  sclk <= 1'b0;  mosi <= 1'b0;  cs_n <= 1'b1;
            rx_data <= 8'd0; busy <= 1'b0; done <= 1'b0;
            tx_shift <= 8'd0; rx_shift <= 8'd0; bit_cnt <= 3'd0; clk_cnt <= 16'd0;
        end else begin
            done <= 1'b0;                          // default: pulse is only 1 cycle
            case (state)
                IDLE: begin
                    sclk    <= 1'b0;               // clock idles low in Mode 0
                    cs_n    <= 1'b1;               // slave not selected
                    clk_cnt <= 16'd0;
                    bit_cnt <= 3'd0;
                    if (start) begin
                        mosi     <= tx_data[7];             // MSB goes out first
                        tx_shift <= {tx_data[6:0], 1'b0};   // remaining 7 bits
                        cs_n     <= 1'b0;                   // select the slave
                        busy     <= 1'b1;
                        state    <= TRANSFER;
                    end
                end

                TRANSFER: begin
                    if (clk_cnt == CLKS_PER_HALF-1) begin   // half period elapsed
                        clk_cnt <= 16'd0;
                        sclk    <= ~sclk;                   // toggle SCLK
                        if (!sclk) begin
                            // sclk is 0 -> becoming 1: RISING edge, sample MISO
                            rx_shift <= {rx_shift[6:0], miso};
                        end else begin
                            // sclk is 1 -> becoming 0: FALLING edge, change MOSI
                            if (bit_cnt == 3'd7) begin
                                state <= FINISH;            // all 8 bits done
                            end else begin
                                bit_cnt  <= bit_cnt + 3'd1;
                                mosi     <= tx_shift[7];    // next bit out
                                tx_shift <= {tx_shift[6:0], 1'b0};
                            end
                        end
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                FINISH: begin                               // short gap before CS rises
                    if (clk_cnt == CLKS_PER_HALF-1) begin
                        clk_cnt <= 16'd0;
                        cs_n    <= 1'b1;                    // deselect slave
                        rx_data <= rx_shift;                // publish received byte
                        busy    <= 1'b0;
                        done    <= 1'b1;
                        state   <= IDLE;
                    end else begin
                        clk_cnt <= clk_cnt + 16'd1;
                    end
                end

                default: state <= IDLE;
            endcase
        end
    end
endmodule
