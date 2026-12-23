`timescale 1ns/1ps

module tb_uart_fifo;

    reg clk = 0;
    reg rst_n = 0;
    reg wr_en = 0;
    reg rd_en = 0;
    reg [7:0] din = 0;

    wire [7:0] dout;
    wire full;
    wire empty;
    wire [4:0] count;

    integer i;

    uart_fifo #(
        .DATA_WIDTH(8),
        .ADDR_WIDTH(4)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .wr_en(wr_en),
        .din(din),
        .rd_en(rd_en),
        .dout(dout),
        .full(full),
        .empty(empty),
        .count(count)
    );

    always #5 clk = ~clk;

    task automatic push_byte(input [7:0] value);
        begin
            @(negedge clk);
            din = value;
            wr_en = 1;

            @(negedge clk);
            wr_en = 0;
        end
    endtask

    task automatic pop_expect(input [7:0] expected);
        begin
            if (empty)
                $fatal(1, "FAIL: FIFO unexpectedly empty");

            #1;
            if (dout !== expected)
                $fatal(1, "FAIL: Expected %02X, got %02X",
                       expected, dout);

            @(negedge clk);
            rd_en = 1;

            @(negedge clk);
            rd_en = 0;
        end
    endtask

    initial begin
        repeat (2) @(negedge clk);
        rst_n = 1;

        if (!empty || count != 0)
            $fatal(1, "FAIL: Reset state");

        // Write three known bytes.
        push_byte(8'h12);
        push_byte(8'h34);
        push_byte(8'h56);

        if (count != 3)
            $fatal(1, "FAIL: Incorrect count after writes");

        // Read the first byte and verify ordering.
        pop_expect(8'h12);
        pop_expect(8'h34);

        // Force pointer wraparound and fill to capacity.
        for (i = 0; i < 15; i = i + 1)
            push_byte(i);

        if (!full || count != 16)
            $fatal(1, "FAIL: FIFO did not reach full state");

        // Attempt an extra write while full.
        push_byte(8'hEE);

        if (!full || count != 16)
            $fatal(1, "FAIL: FIFO overflowed");

        // Verify all remaining bytes remain in FIFO order.
        pop_expect(8'h56);

        for (i = 0; i < 15; i = i + 1)
            pop_expect(i);

        if (!empty || count != 0)
            $fatal(1, "FAIL: FIFO did not return to empty");

        $display("PASS: FIFO ordering and pointer wraparound");
        $display("PASS: FIFO full and empty handling");
        $display("PASS: Extra write rejected when full");
        $display("ALL FIFO TESTS PASSED");

        $finish;
    end

    initial begin
        #10000;
        $fatal(1, "FAIL: Simulation timeout");
    end

endmodule
