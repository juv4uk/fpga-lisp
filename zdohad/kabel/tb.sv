`timescale 1ns/1ps
// Вигаданий комп'ютер: на кожній швидкості слухає 200 байтів і шле 200, один навмисно губить.
module tb;
  logic clk = 0; always #10 clk = !clk;
  logic rx = 1; wire tx;
  link #(.MS(50), .SLOT(3000)) d(.clk(clk), .uart_rx_in(rx), .uart_tx_out(tx));
  real T[0:7];
  function automatic logic [7:0] f(input logic [7:0] b); f = b * 5 + 113; endfunction
  task put(input logic [7:0] b, input real t);
    rx = 0; #(t); for (int i = 0; i < 8; i++) begin rx = b[i]; #(t); end rx = 1; #(t);
  endtask
  task take(output logic [7:0] b, input real t);
    @(negedge tx); #(t*1.5); for (int i = 0; i < 8; i++) begin b[i] = tx; if (i < 7) #(t); end #(t);
    if (!tx) $display("нема кінцевого біта");
  endtask
  logic [7:0] b, w; int bad; string s;
  task report; s = ""; do begin take(b, T[0]); if (b != 10) s = {s, string'(b)}; end while (b != 10); endtask
  initial begin
    T[0] = 8680.56; T[1] = 1000; T[2] = 666.667; T[3] = 500; T[4] = 333.333; T[5] = 250; T[6] = 166.667; T[7] = 125;
    #5000;
    for (int n = 0; n < 8; n++) begin
      bad = 0; w = 1; put(8'h40 + n, T[0]);
      for (int i = 0; i < (n == 0 ? 20 : 200); i++) begin take(b, T[n]); if (b != w) bad++; w = f(b); end
      wait (d.st == 4); #(T[0]*3); report; $write("%0d вниз: хибних %0d, %s | ", n, bad, s); #(T[0]*2);
      put(8'h50 + n, T[0]); #20000; w = 1;
      for (int i = 0; i < (n == 0 ? 20 : 200); i++) begin if (i != 10) put(w, T[n]); w = f(w); end
      report; $display("вгору: %s", s); #(T[0]*2);
    end
    $finish;
  end
  initial begin #400ms; $display("час вийшов"); $finish; end
endmodule
