module uart_tx (
    input  wire        clk,
    input  wire        rst_n,
    input  wire        tx_start,
    input  wire [7:0]  tx_data,
    input  wire [15:0] baud_divisor,
    input  wire [3:0]  data_bits,
    input  wire        parity_enable,
    input  wire        parity_odd,
    input  wire [1:0]  stop_bits,
    output reg         tx_serial,
    output reg         tx_done,
    output wire        tx_busy
);

    localparam IDLE   = 3'd0;
    localparam START  = 3'd1;
    localparam DATA   = 3'd2;
    localparam PARITY = 3'd3;
    localparam STOP   = 3'd4;

    reg [2:0]  state;
    reg [15:0] clk_count;
    reg [15:0] divisor_reg;
    reg [3:0]  data_bits_reg;
    reg        parity_enable_reg;
    reg        parity_odd_reg;
    reg [1:0]  stop_bits_reg;
    reg [1:0]  stop_index;
    reg [2:0]  bit_index;
    reg [7:0]  data_reg;

    assign tx_busy = (state != IDLE);

    function parity_calc;
        input [7:0] data;
        input [3:0] bits;
        input       odd;
        integer k;
        reg p;
        begin
            p = 1'b0;
            for (k = 0; k < 8; k = k + 1)
                if (k < bits)
                    p = p ^ data[k];
            parity_calc = p ^ odd;
        end
    endfunction

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state             <= IDLE;
            clk_count         <= 0;
            divisor_reg       <= 16'd434;
            data_bits_reg     <= 4'd8;
            parity_enable_reg <= 1'b0;
            parity_odd_reg    <= 1'b0;
            stop_bits_reg     <= 2'd1;
            stop_index        <= 0;
            bit_index         <= 0;
            data_reg          <= 0;
            tx_serial         <= 1'b1;
            tx_done           <= 1'b0;
        end else begin
            tx_done <= 1'b0;

            case (state)
                IDLE: begin
                    tx_serial <= 1'b1;
                    clk_count <= 0;
                    bit_index <= 0;

                    if (tx_start) begin
                        data_reg <= tx_data;

                        divisor_reg <=
                            (baud_divisor >= 16'd2)
                            ? baud_divisor : 16'd2;

                        data_bits_reg <=
                            (data_bits >= 4'd5 && data_bits <= 4'd8)
                            ? data_bits : 4'd8;

                        parity_enable_reg <= parity_enable;
                        parity_odd_reg    <= parity_odd;
                        stop_bits_reg     <=
                            (stop_bits == 2'd2) ? 2'd2 : 2'd1;

                        stop_index <= 0;
                        tx_serial <= 1'b0;
                        state <= START;
                    end
                end

                START: begin
                    if (clk_count == divisor_reg - 1'b1) begin
                        clk_count <= 0;
                        bit_index <= 0;
                        tx_serial <= data_reg[0];
                        state <= DATA;
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                DATA: begin
                    if (clk_count == divisor_reg - 1'b1) begin
                        clk_count <= 0;

                        if (bit_index == data_bits_reg - 1'b1) begin
                            if (parity_enable_reg) begin
                                tx_serial <= parity_calc(
                                    data_reg, data_bits_reg,
                                    parity_odd_reg
                                );
                                state <= PARITY;
                            end else begin
                                tx_serial <= 1'b1;
                                state <= STOP;
                                stop_index <= 0;
                            end
                        end else begin
                            bit_index <= bit_index + 1'b1;
                            tx_serial <= data_reg[bit_index + 1'b1];
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                PARITY: begin
                    if (clk_count == divisor_reg - 1'b1) begin
                        clk_count <= 0;
                        tx_serial <= 1'b1;
                        stop_index <= 0;
                        state <= STOP;
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                STOP: begin
                    if (clk_count == divisor_reg - 1'b1) begin
                        clk_count <= 0;
                        tx_serial <= 1'b1;

                        if (stop_index == stop_bits_reg - 1'b1) begin
                            tx_done <= 1'b1;
                            state <= IDLE;
                        end else begin
                            stop_index <= stop_index + 1'b1;
                        end
                    end else begin
                        clk_count <= clk_count + 1'b1;
                    end
                end

                default: begin
                    state <= IDLE;
                    clk_count <= 0;
                    tx_serial <= 1'b1;
                end
            endcase
        end
    end

endmodule
