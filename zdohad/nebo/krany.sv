// Приймач і передавач. STEP = швидкість * 2^32 / 50 МГц; 3 000 000 біт/с це 257698038.
module kran_in #(parameter logic [31:0] STEP = 32'd257698038) (input logic clk, rx, output logic got, output logic [7:0] data);
  logic [2:0] sync = 3'b111; logic [31:0] phase = 0; logic [3:0] n = 0; logic busy = 0; logic [7:0] sh = 0;
  logic [32:0] next; assign next = {1'b0, phase} + {1'b0, STEP};
  initial got = 0;
  always_ff @(posedge clk) begin
    sync <= {sync[1:0], rx}; got <= 0;
    if (!busy) begin n <= 0; if (sync[2:1] == 2'b10) begin busy <= 1; phase <= 32'h8000_0000 + STEP; end end
    else begin
      phase <= next[31:0];
      if (next[32]) begin
        n <= n + 1;
        if (n == 0) begin if (sync[1]) busy <= 0; end
        else if (n <= 8) sh <= {sync[1], sh[7:1]};
        else begin busy <= 0; got <= sync[1]; data <= sh; end
      end
    end
  end
endmodule

module kran_out #(parameter logic [31:0] STEP = 32'd257698038) (input logic clk, load, input logic [7:0] data, output logic ready, tx);
  logic [31:0] phase = 0; logic [32:0] next; logic [3:0] left = 0; logic [9:0] sh = 10'h3ff;
  assign next = {1'b0, phase} + {1'b0, STEP}; assign ready = left == 0;
  initial tx = 1;
  always_ff @(posedge clk) begin
    tx <= ready ? 1'b1 : sh[0];
    if (ready) begin phase <= 0; if (load) begin sh <= {1'b1, data, 1'b0}; left <= 10; end end
    else begin phase <= next[31:0]; if (next[32]) begin sh <= {1'b1, sh[9:1]}; left <= left - 1; end end
  end
endmodule
