`timescale 1ns/1ps

// Testbench do Multiplicador Shift-Add
// Executa 10 casos de teste cobrindo: valores típicos, zeros, máximos e potências de 2.
// Compatível com Icarus Verilog (iverilog) e ModelSim.
//
// Uso:
//   iverilog -o sim.out src/fsm_controller.v src/datapath.v src/multiplier_top.v sim/multiplier_tb.v
//   vvp sim.out
//   gtkwave waves.vcd
module multiplier_tb;

    localparam N        = 8;
    localparam CLK_HALF = 5;   // Half-period: clock de 10 ns → 100 MHz

    // ---------- Sinais ----------
    reg          clk;
    reg          rst;
    reg          start;
    reg  [N-1:0] a, b;

    wire [2*N-1:0] product;
    wire           done;

    // Contadores de aprovação/reprovação
    integer pass_count;
    integer fail_count;

    // ---------- DUT ----------
    multiplier_top #(.N(N)) dut (
        .clk     (clk),
        .rst     (rst),
        .start   (start),
        .a       (a),
        .b       (b),
        .product (product),
        .done    (done)
    );

    // ---------- Gerador de clock ----------
    initial clk = 1'b0;
    always  #CLK_HALF clk = ~clk;

    // ---------- Task de teste ----------
    // Inicia uma multiplicação, aguarda 'done' e verifica o resultado.
    task run_test;
        input [N-1:0]   op_a;
        input [N-1:0]   op_b;
        input [2*N-1:0] expected;
        integer timeout;
        begin
            // Aplica operandos no flanco de descida para evitar conflito com o clock
            @(negedge clk);
            a     = op_a;
            b     = op_b;
            start = 1'b1;

            // Pulso de start dura apenas um ciclo
            @(negedge clk);
            start = 1'b0;

            // Aguarda done com timeout de segurança
            timeout = 0;
            while (!done && timeout < 4*N + 10) begin
                @(posedge clk);
                timeout = timeout + 1;
            end

            // Avança mais um ciclo para leitura estável do produto
            @(posedge clk);

            // Verificação
            if (product === expected) begin
                $display("[PASS] %0d x %0d = %0d", op_a, op_b, product);
                pass_count = pass_count + 1;
            end else begin
                $display("[FAIL] %0d x %0d = %0d  (esperado: %0d)", op_a, op_b, product, expected);
                fail_count = fail_count + 1;
            end

            if (timeout >= 4*N + 10)
                $display("[WARN] Timeout na operação %0d x %0d", op_a, op_b);
        end
    endtask

    // ---------- Sequência de testes ----------
    initial begin
        // Captura de forma de onda
        $dumpfile("waves.vcd");
        $dumpvars(0, multiplier_tb);

        // Inicialização
        rst        = 1'b1;
        start      = 1'b0;
        a          = {N{1'b0}};
        b          = {N{1'b0}};
        pass_count = 0;
        fail_count = 0;

        // Mantém reset por 3 ciclos
        repeat(3) @(posedge clk);
        rst = 1'b0;
        @(posedge clk);

        $display("============================================");
        $display(" Testbench - Multiplicador Shift-Add (%0d bits)", N);
        $display("============================================");

        // --- Casos de teste ---
        //              a     b    produto esperado
        run_test(  5,   3,       15);  // Básico
        run_test( 10,   7,       70);  // Típico
        run_test( 15,  15,      225);  // Dois nibbles cheios
        run_test(  0,   5,        0);  // Zero multiplicando
        run_test(  5,   0,        0);  // Zero multiplicador
        run_test(  1,   1,        1);  // Identidade
        run_test(  7,   9,       63);  // Resultado ímparo
        run_test(100, 100,    10000);  // Decimais redondos
        run_test(128,   2,      256);  // Potência de dois
        run_test(255, 255,    65025);  // Máximos de 8 bits

        // --- Resumo ---
        $display("--------------------------------------------");
        $display(" Resultado: %0d passou | %0d falhou", pass_count, fail_count);
        $display("============================================");

        $finish;
    end

endmodule
