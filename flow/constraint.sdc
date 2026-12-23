create_clock -name core_clk -period 20.0 [get_ports clk]

set_clock_uncertainty 0.2 [get_clocks core_clk]

set_input_delay 4.0 -clock core_clk \
    [get_ports {rst_n rx_serial tx_data[*] tx_write baud_divisor[*] data_bits[*] parity_enable parity_odd stop_bits[*] rx_read}]

set_output_delay 4.0 -clock core_clk \
    [get_ports {tx_serial tx_done tx_busy tx_fifo_full tx_overrun rx_data[*] rx_valid rx_fifo_full rx_overrun rx_framing_error rx_parity_error rx_busy}]
