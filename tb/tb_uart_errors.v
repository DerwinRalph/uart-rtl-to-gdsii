`timescale 1ns/1ps

module tb_uart_errors;

    localparam integer DIV = 8;

    reg clk = 0;
    reg rst_n = 0;
    reg rx_serial = 1;
    reg [15:0] baud_divisor = DIV;
    reg [3:0] data_bits = 8;
    reg parity_enable = 1;
    reg parity_odd = 0;
    reg [1:0] stop_bits = 1;

    wire [7:0] rx_data;
    wire rx_valid;
    wire rx_framing_error;
    wire rx_parity_error;
    wire rx_busy;

    integer i;

    uart_rx dut (
        .clk(clk),
        .rst_n(rst_n),
        .rx_serial(rx_serial),
        .baud_divisor(baud_divisor),
        .data_bits(data_bits),
        .parity_enable(parity_enable),
        .parity_odd(parity_odd),
        .stop_bits(stop_bits),
        .rx_data(rx_data),
        .rx_valid(rx_valid),
        .rx_framing_error(rx_framing_error),
        .rx_parity_error(rx_parity_error),
        .rx_busy(rx_busy)
    );

    always #5 clk = ~clk;

    task automatic send_start;
        begin
            @(negedge clk);
            rx_serial = 0;
            repeat (DIV) @(negedge clk);
        end
    endtask

    task automatic send_data(input [7:0] value);
        begin
            for (i = 0; i < 8; i = i + 1) begin
                rx_serial = value[i];
                repeat (DIV) @(negedge clk);
            end
        end
    endtask

    initial begin
        #30;
        rst_n = 1;
        repeat (2) @(negedge clk);

        // Test 1: Corrupt the even parity bit of 8'h53.
        // 8'h53 contains four ones, so its correct even parity is 0.
        parity_enable = 1;
        parity_odd = 0;
        stop_bits = 1;

        send_start();
        send_data(8'h53);

        rx_serial = 1'b1; // Incorrect parity: should be 0.
        repeat (DIV) @(negedge clk);

        rx_serial = 1'b1; // Valid stop bit.

        wait (rx_parity_error == 1'b1);
        #1;

        if (rx_valid !== 1'b0)
            $fatal(1, "FAIL: Bad parity frame marked valid");

        $display("PASS: Parity error detected");

        repeat (DIV) @(negedge clk);
        rx_serial = 1'b1;
        repeat (2) @(negedge clk);

        // Test 2: Send a frame with parity disabled and a low stop bit.
        parity_enable = 0;

        send_start();
        send_data(8'hA6);

        rx_serial = 1'b0; // Invalid stop bit.

        wait (rx_framing_error == 1'b1);
        #1;

        if (rx_valid !== 1'b0)
            $fatal(1, "FAIL: Bad stop bit frame marked valid");

        $display("PASS: Framing error detected");

        $display("ALL ERROR-INJECTION TESTS PASSED");
        $finish;
    end

    initial begin
        #20000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule
