// Око Здогаду: передбачає точку неба й учиться на ній, біт у біт як point() у next.anu.
//
// Щотакту входить один рядок околу: 7 точок з минулого кадру й 7 з позаминулого. Сім рядків - одна точка.
// Дев'ять шматків неба йдуть по черзі, тож до ваг шматка вертаємося аж через 63 такти, а оновлені вони за 46.
// in_slot = шматок * 7 + рядок, біжить 0..62 без зупинок; де точки нема, in_valid = 0.
//
// Усі ділення обрізають до нуля, як "/" в Anu. Коли число не влазить, fault лишається 1:
// тоді відповіді не вірити, хай рахує комп'ютер. Схема або дає ті самі біти, або каже "не можу".
module guess #(parameter int W = 23) (
  input  logic clk, clear,                 // clear тримати 64 такти: ваги стають нулями
  input  logic in_valid,
  input  logic [5:0] in_slot,
  input  logic [2:0] in_row,
  input  logic [55:0] last, older,         // точка c у бітах 8c+7 : 8c
  input  logic [7:0] base, now,
  output logic out_valid,
  output logic signed [19:0] told,         // у 256-х частках яскравості
  output logic [5:0] kind,
  output logic [7:0] seen,                 // справжня яскравість тієї ж точки
  output logic fault
);
  localparam int N = 14;
  localparam int END = 45;

  // Прапорці йдуть поруч із числами: v[k], r[k], s[k] - те, що ввійшло k тактів тому.
  logic [END:1] vq = 0; logic [3*END-1:0] rq = 0; logic [6*END-1:0] sq0 = 0;
  wire [END:0] v; wire [END:0][2:0] r; wire [END:0][5:0] s;
  assign v = {vq, in_valid};
  assign r = {rq, in_row};
  assign s = {sq0, in_slot};
  genvar g;
  always_ff @(posedge clk) begin
    vq <= clear ? '0 : v[END-1:0]; rq <= {rq[3*END-4:0], in_row}; sq0 <= {sq0[6*END-7:0], in_slot};
  end

  logic we; logic [5:0] wa;
  always_comb begin we = clear || v[END]; wa = clear ? in_slot : s[END]; end

  // ---- 14 однакових смуг ----
  logic signed [35:0] p2 [N];
  logic [15:0] q2 [N];
  logic signed [27:0] gain = 0;
  logic [N-1:0] over;
  // відхилення чекають на свою помилку 41 такт, усі 14 поруч
  (* syn_ramstyle = "block_ram" *) logic [9*N-1:0] d_ram [0:63];
  // ваги двічі: одну копію читає передбачення, другу навчання
  (* syn_ramstyle = "block_ram" *) logic [W*N-1:0] wa_ram [0:63];
  (* syn_ramstyle = "block_ram" *) logic [W*N-1:0] wb_ram [0:63];
  logic [9*N-1:0] d_in, d_out;
  logic [W*N-1:0] w_in, wa_out, wb_out;
  always_ff @(posedge clk) begin d_ram[s[1]] <= d_in; d_out <= d_ram[s[41]]; end
  always_ff @(posedge clk) begin wa_out <= wa_ram[s[0]]; if (we) wa_ram[wa] <= w_in; end
  always_ff @(posedge clk) begin wb_out <= wb_ram[s[43]]; if (we) wb_ram[wa] <= w_in; end
  generate for (g = 0; g < N; g = g + 1) begin : lane
    logic signed [8:0] d1, d42;
    assign d_in[9*g +: 9] = d1;
    assign d42 = d_out[9*g +: 9];
    logic signed [W-1:0] w1, w44, n45;
    assign w1 = wa_out[W*g +: W];
    assign w44 = wb_out[W*g +: W];
    assign w_in[W*g +: W] = clear ? '0 : n45;
    logic signed [36:0] m43;
    logic signed [20:0] t44;
    logic signed [W:0] sum45;
    logic [7:0] pix;
    if (g < 7) begin : a assign pix = last[8*g +: 8]; end
    else begin : b assign pix = older[8*(g-7) +: 8]; end
    assign sum45 = w44 + t44;
    always_ff @(posedge clk) begin
      // передбачення
      d1 <= $signed({1'b0, pix}) - $signed({1'b0, base});
      p2[g] <= d1 * w1;
      q2[g] <= d1 * d1;
      // навчання, через 41 такт
      m43 <= d42 * $signed(gain[26:0]);
      t44 <= $signed(m43[36:16]) + $signed({1'b0, m43[36] && m43[15:0] != 0}); // до нуля
      n45 <= sum45[W-1:0];
      over[g] <= v[44] && (sum45[W] != sum45[W-1]);
    end
  end endgenerate

  // ---- сума семи рядків ----
  logic signed [38:0] a3, b3; logic signed [39:0] a4; logic signed [42:0] acc = 0;
  logic [18:0] c3, d3; logic [19:0] c4; logic [22:0] sq = 0;
  logic [7:0] base1, base2, base3, base4, base5, now1, now2, now3, now4, now5, now6;
  always_ff @(posedge clk) begin
    a3 <= p2[0] + p2[1] + p2[2] + p2[3] + p2[4] + p2[5] + p2[6];
    b3 <= p2[7] + p2[8] + p2[9] + p2[10] + p2[11] + p2[12] + p2[13];
    c3 <= q2[0] + q2[1] + q2[2] + q2[3] + q2[4] + q2[5] + q2[6];
    d3 <= q2[7] + q2[8] + q2[9] + q2[10] + q2[11] + q2[12] + q2[13];
    a4 <= a3 + b3;
    c4 <= c3 + d3;
    acc <= (r[4] == 0) ? 43'(a4) : acc + a4;
    sq  <= (r[4] == 0) ? 23'(c4) : sq + c4;
    base1 <= base; base2 <= base1; base3 <= base2; base4 <= base3; base5 <= base4;
    now1 <= now; now2 <= now1; now3 <= now2; now4 <= now3; now5 <= now4;
  end

  // ---- передбачення й помилка ----
  logic signed [42:0] cut;
  logic signed [31:0] full;
  logic [22:0] size6, size7;
  logic signed [20:0] err7;
  logic far6 = 0, far7 = 0;
  assign cut = (acc + (acc[42] ? 43'sd4095 : 43'sd0)) >>> 12;
  assign full = cut[31:0] + $signed({1'b0, base5, 8'd0});
  assign seen = now6;
  assign out_valid = v[6] && r[6] == 6;
  always_ff @(posedge clk) begin
    if (r[5] == 6) begin
      told <= full[19:0]; size6 <= 23'd16384 + sq; now6 <= now5;
      far6 <= v[5] && (full > 32'sd262143 || full < -32'sd262143);
    end
    if (r[6] == 6) begin
      err7 <= $signed({1'b0, now6, 8'd0}) - told; size7 <= size6; far7 <= far6;
    end
  end
  logic signed [20:0] neg7; logic [20:0] mag7;
  assign neg7 = -err7;
  assign mag7 = err7[20] ? neg7 : err7;

  // Рід околу: двічі місце найстаршого біта, і ще один, коли наступний біт теж 1.
  always_comb begin
    kind = 0;
    for (int b = 1; b < 23; b++) if (size6[b]) kind = 6'(2 * (b - 1)) + 6'(size6[b-1]);
  end

  // ---- одне ділення на точку: gain = err * 2^22 / size ----
  // Чотири ланки по 7 бітів; кожна має на точку рівно 7 тактів.
  logic [3:0][22:0] rem, den;
  logic [3:0][5:0] low;
  logic [3:0][27:0] quo;
  logic [3:0] sgn;
  logic [3:0][22:0] rem_n; logic [3:0][27:0] quo_n; logic [3:0][5:0] low_n;
  generate for (g = 0; g < 4; g = g + 1) begin : link
    logic [23:0] up, less;
    assign up = {rem[g], low[g][5]};
    assign less = up - {1'b0, den[g]};
    assign rem_n[g] = less[23] ? up[22:0] : less[22:0];
    assign quo_n[g] = {quo[g][26:0], !less[23]};
    assign low_n[g] = {low[g][4:0], 1'b0};
    always_ff @(posedge clk) begin
      if (r[7] != 6) begin rem[g] <= rem_n[g]; quo[g] <= quo_n[g]; low[g] <= low_n[g]; end
      else if (g == 0) begin
        rem[0] <= 23'(mag7[17:6]); low[0] <= mag7[5:0]; quo[0] <= 0; den[0] <= size7; sgn[0] <= err7[20];
      end else begin
        rem[g] <= rem_n[g-1]; low[g] <= low_n[g-1]; quo[g] <= quo_n[g-1]; den[g] <= den[g-1]; sgn[g] <= sgn[g-1];
      end
    end
  end endgenerate
  always_ff @(posedge clk) if (r[7] == 6) gain <= sgn[3] ? -$signed(quo_n[3]) : $signed(quo_n[3]);

  initial fault = 0;
  always_ff @(posedge clk)
    if (clear) fault <= 0;
    else if (|over || (v[6] && r[6] == 6 && far6) || (v[7] && r[7] == 6 && (far7 || mag7[20:18] != 0))) fault <= 1;
endmodule
