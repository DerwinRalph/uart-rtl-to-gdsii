`timescale 1ns/1ps

module tb_uart_overrun;

    reg clk = 0;
    reg rst_n = 0;

    reg rx_serial = 1;
    reg [7:0] tx_data = 0;
    reg tx_write = 0;
    reg rx_read = 0;

    reg [15:0] baud_divisor = 1000;
    reg [3:0] data_bits = 8;
    reg parity_enable = 0;
    reg parity_odd = 0;
    reg [1:0] stop_bits = 0;

    wire tx_serial;
    wire tx_done, tx_busy;
    wire tx_fifo_full, tx_overrun;

    wire [7:0] rx_data;
    wire rx_valid, rx_fifo_full, rx_overrun;
    wire rx_framing_error, rx_parity_error, rx_busy;

    integer i;

    uart dut (
        .clk(clk),
        .rst_n(rst_n),
        .rx_serial(rx_serial),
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

    task automatic write_tx(input [7:0] value);
        begin
            @(negedge clk);
            tx_data = value;
            tx_write = 1;

            @(negedge clk);
            tx_write = 0;
        end
    endtask

    task automatic send_rx_byte(input [7:0] value);
        integer b;
        begin
            // Start bit
            @(negedge clk);
            rx_serial = 0;
            repeat (8) @(negedge clk);

            // Eight data bits, least significant bit first
            for (b = 0; b < 8; b = b + 1) begin
                rx_serial = value[b];
                repeat (8) @(negedge clk);
            end

            // One stop bit
            rx_serial = 1;
            repeat (8) @(negedge clk);
            repeat (2) @(negedge clk);
        end
    endtask

    initial begin
        // Reset
        repeat (3) @(negedge clk);
        rst_n = 1;
        repeat (2) @(negedge clk);

        // --------------------------------------------
        // Test 1: Transmit FIFO overrun
        // --------------------------------------------
        write_tx(8'hA1);
        wait (tx_busy == 1'b1);

        // The transmitter is now occupied with A1.
        // Fill the separate 16-byte TX FIFO.
        for (i = 0; i < 16; i = i + 1)
            write_tx(i);

        if (tx_fifo_full !== 1'b1)
            $fatal(1, "FAIL: TX FIFO did not become full");

        // An additional write must set the overrun flag.
        write_tx(8'hEE);
        repeat (2) @(negedge clk);

        if (tx_overrun !== 1'b1)
            $fatal(1, "FAIL: TX overrun was not detected");

        $display("PASS: TX FIFO overrun detected");

        // --------------------------------------------
        // Reset before the RX test
        // --------------------------------------------
        @(negedge clk);
        rst_n = 0;
        tx_write = 0;
        rx_read = 0;
        rx_serial = 1;
        repeat (3) @(negedge clk);

        baud_divisor = 8;
        rst_n = 1;
        repeat (3) @(negedge clk);

        // --------------------------------------------
        // Test 2: Receive FIFO overrun
        // --------------------------------------------
        for (i = 0; i < 17; i = i + 1)
            send_rx_byte(i);

        repeat (3) @(negedge clk);

        if (rx_fifo_full !== 1'b1)
            $fatal(1, "FAIL: RX FIFO did not become full");

        if (rx_overrun !== 1'b1)
            $fatal(1, "FAIL: RX overrun was not detected");

        if (rx_valid !== 1'b1)
            $fatal(1, "FAIL: RX data-available flag not asserted");

        $display("PASS: RX FIFO overrun detected");

        // The oldest byte should still be at the FIFO head.
        if (rx_data !== 8'h00)
            $fatal(1, "FAIL: RX FIFO ordering corrupted");

        // Read the first byte.
        @(negedge clk);
        rx_read = 1;

        @(negedge clk);
        rx_read = 0;
        #1;

        if (rx_data !== 8'h01)
            $fatal(1, "FAIL: RX FIFO did not advance after read");

        $display("PASS: RX FIFO preserves data and read order");
        $display("ALL OVERRUN TESTS PASSED");
        $finish;
    end

    initial begin
        #200000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule
