module tb;
  reg clk = 0; reg [8:0] n; wire [31:0] o; integer bad = 0;
`ifdef GOWIN
  GSR GSR(.GSRI(1'b1));
`endif
  t it(clk, n[7:0], o);
  initial begin
    for (n = 0; n < 256; n = n + 1) begin
      repeat (2) begin #5 clk = 1; #5 clk = 0; end
      if (o !== n * 135) begin if (bad < 3) $display("d %0d: треба %0d, маємо %0d", n, n * 135, o); bad = bad + 1; end
    end
    $display("хибних %0d з 256", bad); $finish;
  end
endmodule
