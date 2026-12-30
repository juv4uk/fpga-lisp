`timescale 1ns/1ps
module chip #(parameter int MISSING=0, STUCK=0, ALIAS=0) (input clk, sel, ras, cas, we, input [1:0] ba, input [12:0] a, inout [15:0] dq);
  reg [15:0] m [0:(1<<16)-1]; reg [12:0] row [0:3]; reg open [0:3]; reg mode=0; integer refresh=0;
  reg [15:0] p1, p2; reg v1=0, v2=0; reg [15:0] q; reg qv=0; integer bad=0; realtime la=0, lr=0;
  wire [15:0] at = {ba, row[ba][4:0], (ALIAS ? 1'b0 : a[8]), a[7:0]};
  initial for (int i=0;i<4;i++) open[i]=0;
  assign dq = qv ? q : 16'hzzzz;
  always @(posedge clk) begin
    // latency 2: the word of a READ taken at edge T stands from T+20+6 to T+40+3
    if (v1) begin fork begin #6 q = p1; qv = 1; end join_none end
    else if (qv) begin fork begin #3 qv = 0; end join_none end
    v1 <= 0;
    if (sel && !MISSING) case ({ras,cas,we})
      3'b000: mode <= (a[6:4]==2 && a[2:0]==0);
      3'b001: begin refresh++; for (int i=0;i<4;i++) if (open[i]) bad++; if ($realtime-lr < 60) bad++; lr = $realtime; end
      3'b010: for (int i=0;i<4;i++) if (a[10]) open[i]=0;
      3'b011: begin if (open[ba]||!mode||$realtime-la<60||$realtime-lr<60) bad++; row[ba]=a; open[ba]=1; la=$realtime; end
      3'b100: begin if (!open[ba]||$realtime-la<20) bad++; if (^dq===1'bx) bad++; m[at] = dq; if (a[10]) open[ba]=0; end
      3'b101: begin if (!open[ba]||$realtime-la<20) bad++; p1 <= m[at] | (STUCK ? 16'h0010 : 0); v1 <= 1; if (a[10]) open[ba]=0; end
      default: ;
    endcase
  end
endmodule
module tb;
  parameter int M0=0,M1=0,S1=0,A0=0;
  reg clk=0; always #10 clk=~clk;
  wire tx,mc,cs,ras,cas,we; wire [1:0] ba,dqm; wire [12:0] a; wire [15:0] dq; pullup pu[15:0](dq);
  memtest #(.ADDRESS(12),.START(200),.SECOND(400000)) t(clk,tx,mc,cs,ras,cas,we,ba,dqm,a,dq);
  wire #3 mcd = mc;
  chip #(.MISSING(M0),.ALIAS(A0)) c0(mcd,!cs,ras,cas,we,ba,a,dq);
  chip #(.MISSING(M1),.STUCK(S1)) c1(mcd,cs,ras,cas,we,ba,a,dq);
  reg [7:0] ch; string line="";
  always begin @(negedge tx); #(8680*1.5); for(int i=0;i<8;i++) begin ch[i]=tx; #8680; end
    if (ch==10) begin $display("%s | broken rules %0d %0d refreshes %0d %0d", line, c0.bad, c1.bad, c0.refresh, c1.refresh); if (line[0]=="D") $finish; line=""; end else if (ch!=13) line={line,string'(ch)}; end
  initial #60000000 begin $display("too long %s", line); $finish; end
endmodule
