`timescale 1ns/1ps
// Дає окові кадри sky.u8 рядок за рядком і звіряє кожну відповідь із truth.txt, тобто з next.anu.
module tb;
  parameter FRAMES = 3, ROWS = 64, COLS = 64, LAZY = 0;
  reg clk = 0; always #10 clk = !clk;
  reg rst = 1, in_valid = 0; wire in_ready; reg [55:0] last, older; reg [7:0] base, now, piece, row;
  wire out_valid, bad, whole; wire [63:0] told, kind; wire [7:0] seen; reg out_ready = 1;
`ifdef GOWIN
  GSR GSR(.GSRI(1'b1));
`endif
  pipe it(.clk, .rst, .in_valid, .in_ready, .in_tag(16'd0), .in_last(last), .in_older(older), .in_base(base), .in_now(now), .in_piece(piece), .in_row(row),
    .out_valid, .out_ready, .out_tag(), .out_bad(bad), .out_told(told), .out_kind(kind), .out_seen(seen), .out_whole(whole));
  reg [7:0] sky [0:36864*8-1];
  integer fd, got, wrong = 0, dots = 0, stops = 0, i, f, n, q, r, c, x, y, clocks = 0, asked = 0; reg [15:0] chance = 1;
  reg signed [63:0] wt, wk;
  always @(negedge clk) begin clocks = clocks + 1; chance <= {chance[14:0], chance[15] ^ chance[13] ^ chance[12] ^ chance[10]}; out_ready <= LAZY == 0 || chance[0]; end
  always @(posedge clk) if (!rst && out_valid && out_ready) begin
    if (bad) stops = stops + 1;
    if (whole) begin
      got = $fscanf(fd, "%d %d", wt, wk);
      if (got != 2 || wt !== $signed(told) || wk !== $signed(kind)) begin wrong = wrong + 1; if (wrong < 6) $display("точка %0d: в Anu %0d %0d, у схемі %0d %0d", dots, wt, wk, $signed(told), kind); end
      dots = dots + 1;
    end
  end
  initial begin
    fd = $fopen("sky.u8", "rb"); got = $fread(sky, fd); $fclose(fd);
    fd = $fopen("truth.txt", "r");
    repeat (4) @(negedge clk); rst = 0; @(posedge in_ready); @(negedge clk);
    for (f = 2; f < FRAMES; f = f + 1) for (n = 0; n < ROWS * 64; n = n + 1) if (n % 64 < COLS) for (q = 0; q < 9; q = q + 1) begin
      x = q % 3 * 64 + n % 64; y = q / 3 * 64 + n / 64; i = y * 192 + x;
      if (x >= 3 && x < 189 && y >= 3 && y < 189) for (r = 0; r < 7; r = r + 1) begin
        base = sky[(f-1)*36864 + i]; now = sky[f*36864 + i]; piece = q; row = r;
        for (c = 0; c < 7; c = c + 1) begin last[8*c +: 8] = sky[(f-1)*36864 + i + (r-3)*192 + c - 3]; older[8*c +: 8] = sky[(f-2)*36864 + i + (r-3)*192 + c - 3]; end
        in_valid = 1; asked = asked + 1; #1; while (!in_ready) begin @(negedge clk); #1; end @(negedge clk);
      end
    end
    in_valid = 0; repeat (60) @(negedge clk);
    got = $fscanf(fd, "%d %d", wt, wk);
    $display("точок %0d, хибних %0d, зупинок %0d, ще лишилося %0d, запитань %0d, тактів %0d", dots, wrong, stops, got == 2, asked, clocks);
    $finish;
  end
endmodule
