// Проба ока на платі: небо вигадане за простою лічбою, тому Anu рахує ту саму пробу без кабелю.
// Що сто кадрів шле рядок "F кадри лічба хиби такти". Лічба однакова з Anu - отже, всі біти однакові.
module proba #(parameter int EVERY = 100, LAST = 1000) (input logic clk, output logic uart_tx_out);
  logic [7:0] wake = 0;
  logic clear = 1;
  logic [5:0] slot = 0; logic [2:0] row = 0, col3 = 0; logic [1:0] qx = 0, qy = 0;
  logic [11:0] n = 0; logic [10:0] t = 2;
  logic run = 0;

  // h = 37x + 101y + 59t за модулем 1024 для лівого краю рядка
  logic [7:0] x, y; logic [9:0] h_now, h_row; logic ok, ok1 = 0, ok2 = 0;
  assign x = {qx, n[5:0]}; assign y = {qy, n[11:6]};
  assign ok = run && x >= 3 && x < 189 && y >= 3 && y < 189;
  function automatic logic [7:0] sky(input logic [9:0] h); sky = h[9] ? h[9:2] : h[7:0]; endfunction

  logic [5:0] slot1 = 0, slot2 = 0; logic [2:0] row1 = 0, row2 = 0;
  logic [9:0] hx = 0, hy = 0, ht = 0;
  logic [55:0] last, older; logic [7:0] base, now;
  logic [9:0] here;
  assign here = hx + hy + ht;
  always_ff @(posedge clk) begin
    // такт 1: добутки; такт 2: точки
    hx <= x * 10'd37; hy <= y * 10'd101; ht <= t * 10'd59;
    ok1 <= ok; ok2 <= ok1; slot1 <= slot; slot2 <= slot1; row1 <= row; row2 <= row1;
    base <= sky(here - 10'd59); now <= sky(here);
    for (int c = 0; c < 7; c++) begin
      last[8*c +: 8]  <= sky(here - 10'd59  + 10'(37 * (c - 3)) + 10'(101 * row1) - 10'd303);
      older[8*c +: 8] <= sky(here - 10'd118 + 10'(37 * (c - 3)) + 10'(101 * row1) - 10'd303);
    end
  end

  logic out_valid, fault; logic signed [19:0] told; logic [5:0] kind;
  guess eye(.clk, .clear, .in_valid(ok2), .in_slot(slot2), .in_row(row2), .last, .older, .base, .now,
            .out_valid, .told, .kind, .fault);

  logic [31:0] sum = 0, clocks = 0, sum_s = 0, clocks_s = 0; logic [10:0] t_s = 0; logic fault_s = 0;
  logic add = 0; logic [31:0] part = 0; logic say = 0; logic [2:0] tail = 0;
  always_ff @(posedge clk) begin
    add <= out_valid; part <= 32'(told) + {26'd0, kind};
    if (add) sum <= {sum[29:0], 2'b00} + sum + part;
    clocks <= clocks + 1; say <= 0;
    slot <= (slot == 62) ? 6'd0 : slot + 1;
    row  <= (row == 6) ? 3'd0 : row + 1;
    if (row == 6) begin qx <= (qx == 2) ? 2'd0 : qx + 1; if (qx == 2) qy <= (qy == 2) ? 2'd0 : qy + 1; end
    if (slot == 62) begin
      if (clear) begin
        wake <= wake + 1; sum <= 0; clocks <= 0; n <= 0; t <= 2;
        if (wake == 8'd3) begin clear <= 0; run <= 1; wake <= 0; end
      end else if (run) begin
        n <= n + 1;
        // лічбу беруть, коли останні відповіді кадру вже вийшли: на початку наступного кола
        if (n == 4095) begin t <= t + 1; if (t == LAST + 1) run <= 0; end
      end else begin tail <= tail + 1; if (tail == 7) clear <= 1; end
    end
    if (slot == 20 && n == 0 && !clear && t > 2) begin
      if ((t - 2) % EVERY == 0 && !tail) begin say <= 1; t_s <= t - 2; sum_s <= sum; fault_s <= fault; clocks_s <= clocks; end
    end
    if (clear) tail <= 0;
  end

  // передавач, 115200
  logic [8:0] baud = 0; logic [3:0] bits = 0; logic [9:0] sh = 10'h3ff; logic [4:0] at = 24; logic [7:0] ch;
  function automatic logic [7:0] hex(input logic [3:0] d); hex = (d < 10) ? 8'd48 + {4'd0, d} : 8'd55 + {4'd0, d}; endfunction
  always_comb case (at)
    5'd0: ch = "F"; 5'd1, 5'd5, 5'd14, 5'd16: ch = " ";
    5'd2: ch = hex({1'b0, t_s[10:8]}); 5'd3: ch = hex(t_s[7:4]); 5'd4: ch = hex(t_s[3:0]);
    5'd6: ch = hex(sum_s[31:28]); 5'd7: ch = hex(sum_s[27:24]); 5'd8: ch = hex(sum_s[23:20]); 5'd9: ch = hex(sum_s[19:16]);
    5'd10: ch = hex(sum_s[15:12]); 5'd11: ch = hex(sum_s[11:8]); 5'd12: ch = hex(sum_s[7:4]); 5'd13: ch = hex(sum_s[3:0]);
    5'd15: ch = hex({3'd0, fault_s});
    5'd17: ch = hex(clocks_s[27:24]); 5'd18: ch = hex(clocks_s[23:20]); 5'd19: ch = hex(clocks_s[19:16]);
    5'd20: ch = hex(clocks_s[15:12]); 5'd21: ch = hex(clocks_s[11:8]); 5'd22: ch = hex(clocks_s[7:4]);
    default: ch = 8'd10;
  endcase
  assign uart_tx_out = sh[0];
  always_ff @(posedge clk) begin
    if (say) at <= 0;
    if (bits == 0) begin if (at < 24) begin sh <= {1'b1, ch, 1'b0}; bits <= 10; baud <= 0; at <= at + 1; end end
    else if (baud == 433) begin baud <= 0; sh <= {1'b1, sh[9:1]}; bits <= bits - 1; end
    else baud <= baud + 1;
  end
endmodule
