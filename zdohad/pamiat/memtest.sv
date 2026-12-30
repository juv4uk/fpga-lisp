// Is the 40-pin memory module there, and is every bit of it sound?
// Two 16-bit chips of 32 MB share all wires; the level of cs picks the chip.
// 50 MHz, no PLL: the memory clock is the inverted clock, reads are caught on the falling edge.
// One word per 8 clocks with auto precharge. Round 0 writes a mark made from the address over the
// whole 64 MB and reads it back; round 1 does the same with every bit turned over; then it stops.
// Once a second it says on the serial line (115200):  M rR pP a AAAAAAA e0 EEEEEEEE e1 EEEEEEEE b0 BBBB b1 BBBB
module memtest #(
    parameter int ADDRESS = 25,          // chip, 13 row, 2 bank, 9 column
    parameter int START   = 20_000,      // 400 us before the first command
    parameter int SECOND  = 50_000_000
) (
    input  logic clk,
    output logic uart_tx_out,
    output logic mem_clk, mem_cs, mem_ras, mem_cas, mem_we,
    output logic [1:0]  mem_ba, mem_dqm,
    output logic [12:0] mem_a,
    inout  wire  [15:0] mem_dq
);
    logic [3:0] por = 0;
    logic rst_n;
    always_ff @(posedge clk) if (!(&por)) por <= por + 1'b1;
    assign rst_n   = &por;
    assign mem_clk = ~clk;
    assign mem_dqm = 2'b00;

    localparam logic [2:0] NOP = 3'b111, ACTIVE = 3'b011, READ = 3'b101, WRITE = 3'b100,
                           PRECHARGE = 3'b010, REFRESH = 3'b001, MODE = 3'b000;

    logic [15:0] out, caught;
    logic        drive;
    assign mem_dq = drive ? out : 16'hzzzz;
    always_ff @(negedge clk) caught <= mem_dq;

    typedef enum logic [2:0] {WAIT, SETUP, REST, WORD, FRESH, DONE} state_t;
    state_t state;
    logic [15:0] count;
    logic [6:0]  step;
    logic [9:0]  since;      // clocks since the last refresh
    logic        due;
    logic [ADDRESS:0] address;       // one bit more, to see the end
    logic        phase, round;       // phase 0 writes, 1 reads
    logic [31:0] errors0, errors1;
    logic [15:0] bad0, bad1;

    wire [24:0] full = 25'(address[ADDRESS-1:0]);
    wire        chip = address[ADDRESS-1];
    wire [15:0] mark = full[15:0] ^ {full[24:16], full[24:18]} ^ 16'hA5C3 ^ {16{round}};
    wire [15:0] wrong = caught ^ mark;

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= WAIT; count <= 0; step <= 0; since <= 0; due <= 0; address <= 0; phase <= 0; round <= 0;
            errors0 <= 0; errors1 <= 0; bad0 <= 0; bad1 <= 0; drive <= 0; out <= 0;
            {mem_ras, mem_cas, mem_we} <= NOP; mem_cs <= 0; mem_ba <= 0; mem_a <= 0;
        end else begin
            {mem_ras, mem_cas, mem_we} <= NOP;
            if (since == 10'd349) begin since <= 0; due <= 1; end else since <= since + 1'b1;
            case (state)
                WAIT: begin
                    count <= count + 1'b1;
                    if (count == 16'(START)) begin state <= SETUP; step <= 0; end
                end
                // for each chip: precharge all, two refreshes, mode (burst 1, latency 2)
                SETUP: begin
                    step <= step + 1'b1;
                    mem_cs <= step[6];
                    case (step[5:0])
                        6'd2:  begin {mem_ras, mem_cas, mem_we} <= PRECHARGE; mem_a <= 13'h0400; end
                        6'd8, 6'd20, 6'd32: {mem_ras, mem_cas, mem_we} <= REFRESH;
                        6'd44: begin {mem_ras, mem_cas, mem_we} <= MODE; mem_a <= 13'h0020; mem_ba <= 0; end
                        default: ;
                    endcase
                    if (step == 7'd127) begin state <= REST; step <= 0; end
                end
                REST: begin
                    step <= 0;
                    if (due) begin due <= 0; state <= FRESH; end
                    else if (address[ADDRESS]) begin
                        address <= 0;
                        phase <= ~phase;
                        if (phase) begin
                            round <= ~round;
                            if (round) begin state <= DONE; round <= 1'b1; phase <= 1'b1; end
                        end
                    end else state <= WORD;
                end
                WORD: begin
                    step <= step + 1'b1;
                    mem_cs <= chip;
                    case (step[2:0])
                        3'd0: begin {mem_ras, mem_cas, mem_we} <= ACTIVE; mem_ba <= full[10:9]; mem_a <= full[23:11]; end
                        3'd2: begin
                            {mem_ras, mem_cas, mem_we} <= phase ? READ : WRITE;
                            mem_a <= {4'b0010, full[8:0]};
                            out <= mark; drive <= ~phase;
                        end
                        3'd3: drive <= 0;
                        // READ leaves at the edge ending step 2, is taken 10 ns later, its word stands from 36 to 53 ns
                        // after leaving (plus the wires); the falling edge at 50 ns catches it, seen here in step 5
                        3'd5: if (phase && wrong != 0) begin
                            if (chip) begin errors1 <= errors1 + 1'b1; bad1 <= bad1 | wrong; end
                            else      begin errors0 <= errors0 + 1'b1; bad0 <= bad0 | wrong; end
                        end
                        3'd6: begin address <= address + 1'b1; state <= REST; end
                        default: ;
                    endcase
                end
                // both chips are refreshed, one after the other
                FRESH: begin
                    step <= step + 1'b1;
                    mem_cs <= (step >= 7'd2);
                    if (step == 7'd1 || step == 7'd2) {mem_ras, mem_cas, mem_we} <= REFRESH;
                    if (step == 7'd10) state <= REST;
                end
                DONE: ;
                default: state <= WAIT;
            endcase
        end
    end

    // ---- the line once a second ----
    localparam int LENGTH = 59;
    logic [31:0] second;
    logic [6:0]  place;
    logic        talking, start, busy, held;
    logic [7:0]  letter;
    logic [111:0] saw;      // e0 e1 b0 b1, and the address
    logic [27:0]  saw_address;
    logic         saw_round, saw_phase, saw_done;

    function automatic logic [7:0] hex(input logic [3:0] n);
        hex = n < 10 ? 8'h30 + n : 8'h37 + n;
    endfunction
    //            "M rR pP a AAAAAAA e0 EEEEEEEE e1 EEEEEEEE b0 BBBB b1 BBBB\r\n"
    always_comb begin
        letter = " ";
        case (place)
            0: letter = saw_done ? "D" : "M";
            2: letter = "r";  3: letter = saw_round ? "1" : "0";
            5: letter = "p";  6: letter = saw_phase ? "1" : "0";
            8: letter = "a";
            18: letter = "e"; 19: letter = "0";
            30: letter = "e"; 31: letter = "1";
            42: letter = "b"; 43: letter = "0";
            50: letter = "b"; 51: letter = "1";
            57: letter = 8'h0D;
            58: letter = 8'h0A;
            default: letter = " ";
        endcase
        if (place >= 10 && place <= 16) letter = hex(saw_address[4 * (16 - place) +: 4]);
        if (place >= 21 && place <= 28) letter = hex(saw[80 + 4 * (28 - place) +: 4]);
        if (place >= 33 && place <= 40) letter = hex(saw[48 + 4 * (40 - place) +: 4]);
        if (place >= 45 && place <= 48) letter = hex(saw[32 + 4 * (48 - place) +: 4]);
        if (place >= 53 && place <= 56) letter = hex(saw[16 + 4 * (56 - place) +: 4]);

    end

    always_ff @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            second <= 0; place <= 0; talking <= 0; start <= 0; held <= 0;
            saw <= 0; saw_address <= 0; saw_round <= 0; saw_phase <= 0; saw_done <= 0;
        end else begin
            start <= 0;
            if (second == 32'(SECOND - 1)) begin
                second <= 0; talking <= 1; place <= 0; held <= 0;
                saw <= {errors0, errors1, bad0, bad1, 16'd0};
                saw_address <= 28'(address); saw_round <= round; saw_phase <= phase; saw_done <= (state == DONE);
            end else begin
                second <= second + 1;
                if (talking && !busy && !start && !held) begin start <= 1; held <= 1; end
                else if (held && busy) held <= 0;
                if (start) begin
                    if (place == LENGTH - 1) talking <= 0;
                end
                if (held && busy && talking) place <= place + 1'b1;
            end
        end
    end

    uart_tx #(.CLK_FREQ(50_000_000), .BAUD_RATE(115200)) u_tx (
        .clk(clk), .rst_n(rst_n), .tx_data(letter), .tx_start(start), .tx(uart_tx_out), .tx_busy(busy)
    );
endmodule
