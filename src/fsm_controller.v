`timescale 1ns/1ps

// Controlador FSM do Multiplicador Shift-Add
// Máquina de Moore: saídas dependem apenas do estado atual
//
// Diagrama de estados:
//   IDLE -> LOAD -> CHECK -> ADD -> SHIFT -> DONE -> IDLE
//                        \-> SHIFT (se LSB=0)
//                              ^-- loop de N iterações
module fsm_controller (
    input  wire clk,
    input  wire rst,
    input  wire start,      // Pulso para iniciar a multiplicação
    input  wire lsb_b,      // LSB atual do registrador do multiplicador
    input  wire last_iter,  // Sinaliza a última das N iterações
    // Sinais de controle para o Datapath
    output reg  sel_load,
    output reg  sel_add,
    output reg  sel_shift,
    output reg  done        // Resultado disponível (um ciclo)
);

    // Codificação dos estados (3 bits, Gray ou binário)
    localparam [2:0]
        IDLE  = 3'd0,
        LOAD  = 3'd1,
        CHECK = 3'd2,
        ADD   = 3'd3,
        SHIFT = 3'd4,
        DONE  = 3'd5;

    reg [2:0] state, next_state;

    // ---------- Registro de estado (sequencial) ----------
    always @(posedge clk or posedge rst) begin
        if (rst) state <= IDLE;
        else     state <= next_state;
    end

    // ---------- Lógica de próximo estado (combinacional) ----------
    always @(*) begin
        case (state)
            IDLE:    next_state = start     ? LOAD  : IDLE;
            LOAD:    next_state = CHECK;
            CHECK:   next_state = lsb_b     ? ADD   : SHIFT;
            ADD:     next_state = SHIFT;
            SHIFT:   next_state = last_iter ? DONE  : CHECK;
            DONE:    next_state = IDLE;
            default: next_state = IDLE;
        endcase
    end

    // ---------- Lógica de saída Moore (combinacional) ----------
    always @(*) begin
        // Desassertar todos por padrão
        sel_load  = 1'b0;
        sel_add   = 1'b0;
        sel_shift = 1'b0;
        done      = 1'b0;
        case (state)
            LOAD:  sel_load  = 1'b1;
            ADD:   sel_add   = 1'b1;
            SHIFT: sel_shift = 1'b1;
            DONE:  done      = 1'b1;
        endcase
    end

endmodule
