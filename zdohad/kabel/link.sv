// Міра зв'язку з комп'ютером. На 115200 чекає один байт: 4n = "шли", 5n = "приймай",
// n - швидкість із таблиці. Потім вертається на 115200 і звітує, скільки байтів і помилок.
module link #(parameter int MS = 50_000, parameter int SLOT = 2000)
  (input logic clk, input logic uart_rx_in, output logic uart_tx_out);

  // крок = швидкість * 2^32 / 50 МГц
  function automatic logic [31:0] pace(input logic [2:0] n);
    case (n)
      3'd0: pace = 32'd9895605;    // 115200
      3'd1: pace = 32'd85899346;   // 1 000 000
      3'd2: pace = 32'd128849019;  // 1 500 000
      3'd3: pace = 32'd171798692;  // 2 000 000
      3'd4: pace = 32'd257698038;  // 3 000 000
      3'd5: pace = 32'd343597384;  // 4 000 000
      3'd6: pace = 32'd515396076;  // 6 000 000
      default: pace = 32'd687194767; // 8 000 000
    endcase
  endfunction
  // Наступний байт виходить із попереднього, тому після втрати лік сам відновлюється.
  function automatic logic [7:0] after(input logic [7:0] b);
    after = {b[5:0], 2'b00} + b + 8'd113;
  endfunction
  function automatic logic [7:0] hex(input logic [3:0] d);
    hex = (d < 10) ? 8'd48 + {4'd0, d} : 8'd55 + {4'd0, d};
  endfunction

  logic [2:0] rate = 0;
  logic [31:0] step = 32'd9895605;
  always_ff @(posedge clk) step <= pace(rate);

  // приймач
  logic [2:0] sync = 3'b111;
  logic [31:0] rphase = 0;
  logic [3:0] rbit = 0;
  logic rbusy = 0, got = 0, frame = 0;
  logic [7:0] rsh = 0, rdata = 0;
  logic [32:0] rnext;
  assign rnext = {1'b0, rphase} + {1'b0, step};
  always_ff @(posedge clk) begin
    sync <= {sync[1:0], uart_rx_in};
    got <= 0; frame <= 0;
    if (!rbusy) begin
      rphase <= 32'h8000_0000; rbit <= 0;
      if (sync[2:1] == 2'b10) begin rbusy <= 1; rphase <= 32'h8000_0000 + step; end
    end else begin
      rphase <= rnext[31:0];
      if (rnext[32]) begin
        rbit <= rbit + 1;
        if (rbit == 0) begin if (sync[1]) rbusy <= 0; end
        else if (rbit <= 8) rsh <= {sync[1], rsh[7:1]};
        else begin rbusy <= 0; got <= sync[1]; frame <= !sync[1]; rdata <= rsh; end
      end
    end
  end

  // передавач
  logic [31:0] tphase = 0;
  logic [32:0] tnext;
  logic [3:0] tleft = 0;
  logic [9:0] tsh = 10'h3ff;
  logic load, ready;
  logic [7:0] tdata;
  assign tnext = {1'b0, tphase} + {1'b0, step};
  assign ready = (tleft == 0) || (tleft == 1 && tnext[32]);
  initial uart_tx_out = 1;
  always_ff @(posedge clk) begin
    uart_tx_out <= (tleft == 0) ? 1'b1 : tsh[0];
    if (tleft != 0) begin
      tphase <= tnext[31:0];
      if (tnext[32]) begin tsh <= {1'b1, tsh[9:1]}; tleft <= tleft - 1; end
    end else tphase <= 0;
    if (ready && load) begin tsh <= {1'b1, tdata, 1'b0}; tleft <= 10; end
  end

  typedef enum logic [2:0] {IDLE, GAP1, DOWN, UP, GAP2, TELL} state_t;
  state_t st = IDLE;
  logic [15:0] tick = 0;
  logic [13:0] ms = 0, quiet = 0;
  logic up = 0, some = 0;
  logic [31:0] count = 0, wrong = 0;
  logic [7:0] seq = 8'd1, want = 8'd1;
  logic [4:0] at = 0;
  logic beat;
  assign beat = (tick == MS - 1);
  always_comb begin
    load = (st == DOWN) || (st == TELL);
    tdata = seq;
    if (st == TELL) begin
      if (at == 0) tdata = up ? "U" : "D";
      else if (at == 1 || at == 10) tdata = " ";
      else if (at < 10) tdata = hex(count[(9 - at) * 4 +: 4]);
      else if (at < 19) tdata = hex(wrong[(18 - at) * 4 +: 4]);
      else tdata = 8'd10;
    end
  end
  always_ff @(posedge clk) begin
    tick <= beat ? 16'd0 : tick + 1;
    if (beat) begin ms <= ms + 1; quiet <= quiet + 1; end
    case (st)
      IDLE: if (got && rdata[7:5] == 3'b010 && !rdata[3]) begin
        up <= rdata[4]; rate <= rdata[2:0]; count <= 0; wrong <= 0; seq <= 1;
        some <= 0; ms <= 0; quiet <= 0; tick <= 0;
        if (rdata[4]) st <= UP; else st <= GAP1;
      end
      GAP1: if (ms == 100) begin ms <= 0; st <= DOWN; end
      DOWN: begin
        if (ready) begin seq <= after(seq); count <= count + 1; end
        if (ms == SLOT) begin ms <= 0; st <= GAP2; end
      end
      UP: begin
        if (got) begin
          count <= count + 1; want <= after(rdata); some <= 1; quiet <= 0;
          if (some && rdata != want) wrong <= wrong + 1;
        end
        if (frame) begin wrong <= wrong + 1; quiet <= 0; end
        if ((some && quiet >= 500) || ms == 14'd9000) begin ms <= 0; st <= GAP2; end
      end
      GAP2: begin
        if (ms == 5) rate <= 0;
        if (ms == 400) begin at <= 0; st <= TELL; end
      end
      TELL: if (ready) begin at <= at + 1; if (at == 19) st <= IDLE; end
      default: st <= IDLE;
    endcase
  end
endmodule
