`timescale 1ns/1ps

// Datapath do Multiplicador Shift-Add
//
// Operação por iteração:
//   1. sel_load  → carrega reg_a = {0,a}, reg_b = b, acc = 0, count = 0
//   2. sel_add   → acc = acc + reg_a  (somente se LSB de reg_b era 1)
//   3. sel_shift → reg_a <<= 1, reg_b >>= 1, count++
//                  Se last_iter: trava product = acc
//
// reg_a começa com 'a' no campo baixo e desloca para cima a cada ciclo,
// simulando a multiplicação do multiplicando por 2^k na k-ésima iteração.
// reg_b desloca para baixo expondo o próximo bit do multiplicador no LSB.
module datapath #(
    parameter N = 8   // Largura dos operandos em bits (produto = 2*N bits)
)(
    input  wire           clk,
    input  wire           rst,
    // Sinais de controle vindos da FSM
    input  wire           sel_load,
    input  wire           sel_add,
    input  wire           sel_shift,
    // Operandos de entrada
    input  wire [N-1:0]   a,         // Multiplicando
    input  wire [N-1:0]   b,         // Multiplicador
    // Status enviados à FSM
    output wire           lsb_b,     // LSB atual do registrador do multiplicador
    output wire           last_iter, // Alta quando esta é a última das N iterações
    // Resultado
    output reg  [2*N-1:0] product    // Produto final (registrado)
);

    // Registradores internos
    reg [2*N-1:0]      reg_a;  // Multiplicando deslocado à esquerda (2N bits)
    reg [N-1:0]        reg_b;  // Multiplicador deslocado à direita
    reg [2*N-1:0]      acc;    // Acumulador dos produtos parciais
    reg [$clog2(N):0]  count;  // Contador de iterações (0 a N-1)

    // Sinais de status para a FSM
    assign lsb_b     = reg_b[0];
    assign last_iter = (count == N - 1);

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            reg_a   <= {(2*N){1'b0}};
            reg_b   <= {N{1'b0}};
            acc     <= {(2*N){1'b0}};
            count   <= {($clog2(N)+1){1'b0}};
            product <= {(2*N){1'b0}};
        end else begin
            // Os três sinais de controle são mutuamente exclusivos (garantido pela FSM)

            if (sel_load) begin
                reg_a <= {{N{1'b0}}, a};  // Zero-estende 'a' para 2N bits
                reg_b <= b;
                acc   <= {(2*N){1'b0}};
                count <= {($clog2(N)+1){1'b0}};
            end

            if (sel_add)
                acc <= acc + reg_a;

            if (sel_shift) begin
                reg_a <= reg_a << 1;
                reg_b <= reg_b >> 1;
                count <= count + 1'b1;
                // Trava o produto no último deslocamento (acc já contém valor final)
                if (last_iter)
                    product <= acc;
            end
        end
    end

endmodule
