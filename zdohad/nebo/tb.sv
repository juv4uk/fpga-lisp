`timescale 1ns/1ps
// Дві уявні мікросхеми з пачками по 4 слова. Вони рахують і порушення часів, bad має бути 0.
module chip (input clk, sel, ras, cas, we, input [1:0] ba, input [12:0] a, inout [15:0] dq);
  reg [15:0] m [0:(1<<18)-1]; reg [12:0] row [0:3]; reg open [0:3]; reg mode = 0; integer refresh = 0, bad = 0;
  realtime la = 0, lr = 0, free [0:3]; realtime worst = 0;
  reg [15:0] w; integer left = 0; reg wr = 0; reg [17:0] at; reg [1:0] bank; reg [15:0] q; reg qv = 0; reg [2:0] rl = 0;
  initial for (int i = 0; i < 4; i++) begin open[i] = 0; free[i] = 0; end
  assign dq = qv ? q : 16'hzzzz;
  task shut(input [1:0] b, input realtime t); open[b] = 0; free[b] = $realtime + t; endtask
  always @(posedge clk) begin
    // затримка 2: слово READ, взятого в T, стоїть від T+20+6 до T+40+3
    if (left > 0 && !wr) begin
      w = m[at]; fork begin #6 q = w; qv = 1; end join_none
      at[1:0] = at[1:0] + 1; left = left - 1; if (left == 0) shut(bank, 20);
    end else if (qv) fork begin #3 qv = 0; end join_none
    if (left > 0 && wr) begin
      if (^dq === 1'bx) bad++; m[at] = dq; at[1:0] = at[1:0] + 1; left = left - 1; if (left == 0) shut(bank, 35);
    end
    if (sel) case ({ras, cas, we})
      3'b000: mode <= (a[6:4] == 2 && a[2:0] == 2);
      3'b001: begin refresh++; for (int i = 0; i < 4; i++) if (open[i] || $realtime < free[i]) bad++; if ($realtime - lr < 60) bad++;
              if (mode && $realtime - lr > worst) worst = $realtime - lr; lr = $realtime; end
      3'b010: for (int i = 0; i < 4; i++) if (a[10]) open[i] = 0;
      3'b011: begin if (open[ba] || !mode || $realtime < free[ba] || $realtime - la < 60 || $realtime - lr < 60) bad++;
              row[ba] = a; open[ba] = 1; la = $realtime; end
      3'b100, 3'b101: begin
        if (!open[ba] || $realtime - la < 20 || left != 0 || !a[10] || a[1:0] != 0) bad++;
        wr = !we; bank = ba; at = {row[ba][6:0], ba, a[8:0]}; left = 4;
        if (wr) begin if (^dq === 1'bx) bad++; m[at] = dq; at[1:0] = 1; left = 3; end
      end
      default: ;
    endcase
  end
endmodule

module tb;
  parameter int FRAMES = 4, PASSES = 1;       // кабелем ідуть лише перші 512 байтів кожного кадру, решту кладуть зразу
  localparam logic [31:0] STEP = 32'h4000_0000; localparam real BIT = 80;  // у симуляторі 4 такти на біт
  logic clk = 0; always #10 clk = !clk;
  logic rx = 1; wire tx, mc, cs, ras, cas, we; wire [1:0] ba, dqm; wire [12:0] a; wire [15:0] dq; pullup pu[15:0](dq);
  nebo #(.START(200), .PART(64), .STEP(STEP)) t(clk, rx, tx, mc, cs, ras, cas, we, ba, dqm, a, dq);
  wire #3 mcd = mc;
  chip c0(mcd, !cs, ras, cas, we, ba, a, dq);
  chip c1(mcd, cs, ras, cas, we, ba, a, dq);
  byte unsigned sky [0:36864*8-1]; byte unsigned ch; string line = ""; int fd, got, lines = 0, lost = 0;
  always begin
    @(negedge tx); #(BIT * 1.5); for (int i = 0; i < 8; i++) begin ch[i] = tx; #BIT; end
    if (ch == 10) begin $display("%s", line); line = ""; lines++; end else line = {line, string'(ch)};
  end
  task send(input [7:0] b); rx = 0; #BIT; for (int i = 0; i < 8; i++) begin rx = b[i]; #BIT; end rx = 1; #BIT; endtask
  task order(input [7:0] c, input [15:0] x, y, z);
    send(c); send(x[7:0]); send(x[15:8]); send(y[7:0]); send(y[15:8]); send(z[7:0]); send(z[15:8]);
  endtask
  initial begin
    fd = $fopen("sky.u8", "rb"); got = $fread(sky, fd); $fclose(fd);
    #20000;
    // кожен кадр окремим наказом: лягає на своє місце
    for (int f = 0; f < FRAMES; f++) begin
      order("L", f, 1, 0); for (int i = 0; i < 512; i++) send(sky[f * 36864 + i]);
      wait (lines == f + 1); #1000;
    end
    for (int f = 0; f < FRAMES; f++) for (int i = 0; i < 18432; i++) begin
      if (i < 256) begin if (c0.m[f * 18432 + i] !== {sky[f * 36864 + 2 * i + 1], sky[f * 36864 + 2 * i]}) lost++; end
      else c0.m[f * 18432 + i] = {sky[f * 36864 + 2 * i + 1], sky[f * 36864 + 2 * i]};
    end
    $display("хибних слів після кабелю %0d", lost);
    order("R", 0, FRAMES, PASSES);
    wait (lines == FRAMES + PASSES);
    $display("порушень часу %0d %0d, оновлень %0d %0d, найдовше без оновлення %0t", c0.bad, c1.bad, c0.refresh, c1.refresh, c0.worst);
    $finish;
  end
endmodule
