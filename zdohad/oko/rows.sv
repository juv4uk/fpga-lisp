// Рядки неба: тримає для ока сім рядків околу з двох минулих кадрів і водить його по небу.
//
// Небо 192x192 поділене на 9 шматків; три смуги по 64 рядки йдуть разом. Для кожної смуги лежить 8 рядків:
// 7 читає око, у восьмий тим часом лягає наступний. Одне слово - 8 сусідніх точок.
// Окіл із 7 точок лежить в одному слові або в двох сусідніх, тому пам'ять читають двома входами.
// Коли вистачає одного слова (2 точки з кожних 8), другим входом пишуть нове небо.
//
// Рядки околу йдуть у порядку 3,0,1,2,4,5,6: середній перший, бо в ньому сама точка, від якої рахують решту.
// На суму порядок не впливає, лише ваги лежать у ньому ж.
module rows (
  input  logic clk, start,                 // start: новий кадр, старі рядки забути
  // нове слово: кадр (0 минулий, 1 позаминулий), смуга, рядок від початку смуги + 3 (0..69), слово 0..23
  input  logic wr_valid, output logic wr_ready,
  input  logic wr_frame, input logic [1:0] wr_band, input logic [6:0] wr_line, input logic [4:0] wr_word,
  input  logic [63:0] wr_data,
  input  logic [6:0] loaded,               // скільки рядків уже лежить у кожній смузі обох кадрів
  output logic [6:0] want,                 // рядки, старші за це число, ще не можна класти
  // до ока
  output logic out_valid, output logic [5:0] out_slot, output logic [2:0] out_row,
  output logic [55:0] last, older, output logic [7:0] base,
  output logic [11:0] out_n, output logic [3:0] out_q, output logic done
);
  logic [5:0] slot = 0; logic [2:0] row = 0; logic [1:0] qx = 0, qy = 0;
  logic [11:0] n = 0; logic run = 0, go = 0;
  logic [7:0] x, y, left; logic ok; logic [2:0] shift; logic [6:0] line; logic [2:0] off;
  assign x = {qx, n[5:0]}; assign y = {qy, n[11:6]};
  assign ok = go && x >= 3 && x < 189 && y >= 3 && y < 189;
  assign left = x - 8'd3; assign off = left[2:0];
  always_comb case (row) 3'd0: shift = 3; 3'd1: shift = 0; 3'd2: shift = 1; 3'd3: shift = 2; default: shift = row; endcase
  assign line = {1'b0, n[11:6]} + {4'd0, shift};
  // око на рядку r читає лінії r..r+6, тож класти можна до r+7
  assign want = {1'b0, n[11:6]} + 7'd8;

  // Коло з 63 тактів починають, лише коли всі потрібні рядки вже лежать.
  logic ready; assign ready = run && loaded >= {1'b0, n[11:6]} + 7'd7;
  initial done = 0;
  always_ff @(posedge clk) begin
    done <= 0;
    slot <= (slot == 62) ? 6'd0 : slot + 1;
    row <= (row == 6) ? 3'd0 : row + 1;
    if (row == 6) begin qx <= (qx == 2) ? 2'd0 : qx + 1; if (qx == 2) qy <= (qy == 2) ? 2'd0 : qy + 1; end
    if (slot == 62) begin
      if (go) begin
        n <= n + 1;
        if (n == 4095) begin run <= 0; go <= 0; done <= 1; end
        else if (n[5:0] == 63) go <= loaded >= {1'b0, n[11:6]} + 7'd8;
      end else go <= ready;
    end
    if (start) begin run <= 1; go <= 0; n <= 0; end
  end

  logic two; assign two = go && off > 1;   // потрібне й друге слово
  assign wr_ready = !two;
  logic [9:0] aa, ab;
  assign aa = {qy, line[2:0], left[7:3]};
  assign ab = two ? {qy, line[2:0], left[7:3] + 5'd1} : {wr_band, wr_line[2:0], wr_word};
  logic [63:0] a0, b0, a1, b1;
  // по 16 бітів: стільки дає один блок пам'яті з двома входами
  genvar g;
  generate for (g = 0; g < 4; g = g + 1) begin : part
    half h0(.clk, .aa, .ab, .we(wr_valid && !two && !wr_frame), .d(wr_data[16*g +: 16]), .qa(a0[16*g +: 16]), .qb(b0[16*g +: 16]));
    half h1(.clk, .aa, .ab, .we(wr_valid && !two && wr_frame), .d(wr_data[16*g +: 16]), .qa(a1[16*g +: 16]), .qb(b1[16*g +: 16]));
  end endgenerate

  logic ok1 = 0; logic [5:0] slot1 = 0; logic [2:0] row1 = 0, off1 = 0; logic [11:0] n1 = 0; logic [3:0] q1 = 0;
  logic [55:0] s0, s1; logic [7:0] keep;
  move m0(.w({b0, a0}), .by(off1), .s(s0));
  move m1(.w({b1, a1}), .by(off1), .s(s1));
  always_ff @(posedge clk) begin
    ok1 <= ok; slot1 <= slot; row1 <= row; off1 <= off; n1 <= n; q1 <= 4'(qy) * 4'd3 + 4'(qx);
    out_valid <= ok1; out_slot <= slot1; out_row <= row1; out_n <= n1; out_q <= q1;
    last <= s0; older <= s1;
    if (row1 == 0) keep <= s0[31:24];
  end
  assign base = (out_row == 0) ? last[31:24] : keep;
endmodule

// Один блок пам'яті: першим входом лише читають, другим читають або пишуть.
module half (input logic clk, input logic [9:0] aa, ab, input logic we, input logic [15:0] d,
             output logic [15:0] qa, qb);
  logic [15:0] m [0:1023] /* synthesis syn_ramstyle = "block_ram" */;
  always @(posedge clk) qa <= m[aa];
  always @(posedge clk) if (we) m[ab] <= d; else qb <= m[ab];
endmodule

// Сім байтів, починаючи з by. Зсув зразу на {by, 000} складач Gowin 1.9.12.04 не подужав.
module move (input logic [127:0] w, input logic [2:0] by, output logic [55:0] s);
  logic [87:0] a; logic [71:0] b;
  assign a = by[2] ? w[119:32] : w[87:0];
  assign b = by[1] ? a[87:16] : a[71:0];
  assign s = by[0] ? b[63:8] : b[55:0];
endmodule
