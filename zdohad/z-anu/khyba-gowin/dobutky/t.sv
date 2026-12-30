// Сума чотирьох добутків, перед нею й після неї регістри, як у конвеєрі.
module t(input clk, input signed [8:0] a, input signed [26:0] g, input signed [8:0] s, output reg signed [33:0] y);
  parameter N = 4;
  reg signed [8:0] a1 [0:N-1], a2 [0:N-1], a3 [0:N-1], s1 [0:N-1]; reg signed [26:0] g1; reg signed [22:0] w [0:N-1];
  wire signed [30:0] p [0:N-1]; wire signed [34:0] m [0:N-1];
  genvar i; generate for (i = 0; i < N; i = i + 1) begin : l
    always @(posedge clk) begin a1[i] <= i ? a1[i?i-1:0] : a; s1[i] <= i ? s1[i?i-1:0] : s; a2[i] <= a1[i]; a3[i] <= a2[i]; w[i] <= m[i] >>> 13; end
    assign m[i] = g1 * s1[i]; assign p[i] = a3[i] * w[i];
  end endgenerate
  wire signed [31:0] q0 = p[0] + p[3], q1 = p[1] + p[2];
  reg signed [31:0] r0, r1;
  always @(posedge clk) begin g1 <= g; r0 <= q0; r1 <= q1; y <= r0 + r1; end
endmodule
