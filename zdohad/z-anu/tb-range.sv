`timescale 1ns/1ns
module tb;
  localparam [31:0] S = 32'd1073741824; reg clk = 0, rx = 1; wire tx; always #10 clk = ~clk;
  range #(.N(8), .STEP(S)) it(.clk(clk), .uart_rx_in(rx), .uart_tx_out(tx));
  wire got; wire [7:0] c; kran_in #(.STEP(S)) back(.clk(clk), .rx(tx), .got(got), .data(c));
  always @(posedge clk) if (got) begin $write("%c", c); if (c == 10) $finish; end
  parameter A = 1, D = 1543, C = 64; reg [31:0] a = A, d = D, c3 = C; wire [95:0] order = {c3, d, a}; integer i, j;
  initial begin #1000; for (i = 0; i < 12; i = i + 1) begin rx = 0; #80; for (j = 0; j < 8; j = j + 1) begin rx = order[i*8+j]; #80; end rx = 1; #160; end end
endmodule
