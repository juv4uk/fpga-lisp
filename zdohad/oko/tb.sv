`timescale 1ns/1ps
// Дає схемі справжні кадри й звіряє кожну відповідь із тим, що порахувала Anu.
module tb;
  logic clk = 0; always #10 clk = !clk;
  logic clear = 1, in_valid = 0; logic [5:0] in_slot = 0; logic [2:0] in_row = 0;
  logic [55:0] last, older; logic [7:0] base, now;
  wire out_valid, fault; wire signed [19:0] told; wire [5:0] kind;
  wire [7:0] seen;
  guess dut(.*);
  parameter int FRAMES = 4, ROWS = 64;
  byte unsigned sky [0:36864*32-1];
  int fd, got, bad = 0, dots = 0, wt, wk, i, n, q, x, y, c, f, clocks = 0;
  always @(posedge clk) clocks <= clocks + 1;
  always @(negedge clk) if (out_valid) begin
    got = $fscanf(fd, "%d %d", wt, wk);
    if (got != 2 || wt != told || wk != kind) begin
      bad = bad + 1; if (bad < 6) $display("точка %0d: треба %0d %0d, маємо %0d %0d", dots, wt, wk, told, kind);
    end
    dots = dots + 1;
  end
  initial begin
    fd = $fopen("sky.u8", "rb"); got = $fread(sky, fd); $fclose(fd);
    fd = $fopen("truth.txt", "r");
    for (i = 0; i < 126; i++) begin @(negedge clk); in_slot = i % 63; in_row = i % 7; end
    clear = 0;
    for (f = 2; f < FRAMES; f++) for (n = 0; n < ROWS * 64; n++) for (q = 0; q < 9; q++) for (int row = 0; row < 7; row++) begin
      @(negedge clk);
      x = q % 3 * 64 + n % 64; y = q / 3 * 64 + n / 64; i = y * 192 + x;
      in_slot = q * 7 + row; in_row = row;
      in_valid = x >= 3 && x < 189 && y >= 3 && y < 189;
      if (in_valid) begin
        base = sky[(f-1)*36864 + i]; now = sky[f*36864 + i];
        for (c = 0; c < 7; c++) begin
          last[8*c +: 8] = sky[(f-1)*36864 + i + (row-3)*192 + c - 3];
          older[8*c +: 8] = sky[(f-2)*36864 + i + (row-3)*192 + c - 3];
        end
      end
    end
    for (i = 0; i < 63; i++) begin @(negedge clk); in_valid = 0; in_slot = i; in_row = i % 7; end
    got = $fscanf(fd, "%d %d", wt, wk);
    $display("кадрів %0d, точок %0d, розбіжних %0d, зайвих у Anu %0d, не влізло %0d, тактів %0d",
      FRAMES - 2, dots, bad, got == 2, fault, clocks);
    $finish;
  end
endmodule
