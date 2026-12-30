// Уся схема з каркасом, наказ кабелем, як на платі. Двічі: з наших записів і з того, що склав Gowin (-DGOWIN).
`timescale 1ns/1ps
module tb;
  parameter A = 1, D = 1543, C = 64; localparam real BIT = 333.333;
  reg clk = 0, rx = 1; wire tx; always #10 clk = ~clk; reg [7:0] ch;
`ifdef GOWIN
  GSR GSR(.GSRI(1'b1));
`endif
  range it(clk, rx, tx);
  reg [31:0] a = A, d = D, c = C; wire [95:0] order = {c, d, a}; integer i, j, k;
  always begin @(negedge tx); #(BIT * 1.5); for (k = 0; k < 8; k = k + 1) begin ch[k] = tx; #BIT; end $write("%c", ch); if (ch == 10) $finish; end
  initial begin #2000; for (i = 0; i < 12; i = i + 1) begin rx = 0; #BIT; for (j = 0; j < 8; j = j + 1) begin rx = order[i*8+j]; #BIT; end rx = 1; #(BIT * 2); end end
  initial #5000000 begin $display("тиша"); $finish; end
endmodule
