// Небо в пам'яті плати. Кадри 192x192 приходять кабелем один раз, а око проходить їх скільки треба.
//
// Наказ: літера й три числа по 2 байти, молодший перший.
//   L перший скільки 0        далі самі кадри. Відповідь: лічба прийнятих байтів.
//   R перший скільки проходи  око з порожніми вагами йде кадрами по колу; ваги між проходами лишаються.
// PART < 4608 лише для симулятора: кадр, коротший у кабелі.
// Відповідь, по рядку на прохід: літера, далі 16-ковими цифрами без пропусків
//   прохід 4, лічба 8, похибка 12, не влізло 1, такти 10.
// лічба = лічба * 5 + передбачення + рід, від початку наказу. похибка = сума |справжнє - передбачене| в 256-х за прохід.
module nebo #(parameter int START = 20_000, PART = 4608, parameter logic [31:0] STEP = 32'd257698038) (
  input logic clk, uart_rx_in, output logic uart_tx_out,
  output logic mem_clk, mem_cs, mem_ras, mem_cas, mem_we,
  output logic [1:0] mem_ba, mem_dqm, output logic [12:0] mem_a, inout wire [15:0] mem_dq
);
  logic [3:0] por = 0; logic rst_n;
  always_ff @(posedge clk) if (!(&por)) por <= por + 1'b1;
  assign rst_n = &por;

  logic rgot; logic [7:0] rdata;
  kran_in #(.STEP(STEP)) kin(.clk, .rx(uart_rx_in), .got(rgot), .data(rdata));

  logic m_go, m_we, m_ready, m_got; logic [22:0] m_at; logic [63:0] m_put; logic [1:0] m_n; logic [15:0] m_word;
  sdram #(.START(START)) mem(.clk, .rst_n, .go(m_go), .we(m_we), .at(m_at), .put(m_put), .ready(m_ready),
    .got(m_got), .got_n(m_n), .word(m_word),
    .mem_clk, .mem_cs, .mem_ras, .mem_cas, .mem_we, .mem_ba, .mem_dqm, .mem_a, .mem_dq);

  typedef enum logic [3:0] {IDLE, ARGS, LOAD, LAST, CLEAN, PASS, FRAME, SKY, TAIL, TELL} state_t;
  state_t st = IDLE;
  logic [7:0] cmd = 0; logic [2:0] k = 0; logic [47:0] arg = 0;
  logic [15:0] first, many, passes; assign first = arg[15:0]; assign many = arg[31:16]; assign passes = arg[47:32];
  logic [15:0] frame = 0, turn = 0;
  logic [7:0] rest = 0;
  logic [31:0] sum = 0; logic [47:0] miss = 0; logic [39:0] clocks = 0;
  logic start = 0, clear = 1, done;

  // ---- з кабелю в пам'ять ----
  logic [63:0] eight = 0; logic [2:0] e = 0; logic w_go = 0; logic [63:0] w_put = 0; logic [22:0] w_at = 0; logic [12:0] w_n = 0;

  // ---- з пам'яті до ока ----
  logic [22:0] b0 = 0, b1 = 0, b2 = 0;     // де починаються кадри: нинішній, минулий, позаминулий
  logic [6:0] line = 0; logic [1:0] band = 0, part = 0; logic [4:0] word = 0;  // part: 0 нинішній, 1 минулий, 2 позаминулий
  logic [1:0] think = 0; logic run = 0;
  logic [7:0] y = 0; logic [22:0] row_at = 0;
  logic [6:0] want, loaded = 0;
  logic f_go, room;
  logic tag_now = 0; logic [7:0] tag = 0;
  assign f_go = run && think == 3 && room && line < want;
  assign m_go = w_go || f_go; assign m_we = w_go;
  assign m_at = w_go ? w_at : row_at + 23'(word); assign m_put = w_put;
  always_ff @(posedge clk) begin
    if (start) begin run <= 1; line <= 0; band <= 0; part <= 1; word <= 0; think <= 0; end
    else if (run) begin
      if (think != 3) think <= think + 1;
      y <= {band, 6'd0} + 8'(line) - (part == 0 ? 8'd6 : 8'd3);
      row_at <= (part == 0 ? b0 : part == 1 ? b1 : b2) + {11'd0, y, 4'd0} + {12'd0, y, 3'd0};
      if (f_go && m_ready) begin
        tag_now <= part == 0; tag <= {line[0], band, word};
        word <= word + 1;
        if (word == 23) begin
          word <= 0; think <= 0; part <= part + 1;
          if (part == 2) begin
            part <= (line >= 6) ? 2'd0 : 2'd1; band <= band + 1;
            if (band == 2) begin
              band <= 0; line <= line + 1; part <= (line >= 5) ? 2'd0 : 2'd1;
              if (line == 69) run <= 0;
            end
          end
        end
      end
    end
  end

  // черга: рядки неба приймають не завжди, до 378 тактів поспіль зайняті
  (* syn_ramstyle = "registers" *) logic [63:0] q_ram [0:31];
  logic [63:0] q_out; logic [47:0] hold = 0; logic [6:0] wp = 0, rp = 0; logic [6:0] rp_n, used; logic have = 0, take;
  logic q_we; assign q_we = m_got && m_n == 3 && !tag_now;
  assign rp_n = rp + 7'(take); assign used = wp - rp;
  always_ff @(posedge clk) begin
    if (m_got) hold <= {m_word, hold[47:16]};
    if (q_we) q_ram[wp[4:0]] <= {m_word, hold};
  end
  always_ff @(posedge clk) q_out <= q_ram[rp_n[4:0]];
  always_ff @(posedge clk) begin
    room <= used < 28;
    if (q_we) wp <= wp + 1;
    rp <= rp_n; have <= wp != rp_n;
    if (start) begin wp <= 0; rp <= 0; have <= 0; end
  end

  logic [4:0] dk = 0; logic df = 0; logic [1:0] db = 0; logic [6:0] dl = 0; logic wr_ready;
  assign take = have && wr_ready;
  always_ff @(posedge clk)
    if (start) begin dk <= 0; df <= 0; db <= 0; dl <= 0; loaded <= 0; end
    else if (take) begin
      dk <= dk + 1;
      if (dk == 23) begin
        dk <= 0; df <= !df;
        if (df) begin db <= db + 1; if (db == 2) begin db <= 0; dl <= dl + 1; loaded <= dl + 1; end end
      end
    end

  logic v; logic [5:0] slot; logic [2:0] row; logic [55:0] last, older; logic [7:0] base; logic [11:0] n; logic [3:0] q;
  rows r(.clk, .start, .wr_valid(have), .wr_ready, .wr_frame(df), .wr_band(db), .wr_line(dl), .wr_word(dk), .wr_data(q_out),
         .loaded, .want, .out_valid(v), .out_slot(slot), .out_row(row), .last, .older, .base, .out_n(n), .out_q(q), .done);

  // нинішній кадр: два рядки в кожній із трьох смуг, один читають, другий лягає
  (* syn_ramstyle = "block_ram" *) logic [15:0] now_ram [0:1023];
  logic [15:0] now2; logic odd = 0; logic [1:0] qx, qy;
  always_comb begin
    qy = (q >= 6) ? 2'd2 : (q >= 3) ? 2'd1 : 2'd0; qx = 2'(q - 4'(qy) * 4'd3);
  end
  always_ff @(posedge clk) if (m_got && tag_now) now_ram[{tag, m_n}] <= m_word;
  always_ff @(posedge clk) begin now2 <= now_ram[{n[6], qy, qx, n[5:1]}]; odd <= n[0]; end

  logic ov, fault; logic signed [19:0] told; logic [5:0] kind; logic [7:0] seen;
`ifdef OKO_ANU
  // Око складено з eye.anu транслятором pipe.anu. Запитання йдуть без зупинок, тож якби воно не встигло
  // взяти хоч одне, fault лишиться 1, як і тоді, коли Anu зупинилася б.
  logic e_ready, e_valid, e_bad, e_whole; logic [63:0] e_told, e_kind;
  pipe eye(.clk, .rst(clear), .in_valid(v), .in_ready(e_ready), .in_tag(16'd0), .in_last(last), .in_older(older), .in_base(base),
           .in_now(odd ? now2[15:8] : now2[7:0]), .in_piece({4'd0, q}), .in_row({5'd0, row}),
           .out_valid(e_valid), .out_ready(1'b1), .out_tag(), .out_bad(e_bad), .out_told(e_told), .out_kind(e_kind), .out_seen(seen), .out_whole(e_whole));
  assign ov = e_valid && e_whole; assign told = e_told[19:0]; assign kind = e_kind[5:0];
  initial fault = 0;
  always_ff @(posedge clk) if (clear) fault <= 0; else if ((v && !e_ready) || (e_valid && e_bad)) fault <= 1;
`else
  guess eye(.clk, .clear, .in_valid(v), .in_slot(slot), .in_row(row), .last, .older, .base, .now(odd ? now2[15:8] : now2[7:0]),
            .out_valid(ov), .told, .kind, .seen, .fault);
`endif

  logic add = 0, add2 = 0; logic [31:0] bit32 = 0; logic signed [20:0] err = 0; logic [20:0] size = 0;

  // ---- відповідь ----
  logic t_load, t_ready; logic [7:0] t_data; logic [5:0] at = 0; logic [139:0] text = 0;
  function automatic logic [7:0] hex(input logic [3:0] d); hex = (d < 10) ? 8'd48 + {4'd0, d} : 8'd55 + {4'd0, d}; endfunction
  assign t_load = st == TELL; assign t_data = at == 0 ? cmd : at == 36 ? 8'd10 : hex(text[139:136]);
  kran_out #(.STEP(STEP)) kout(.clk, .load(t_load), .data(t_data), .ready(t_ready), .tx(uart_tx_out));

  always_ff @(posedge clk) begin
    start <= 0; clocks <= clocks + 1;
    add <= ov; bit32 <= 32'(told) + {26'd0, kind}; err <= $signed({1'b0, seen, 8'd0}) - 21'(told);
    add2 <= add; size <= err[20] ? 21'(-err) : err;
    if (add) sum <= {sum[29:0], 2'b00} + sum + bit32;
    if (add2) miss <= miss + 48'(size);
    if (w_go && m_ready) begin w_go <= 0; w_at <= w_at + 1; end
    case (st)
      IDLE: begin
        clear <= 1; k <= 0;
        if (rgot && (rdata == "L" || rdata == "R")) begin cmd <= rdata; st <= ARGS; end
      end
      ARGS: if (rgot) begin
        arg <= {rdata, arg[47:8]}; k <= k + 1;
        if (k == 5) begin
          sum <= 0; miss <= 0; clocks <= 0; turn <= 0; frame <= 0; rest <= 0; e <= 0; w_n <= 0;
          if (cmd == "L") st <= LOAD; else st <= CLEAN;
        end
      end
      LOAD: begin
        if (rest != 1) begin rest <= 1; w_at <= {first[10:0], 12'd0} + {3'd0, first[10:0], 9'd0}; end
        if (rgot) begin
          clocks <= 0; sum <= {sum[29:0], 2'b00} + sum + 32'(rdata); eight <= {rdata, eight[63:8]}; e <= e + 1;
          if (e == 7) begin
            w_put <= {rdata, eight[63:8]}; w_go <= 1; w_n <= w_n + 1;
            if (w_n == 13'(PART - 1)) begin w_n <= 0; frame <= frame + 1; if (frame + 1 == many) st <= LAST; end
          end
        end
        // Секунда тиші: кабель щось загубив. Відповідь усе одно вийде, з іншою лічбою.
        if (clocks == 40'd50_000_000) st <= LAST;
      end
      LAST: if (!w_go) begin text <= {frame, sum, miss, 4'd0, clocks}; at <= 0; st <= TELL; end
      CLEAN: begin rest <= rest + 1; if (rest == 200) begin clear <= 0; st <= PASS; end end
      PASS: begin
        frame <= 2; miss <= 0; rest <= 0;
        b2 <= {first[10:0], 12'd0} + {3'd0, first[10:0], 9'd0};
        b1 <= {first[10:0], 12'd0} + {3'd0, first[10:0], 9'd0} + 23'd4608;
        b0 <= {first[10:0], 12'd0} + {3'd0, first[10:0], 9'd0} + 23'd9216;
        st <= FRAME;
      end
      FRAME: begin start <= 1; st <= SKY; end
      SKY: if (done) begin
        frame <= frame + 1; b0 <= b0 + 23'd4608; b1 <= b0; b2 <= b1;
        if (frame + 1 >= many) st <= TAIL; else st <= FRAME;
      end
      TAIL: begin                          // останні відповіді ще в дорозі
        rest <= rest + 1;
        if (rest == 100) begin text <= {turn, sum, miss, 3'd0, fault, clocks}; at <= 0; turn <= turn + 1; st <= TELL; end
      end
      TELL: if (t_ready) begin
        at <= at + 1; if (at != 0) text <= {text[135:0], 4'd0};
        if (at == 36) begin if (cmd == "R" && turn < passes) st <= PASS; else st <= IDLE; end
      end
      default: st <= IDLE;
    endcase
  end
endmodule
