// The board side of the farm: counts the inputs itself, so the cable does not slow it. Order, 12 bytes: start, step, count, each
// four bytes, the lowest first. For k = 0 .. count - 1 it asks x = start + k * step. The answer is a line of hexadecimal digits:
// the sum of y, 16; the sum of y * (2 k + 1), 8; how many said bad, 8; clocks from the order to the last answer, 16; the least
// y, 8, and its k, 8 (the first, if there are several; both all ones if every answer was bad).
module range #(parameter N = 32, parameter logic [31:0] STEP = 32'd257698038) (input logic clk, uart_rx_in, output logic uart_tx_out);
  logic [3:0] por = 0; logic rst; always_ff @(posedge clk) if (!(&por)) por <= por + 1'b1;
  assign rst = !(&por);
  logic got; logic [7:0] data; kran_in #(.STEP(STEP)) kin(.clk, .rx(uart_rx_in), .got, .data);
  logic load, ready; logic [7:0] out; kran_out #(.STEP(STEP)) kout(.clk, .load, .data(out), .ready, .tx(uart_tx_out));
  typedef enum logic [1:0] {ORDER, ASK, SETTLE, TELL} state_t; state_t st = ORDER;
  logic [95:0] order = 0; logic [3:0] n = 0; logic [31:0] x = 0, k = 0, back = 0;
  logic in_ready, out_valid, out_bad; logic [31:0] out_y, out_k;
`ifdef PIPE
  pipe #(.TAG(32)) units(
`else
  farm #(.N(N), .TAG(32)) units(
`endif
   .clk, .rst, .in_valid(st == ASK && k != order[95:64]), .in_ready, .in_tag(k), .in_x(x),
    .out_valid, .out_ready(1'b1), .out_tag(out_k), .out_bad, .out_y);
  // The answer rests in registers before it is added up.
  logic v1 = 0, v2 = 0, b1 = 0; logic [31:0] y1 = 0, k1 = 0, p2 = 0;
  logic [63:0] sum = 0, clocks = 0; logic [31:0] mix = 0, bad = 0;
  logic [63:0] least = '1; logic [255:0] line = 0; logic [6:0] left = 0; logic [2:0] rest = 0;
  function automatic logic [7:0] digit(input logic [3:0] d); digit = d < 10 ? 8'd48 + 8'(d) : 8'd55 + 8'(d); endfunction
  assign load = st == TELL && ready && left != 0; assign out = left == 1 ? 8'd10 : digit(line[255:252]);
  always_ff @(posedge clk) begin
    v1 <= out_valid; y1 <= out_y; k1 <= out_k; b1 <= out_bad; v2 <= v1 && !b1; p2 <= y1 * {k1[30:0], 1'b1};
    if (v1 && !b1) sum <= sum + y1; if (v1 && b1) bad <= bad + 1; if (v2) mix <= mix + p2;
    if (v1 && !b1 && {y1, k1} < least) least <= {y1, k1};
    if (out_valid) back <= back + 1;
    case (st)
      ORDER: if (got) begin order <= {data, order[95:8]}; n <= n + 1;
        if (n == 11) begin n <= 0; st <= ASK; x <= {order[39:8]}; k <= 0; back <= 0; sum <= 0; mix <= 0; bad <= 0; clocks <= 0; least <= '1; end end
      ASK: begin clocks <= clocks + 1;
        if (k != order[95:64] && in_ready) begin k <= k + 1; x <= x + order[63:32]; end
        if (back == order[95:64]) begin st <= SETTLE; rest <= 0; end end
      SETTLE: begin rest <= rest + 1; if (rest == 7) begin line <= {sum, mix, bad, clocks, least}; left <= 65; st <= TELL; end end
      TELL: if (left == 0) st <= ORDER; else if (load) begin line <= line << 4; left <= left - 1; end
    endcase
  end
endmodule
