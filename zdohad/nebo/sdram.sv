// Пам'ять неба: 64 МБ, за один раз 8 байтів, тобто 8 сусідніх точок.
// Дві мікросхеми по 32 МБ на спільних дротах, рівень mem_cs обирає одну. 50 МГц, без PLL.
// Одне звертання: 4 слова по 16 бітів пачкою, далі рядок закривається сам. Разом 11 тактів.
// Часи ті самі, що їх перевірено в pamiat/memtest.sv: слово ловлять на спаді такту.
module sdram #(parameter int START = 20_000) (
  input  logic clk, rst_n,
  input  logic go, we, input logic [22:0] at, input logic [63:0] put,   // at: номер вісімки байтів
  output logic ready,                      // прохання взято, коли go і ready разом
  output logic got, output logic [1:0] got_n, output logic [15:0] word,
  output logic mem_clk, mem_cs, mem_ras, mem_cas, mem_we,
  output logic [1:0] mem_ba, mem_dqm, output logic [12:0] mem_a, inout wire [15:0] mem_dq
);
  assign mem_clk = ~clk;
  assign mem_dqm = 2'b00;
  localparam logic [2:0] NOP = 3'b111, ACTIVE = 3'b011, READ = 3'b101, WRITE = 3'b100,
                         PRECHARGE = 3'b010, REFRESH = 3'b001, MODE = 3'b000;
  logic [15:0] out, caught; logic drive;
  assign mem_dq = drive ? out : 16'hzzzz;
  always_ff @(negedge clk) caught <= mem_dq;

  typedef enum logic [2:0] {WAIT, SETUP, IDLE, WORK, FRESH} state_t;
  state_t state;
  logic [15:0] count; logic [6:0] step; logic [8:0] since; logic due;
  logic w; logic [22:0] a; logic [63:0] d;
  assign ready = (state == IDLE) && !due;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state <= WAIT; count <= 0; step <= 0; since <= 0; due <= 0; drive <= 0; out <= 0; w <= 0; a <= 0; d <= 0;
      {mem_ras, mem_cas, mem_we} <= NOP; mem_cs <= 0; mem_ba <= 0; mem_a <= 0; got <= 0; got_n <= 0; word <= 0;
    end else begin
      {mem_ras, mem_cas, mem_we} <= NOP; got <= 0;
      if (since == 9'd349) begin since <= 0; due <= 1; end else since <= since + 1'b1;
      case (state)
        WAIT: begin count <= count + 1'b1; if (count == 16'(START)) begin state <= SETUP; step <= 0; end end
        SETUP: begin                       // кожній мікросхемі: закрити все, оновити, пачка 4, затримка 2
          step <= step + 1'b1; mem_cs <= step[6];
          case (step[5:0])
            6'd2: begin {mem_ras, mem_cas, mem_we} <= PRECHARGE; mem_a <= 13'h0400; end
            6'd8, 6'd20, 6'd32: {mem_ras, mem_cas, mem_we} <= REFRESH;
            6'd44: begin {mem_ras, mem_cas, mem_we} <= MODE; mem_a <= 13'h0022; mem_ba <= 0; end
            default: ;
          endcase
          if (step == 7'd127) begin state <= IDLE; step <= 0; end
        end
        IDLE: begin
          step <= 0;
          if (due) begin due <= 0; state <= FRESH; end
          else if (go) begin w <= we; a <= at; d <= put; state <= WORK; end
        end
        WORK: begin
          step <= step + 1'b1; mem_cs <= a[22];
          if (step == 0) begin {mem_ras, mem_cas, mem_we} <= ACTIVE; mem_ba <= a[8:7]; mem_a <= a[21:9]; end
          if (step == 2) begin {mem_ras, mem_cas, mem_we} <= w ? WRITE : READ; mem_a <= {4'b0010, a[6:0], 2'b00}; end
          if (step >= 2 && step <= 5) begin drive <= w; out <= d[15:0]; d <= {16'd0, d[63:16]}; end else drive <= 0;
          if (step >= 5 && step <= 8) begin got <= !w; got_n <= 2'(step - 7'd5); word <= caught; end
          if (step == 9) state <= IDLE;
        end
        FRESH: begin
          step <= step + 1'b1; mem_cs <= (step >= 7'd2);
          if (step == 7'd1 || step == 7'd2) {mem_ras, mem_cas, mem_we} <= REFRESH;
          if (step == 7'd10) state <= IDLE;
        end
        default: state <= WAIT;
      endcase
    end
  end
endmodule
