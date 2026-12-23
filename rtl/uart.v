module uart (
    input  wire        clk,
    input  wire        rst_n,

    input  wire        rx_serial,

    input  wire [7:0]  tx_data,
    input  wire        tx_write,

    input  wire [15:0] baud_divisor,
    input  wire [3:0]  data_bits,
    input  wire        parity_enable,
    input  wire        parity_odd,
    input  wire [1:0]  stop_bits,

    input  wire        rx_read,

    output wire        tx_serial,
    output wire        tx_done,
    output wire        tx_busy,
    output wire        tx_fifo_full,
    output reg         tx_overrun,

    output wire [7:0]  rx_data,
    output wire        rx_valid,
    output wire        rx_fifo_full,
    output reg         rx_overrun,

    output wire        rx_framing_error,
    output wire        rx_parity_error,
    output wire        rx_busy
);

    // Transmit FIFO signals
    wire [7:0] tx_head;
    wire       tx_fifo_empty;
    wire       tx_fifo_pop;
    wire       tx_start_internal;

    // Receiver signals before buffering
    wire [7:0] rx_byte;
    wire       rx_byte_valid;
    wire       rx_fifo_empty;

    // --------------------------------------------------
    // Transmit FIFO
    // --------------------------------------------------
    uart_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(4)
    ) tx_fifo (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(tx_write),
        .din(tx_data),
        .rd_en(tx_fifo_pop),
        .dout(tx_head),
        .full(tx_fifo_full),
        .empty(tx_fifo_empty),
        .count()
    );

    // Automatically start transmission when data is
    // available and the transmitter is idle.
    assign tx_start_internal = !tx_busy && !tx_fifo_empty;
    assign tx_fifo_pop = tx_start_internal;

    uart_tx transmitter (
        .clk(clk),
        .rst_n(rst_n),
        .tx_start(tx_start_internal),
        .tx_data(tx_head),
        .baud_divisor(baud_divisor),
        .data_bits(data_bits),
        .parity_enable(parity_enable),
        .parity_odd(parity_odd),
        .stop_bits(stop_bits),
        .tx_serial(tx_serial),
        .tx_done(tx_done),
        .tx_busy(tx_busy)
    );

    // --------------------------------------------------
    // UART Receiver
    // --------------------------------------------------
    uart_rx receiver (
        .clk(clk),
        .rst_n(rst_n),
        .rx_serial(rx_serial),
        .baud_divisor(baud_divisor),
        .data_bits(data_bits),
        .parity_enable(parity_enable),
        .parity_odd(parity_odd),
        .stop_bits(stop_bits),
        .rx_data(rx_byte),
        .rx_valid(rx_byte_valid),
        .rx_framing_error(rx_framing_error),
        .rx_parity_error(rx_parity_error),
        .rx_busy(rx_busy)
    );

    // --------------------------------------------------
    // Receive FIFO
    // --------------------------------------------------
    wire [7:0] rx_fifo_head;

    uart_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(4)
    ) rx_fifo (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(rx_byte_valid),
        .din(rx_byte),
        .rd_en(rx_read),
        .dout(rx_fifo_head),
        .full(rx_fifo_full),
        .empty(rx_fifo_empty),
        .count()
    );

    // rx_valid now indicates that unread data exists.
    assign rx_valid = !rx_fifo_empty;
    assign rx_data  = rx_fifo_head;

    // --------------------------------------------------
    // Sticky overrun status flags
    // Cleared by reset.
    // --------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            tx_overrun <= 1'b0;
            rx_overrun <= 1'b0;
        end else begin
            if (tx_write && tx_fifo_full && !tx_fifo_pop)
                tx_overrun <= 1'b1;

            if (rx_byte_valid && rx_fifo_full && !rx_read)
                rx_overrun <= 1'b1;
        end
    end

endmodule
