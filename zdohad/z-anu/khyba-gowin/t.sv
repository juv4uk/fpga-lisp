// Має бути o = d * 135. Gowin V1.9.12.04 (gw_sh, run syn, GW5A-25A) складає схему, що для d = 1 дає 139.
module t(input clk, input [7:0] di, output reg [31:0] o);
  reg [7:0] d;
  always @(posedge clk) begin
    d <= di;
    o <= {24'd0, d} + ({24'd0, d} << 1) + ({24'd0, d} << 2) + ({24'd0, d} << 7);
  end
endmodule
