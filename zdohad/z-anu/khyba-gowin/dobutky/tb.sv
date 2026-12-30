// Відповіді звіряються з рахунком самої проби; з -DGOWIN питають схему, яку склав Gowin.
module tb;
  reg clk = 0; always #5 clk = !clk;
`ifdef GOWIN
  GSR GSR(.GSRI(1'b1));
`endif
  reg signed [8:0] a = 0, s = 0; reg signed [26:0] g = 0; wire signed [33:0] y; integer i, k, bad = 0;
  reg signed [8:0] as [0:299], ss [0:299]; reg signed [26:0] gs [0:299]; reg signed [33:0] want; reg signed [35:0] w;
  t it(clk, a, g, s, y);
  initial begin
    for (i = 0; i < 300; i = i + 1) begin
      @(negedge clk);
      // Відповідь на такті i: чотири добутки з входів, поданих раніше.
      if (i > 20) begin
        want = 0;
        for (k = 0; k < 4; k = k + 1) begin
          w = (gs[i-4] * ss[i-4-k]) >>> 13; want = want + as[i-5-k] * $signed(w[22:0]);
        end
        if (y !== want) begin if (bad < 3) $display("такт %0d: треба %0d, маємо %0d", i, want, y); bad = bad + 1; end
      end
      a = $random; s = $random; g = $random; as[i] = a; ss[i] = s; gs[i] = g;
    end
    $display("хибних %0d з 279", bad); $finish;
  end
endmodule
