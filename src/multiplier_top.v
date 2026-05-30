`timescale 1ns/1ps

// Módulo Top-Level: conecta FSM Controller e Datapath
//
// Interface:
//   clk     - Clock do sistema
//   rst     - Reset assíncrono ativo-alto
//   start   - Pulso de um ciclo para iniciar a multiplicação
//   a[N-1:0]       - Multiplicando (sem sinal)
//   b[N-1:0]       - Multiplicador (sem sinal)
//   product[2N-1:0] - Resultado após 'done' ser assertado
//   done    - Ativo por um ciclo quando o produto está pronto
module multiplier_top #(
    parameter N = 8
)(
    input  wire           clk,
    input  wire           rst,
    input  wire           start,
    input  wire [N-1:0]   a,
    input  wire [N-1:0]   b,
    output wire [2*N-1:0] product,
    output wire           done
);

    // Fios internos: sinais de controle FSM → Datapath
    wire sel_load, sel_add, sel_shift;
    // Fios internos: sinais de status Datapath → FSM
    wire lsb_b, last_iter;

    fsm_controller ctrl (
        .clk       (clk),
        .rst       (rst),
        .start     (start),
        .lsb_b     (lsb_b),
        .last_iter (last_iter),
        .sel_load  (sel_load),
        .sel_add   (sel_add),
        .sel_shift (sel_shift),
        .done      (done)
    );

    datapath #(.N(N)) dp (
        .clk       (clk),
        .rst       (rst),
        .sel_load  (sel_load),
        .sel_add   (sel_add),
        .sel_shift (sel_shift),
        .a         (a),
        .b         (b),
        .lsb_b     (lsb_b),
        .last_iter (last_iter),
        .product   (product)
    );

endmodule
