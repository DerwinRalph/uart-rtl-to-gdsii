`timescale 1ns/1ps

module tb_uart_loopback;

    reg clk = 0;
    reg rst_n = 0;

    reg [7:0] tx_data = 0;
    reg tx_write = 0;
    reg rx_read = 0;

    reg [15:0] baud_divisor = 8;
    reg [3:0] data_bits = 8;
    reg parity_enable = 0;
    reg parity_odd = 0;
    reg [1:0] stop_bits = 1;

    wire tx_serial;
    wire tx_done;
    wire tx_busy;
    wire tx_fifo_full;
    wire tx_overrun;

    wire [7:0] rx_data;
    wire rx_valid;
    wire rx_fifo_full;
    wire rx_overrun;
    wire rx_framing_error;
    wire rx_parity_error;
    wire rx_busy;

    uart dut (
        .clk(clk),
        .rst_n(rst_n),
        .rx_serial(tx_serial),
        .tx_data(tx_data),
        .tx_write(tx_write),
        .baud_divisor(baud_divisor),
        .data_bits(data_bits),
        .parity_enable(parity_enable),
        .parity_odd(parity_odd),
        .stop_bits(stop_bits),
        .rx_read(rx_read),
        .tx_serial(tx_serial),
        .tx_done(tx_done),
        .tx_busy(tx_busy),
        .tx_fifo_full(tx_fifo_full),
        .tx_overrun(tx_overrun),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_fifo_full(rx_fifo_full),
        .rx_overrun(rx_overrun),
        .rx_framing_error(rx_framing_error),
        .rx_parity_error(rx_parity_error),
        .rx_busy(rx_busy)
    );

    always #5 clk = ~clk;

    task automatic send_and_check;
        input [7:0] value;
        input [3:0] bits;
        input       p_enable;
        input       p_odd;
        input [1:0] stops;
        input [15:0] divisor;

        reg [7:0] expected;
        reg [7:0] mask;

        begin
            @(negedge clk);

            data_bits     = bits;
            parity_enable = p_enable;
            parity_odd    = p_odd;
            stop_bits     = stops;
            baud_divisor  = divisor;
            tx_data       = value;
            tx_write      = 1'b1;

            @(negedge clk);
            tx_write = 1'b0;

            wait (rx_valid === 1'b1);
            #1;

            mask = 8'hFF >> (8 - bits);
            expected = value & mask;

            if (rx_data !== expected)
                $fatal(1,
                    "FAIL: Sent %02X, received %02X (bits=%0d)",
                    expected, rx_data, bits);

            if (rx_parity_error || rx_framing_error)
                $fatal(1, "FAIL: Unexpected frame error");

            $display(
                "PASS: data=%02X bits=%0d parity=%s stops=%0d divisor=%0d",
                rx_data, bits,
                !p_enable ? "off" : (p_odd ? "odd" : "even"),
                stops + 1, divisor
            );

            // Consume the received byte.
            @(negedge clk);
            rx_read = 1'b1;

            @(negedge clk);
            rx_read = 1'b0;

            // Do not begin the next test until transmission ends.
            wait (tx_busy === 1'b0);
            repeat (2) @(negedge clk);
        end
    endtask

    initial begin
        repeat (3) @(negedge clk);
        rst_n = 1'b1;
        repeat (3) @(negedge clk);

        send_and_check(8'hD5, 5, 0, 0, 0, 8);
        send_and_check(8'hAB, 6, 1, 0, 0, 12);
        send_and_check(8'hD6, 7, 1, 1, 0, 16);
        send_and_check(8'hA5, 8, 1, 0, 1, 20);
        send_and_check(8'h81, 8, 1, 1, 1, 10);
        send_and_check(8'hFF, 8, 0, 0, 1, 8);

        if (tx_overrun || rx_overrun)
            $fatal(1, "FAIL: Unexpected FIFO overrun");

        if (!rx_valid && rx_fifo_full)
            $fatal(1, "FAIL: Inconsistent receive FIFO status");

        $display("ALL UART FIFO LOOPBACK TESTS PASSED");
        $finish;
    end

    initial begin
        #200000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule
