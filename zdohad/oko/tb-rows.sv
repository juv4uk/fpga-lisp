`timescale 1ns/1ps
// Уявна SDRAM кладе рядки, коли їй дозволено; кожен окіл звіряють із самим небом, а відповіді ока з Anu.
module tb;
  logic clk = 0; always #10 clk = !clk;
  logic start = 0, wr_valid = 0, wr_frame = 0; wire wr_ready; logic [1:0] wr_band; logic [6:0] wr_line; logic [4:0] wr_word;
  logic [63:0] wr_data; logic [6:0] loaded = 0; wire [6:0] want;
  wire v; wire [5:0] slot; wire [2:0] row; wire [55:0] last, older; wire [7:0] base; wire [11:0] n; wire [3:0] q; wire done;
  rows r(.clk, .start, .wr_valid, .wr_ready, .wr_frame, .wr_band, .wr_line, .wr_word, .wr_data, .loaded, .want,
         .out_valid(v), .out_slot(slot), .out_row(row), .last, .older, .base, .out_n(n), .out_q(q), .done);
  parameter int LAZY = 0;
  byte unsigned sky [0:36864*4-1];
  logic clear = 1; logic [7:0] now; wire ov, fault; wire signed [19:0] told; wire [5:0] kind;
  guess g(.clk, .clear, .in_valid(v), .in_slot(slot), .in_row(row), .last, .older, .base, .now,
          .out_valid(ov), .told, .kind, .fault);
  int fd, got, wt, wk, bad = 0, seen = 0, wrong = 0, beats = 0, clocks = 0;
  int px, py, pr, at, f = 2;
  always @(n or q or row) begin
    px = (q % 3) * 64 + n % 64; py = (q / 3) * 64 + n / 64; now = sky[f*36864 + py*192 + px];
    pr = row == 0 ? 3 : row < 4 ? row - 1 : row;
  end
  always @(negedge clk) begin
    clocks = clocks + 1;
    if (v) begin
      beats = beats + 1; at = (f-1)*36864 + (py + pr - 3)*192 + px - 3;
      for (int c = 0; c < 7; c++) if (last[8*c +: 8] != sky[at+c] || older[8*c +: 8] != sky[at-36864+c]) wrong = wrong + 1;
      if (base != sky[(f-1)*36864 + py*192 + px]) wrong = wrong + 1;
    end
    if (ov) begin
      got = $fscanf(fd, "%d %d", wt, wk); seen = seen + 1;
      if (got != 2 || wt != told || wk != kind) bad = bad + 1;
    end
  end
  int line, b, k, fr, yy;
  initial begin
    fd = $fopen("sky.u8", "rb"); got = $fread(sky, fd); $fclose(fd); fd = $fopen("truth.txt", "r");
    repeat (130) @(posedge clk); #1 clear = 0; start = 1; @(posedge clk); #1 start = 0;
    for (line = 0; line < 70; line++) begin
      while (line >= want) @(posedge clk);
      #1;
      for (b = 0; b < 3; b++) for (fr = 0; fr < 2; fr++) for (k = 0; k < 24; k++) begin
        yy = b*64 + line - 3;
        wr_valid = 1; wr_frame = fr; wr_band = b; wr_line = line; wr_word = k;
        for (int c = 0; c < 8; c++) wr_data[8*c +: 8] = (yy < 0 || yy > 191) ? 8'hxx : sky[(f-1-fr)*36864 + yy*192 + k*8 + c];
        #1; while (!wr_ready) begin @(posedge clk); #2; end
        @(posedge clk); #1 wr_valid = 0;
        repeat (LAZY) @(posedge clk); #1;
      end
      loaded = line + 1;
    end
    wait (done); repeat (80) @(posedge clk);
    $display("околів %0d, хибних точок околу %0d, відповідей %0d, розбіжних з Anu %0d, не влізло %0d, тактів %0d",
      beats / 7, wrong, seen, bad, fault, clocks);
    $finish;
  end
endmodule
