<div align="center">

# Multiplicador Binário Shift-Add com FSM

#### Projeto da disciplina — Estruturas Controladas por Máquina de Estados

[![Verilog](https://img.shields.io/badge/Verilog-HDL-orange)](https://en.wikipedia.org/wiki/Verilog)
[![FPGA](https://img.shields.io/badge/FPGA-Synthesizable-green)](https://en.wikipedia.org/wiki/Field-programmable_gate_array)
[![FSM](https://img.shields.io/badge/FSM-Moore-blue)](https://en.wikipedia.org/wiki/Moore_machine)
[![Icarus Verilog](https://img.shields.io/badge/Simulator-Icarus%20Verilog-lightgrey)](https://steveicarus.github.io/iverilog/)

</div>

> Este projeto implementa um **multiplicador binário sem sinal** utilizando o algoritmo **Shift-Add**, controlado por uma Máquina de Estados Finitos (FSM) do tipo Moore. A multiplicação é realizada de forma sequencial ao longo de N ciclos de clock, utilizando apenas operações de **soma e deslocamento** — sem o operador `*`. A arquitetura separa claramente o **controle** (FSM) do **datapath** (registradores, somador e deslocadores), seguindo o modelo RTL canônico para projetos em FPGA. Desenvolvido para a disciplina de Sistemas Digitais na Universidade Estadual de Feira de Santana (UEFS).

---

## Sumário

- [Introdução](#introdução)
- [Tecnologias e Ferramentas Utilizadas](#tecnologias-e-ferramentas-utilizadas)
- [Entregáveis](#entregáveis)
- [Arquitetura do Sistema](#arquitetura-do-sistema)
- [Componentes](#componentes)
  - [FSM Controller](#fsm-controller)
  - [Datapath](#datapath)
  - [Módulo Top-Level](#módulo-top-level)
  - [Testbench](#testbench)
- [Algoritmo Shift-Add](#algoritmo-shift-add)
- [Interface do Módulo Principal](#interface-do-módulo-principal)
- [Estrutura do Repositório](#estrutura-do-repositório)
- [Como Simular](#como-simular)
- [Casos de Teste e Resultados](#casos-de-teste-e-resultados)
- [Síntese em FPGA](#síntese-em-fpga)
- [Equipe](#equipe)
- [Referências](#referências)

---

## Introdução

Em sistemas digitais embarcados, operações aritméticas como multiplicação são frequentes no processamento de dados de sensores, na aplicação de fatores de escala e em pequenos cálculos internos. Embora linguagens HDL permitam o uso direto do operador `*`, compreender como essa operação é construída em hardware a partir de elementos básicos é fundamental para o projeto eficiente de circuitos digitais.

O multiplicador implementado recebe dois números binários sem sinal de `N bits` e calcula o produto de `2N bits` ao longo de `N` iterações de clock. O circuito expõe sinais de controle (`start` e `done`) que permitem sua integração direta com outros módulos ou sistemas maiores em uma FPGA.

---

## Tecnologias e Ferramentas Utilizadas

- **Verilog HDL (IEEE 1364-2005):** Linguagem de descrição de hardware utilizada em todos os módulos do projeto.
- **Icarus Verilog:** Compilador e simulador open-source para Verilog, utilizado na verificação funcional.
- **GTKWave:** Visualizador de formas de onda para análise do comportamento temporal dos sinais.
- **Make:** Automação da compilação e simulação via `Makefile`.
- **Quartus / Vivado:** Ferramentas de síntese para FPGA (Intel/Altera e AMD/Xilinx).

---

## Entregáveis

| # | Entregável | Localização |
|---|---|---|
| 1 | Diagrama da arquitetura (Controle + Datapath) | [Seção Arquitetura](#arquitetura-do-sistema) deste README |
| 2 | Diagrama de estados da FSM | [Seção FSM Controller](#fsm-controller) deste README |
| 3 | Código HDL do multiplicador | `src/fsm_controller.v`, `src/datapath.v`, `src/multiplier_top.v` |
| 4 | Testbench da simulação | `sim/multiplier_tb.v` |

---

## Arquitetura do Sistema

A arquitetura segue o modelo RTL clássico de separação **Controle + Datapath**. A FSM observa sinais de status do datapath e emite sinais de controle; o datapath executa as operações aritméticas sob comando da FSM.

```
            ┌──────────────────────────────────────────────────────┐
  clk  ────>│                                                      │
  rst  ────>│              FSM Controller (Moore)                  │
  start────>│                                                      │
            │   IDLE → LOAD → CHECK → ADD → SHIFT → DONE → IDLE   │
            │                                                      │
  lsb_b────>│  (status do Datapath)          (controle ao DP)     │
 last_iter─>│                                                      │
            │               sel_load ─────────────────────────>   │
            │               sel_add  ─────────────────────────>   │
            │               sel_shift─────────────────────────>   │
            │               done ──────────────────────────────>  │
            └──────────────────────────────────────────────────────┘
                     │ sel_load                      ▲ lsb_b
                     │ sel_add                       │ last_iter
                     │ sel_shift                     │
                     ▼                               │
            ┌──────────────────────────────────────────────────────┐
  a[N] ────>│                    Datapath                          │
  b[N] ────>│                                                      ├──> product[2N]
            │  reg_a[2N] ──── deslocamento à esquerda             │
            │  reg_b[N]  ──── deslocamento à direita  ────> lsb_b │
            │  acc[2N]   ──── acumulador                          │
            │  count     ──── contador 0..N-1    ───> last_iter   │
            └──────────────────────────────────────────────────────┘
```

**Sinais internos entre FSM e Datapath:**

| Sinal | Direção | Descrição |
|---|---|---|
| `sel_load` | FSM → Datapath | Carrega operandos e zera registradores |
| `sel_add` | FSM → Datapath | Soma `reg_a` ao acumulador |
| `sel_shift` | FSM → Datapath | Desloca `reg_a` (esq.) e `reg_b` (dir.), incrementa `count` |
| `lsb_b` | Datapath → FSM | Bit 0 atual do registrador `reg_b` |
| `last_iter` | Datapath → FSM | `count == N−1` — sinaliza a última iteração |

Os sinais `sel_load`, `sel_add` e `sel_shift` são **mutuamente exclusivos** — a FSM garante que apenas um esteja ativo por ciclo de clock.

---

## Componentes

### FSM Controller

Implementado em `src/fsm_controller.v`. Máquina de Moore com **6 estados**, implementada em três blocos `always` independentes:

1. **Registro de estado** — sequencial, sensível a `clk` (borda de subida) e `rst` (assíncrono ativo-alto).
2. **Lógica de próximo estado** — combinacional, depende do estado atual e das entradas `start`, `lsb_b` e `last_iter`.
3. **Lógica de saída** — combinacional, depende apenas do estado atual (característica Moore).

**Diagrama de estados:**

```
                          rst
                           │
                           ▼
                     ┌──────────┐
              ┌─────>│   IDLE   │<──────────────────┐
              │      └────┬─────┘                   │
              │           │ start = 1               │
              │           ▼                         │
              │      ┌──────────┐                   │
              │      │   LOAD   │  sel_load = 1     │
              │      └────┬─────┘                   │
              │           │                         │
              │           ▼                         │
              │      ┌──────────┐                   │
              │  ┌──>│  CHECK   │<──┐               │
              │  │   └──┬───┬───┘   │               │
              │  │lsb=0 │   │lsb=1  │               │
              │  │      │   ▼       │               │
              │  │      │  ┌──────┐ │               │
              │  │      │  │ ADD  │ │               │
              │  │      │  │sel_  │ │               │
              │  │      │  │add=1 │ │               │
              │  │      │  └──┬───┘ │               │
              │  │      │     │     │               │
              │  │      ▼     ▼     │               │
              │  │   ┌──────────┐   │               │
              │  │   │  SHIFT   │   │               │
              │  │   │sel_shift │   │               │
              │  │   └──┬───┬───┘   │               │
              │  │!last │   │last   │               │
              │  └──────┘   │ iter  │               │
              │             ▼       │               │
              │      ┌──────────┐   │               │
              └──────│   DONE   │───────────────────┘
                     │  done=1  │
                     └──────────┘
```

**Tabela de estados:**

| Estado | Entradas relevantes | Próximo estado | Saídas ativas |
|:------:|:-------------------:|:--------------:|:-------------:|
| `IDLE` | `start = 1` | `LOAD` | — |
| `IDLE` | `start = 0` | `IDLE` | — |
| `LOAD` | — | `CHECK` | `sel_load` |
| `CHECK` | `lsb_b = 1` | `ADD` | — |
| `CHECK` | `lsb_b = 0` | `SHIFT` | — |
| `ADD` | — | `SHIFT` | `sel_add` |
| `SHIFT` | `last_iter = 0` | `CHECK` | `sel_shift` |
| `SHIFT` | `last_iter = 1` | `DONE` | `sel_shift` |
| `DONE` | — | `IDLE` | `done` |

---

### Datapath

Implementado em `src/datapath.v`. Contém todos os elementos de armazenamento e computação:

- **`reg_a [2N]`** — registrador do multiplicando, zero-estendido para `2N bits`, desloca uma posição à esquerda a cada ciclo `sel_shift` ativo.
- **`reg_b [N]`** — registrador do multiplicador, desloca uma posição à direita a cada `sel_shift`, expondo os bits de B do LSB ao MSB.
- **`acc [2N]`** — acumulador; recebe `acc + reg_a` quando `sel_add` está ativo.
- **`count`** — contador de iterações (0 a N−1); incrementado em cada `sel_shift`.
- **`product [2N]`** — registrador de saída; travado com o valor de `acc` na última iteração (`sel_shift && last_iter`).

Sinais de status gerados combinacionalmente:

```verilog
assign lsb_b     = reg_b[0];
assign last_iter = (count == N - 1);
```

---

### Módulo Top-Level

Implementado em `src/multiplier_top.v`. Módulo hierárquico que instancia `fsm_controller` e `datapath`, conectando-os pelos fios internos de controle (`sel_load`, `sel_add`, `sel_shift`) e status (`lsb_b`, `last_iter`). É o módulo a ser sintetizado para FPGA.

---

### Testbench

Implementado em `sim/multiplier_tb.v`. Executa **10 casos de teste** cobrindo valores típicos, zeros, máximos de 8 bits e potências de dois. A task `run_test` inicia cada multiplicação com um pulso de `start`, aguarda o sinal `done` com timeout de segurança e compara o `product` com o resultado esperado, exibindo `[PASS]` ou `[FAIL]` para cada caso. Gera o arquivo `waves.vcd` para visualização em GTKWave.

---

## Algoritmo Shift-Add

O algoritmo processa os `N` bits do multiplicador `B` do LSB ao MSB. Em cada iteração `k`:

```
acc ← 0
reg_a ← { 0…0, A }   // zero-extendido para 2N bits
reg_b ← B

Para k = 0 até N−1:
    se reg_b[0] == 1:
        acc ← acc + reg_a     // soma o parcial
    reg_a ← reg_a << 1        // equivale a multiplicar por 2^k
    reg_b ← reg_b >> 1        // expõe o próximo bit de B

produto ← acc
```

**Exemplo — 5 × 6, N = 4 (resultado esperado: 30):**

| Iteração | `reg_a`     | `reg_b` | `LSB` | Ação         | `acc`       |
|:--------:|:-----------:|:-------:|:-----:|:-------------|:-----------:|
| LOAD     | `0000_0101` | `0110`  | —     | Carrega      | `0000_0000` |
| k = 0    | `0000_0101` | `0110`  | **0** | Não soma     | `0000_0000` |
|          | `0000_1010` | `0011`  | —     | Desloca      |             |
| k = 1    | `0000_1010` | `0011`  | **1** | acc += reg_a | `0000_1010` |
|          | `0001_0100` | `0001`  | —     | Desloca      |             |
| k = 2    | `0001_0100` | `0001`  | **1** | acc += reg_a | `0001_1110` |
|          | `0010_1000` | `0000`  | —     | Desloca      |             |
| k = 3    | `0010_1000` | `0000`  | **0** | Não soma     | `0001_1110` |
|          | `0101_0000` | `0000`  | —     | Desloca      |             |
| **DONE** | —           | —       | —     | **P = 30 ✓** | `0001_1110` |

**Tempo de execução:** entre `2N + 1` e `3N + 1` ciclos de clock, dependendo da quantidade de bits `1` em `B` (cada bit `1` adiciona um ciclo de `ADD`).

---

## Interface do Módulo Principal

```verilog
module multiplier_top #(
    parameter N = 8          // Largura dos operandos em bits
)(
    input  wire           clk,       // Clock do sistema
    input  wire           rst,       // Reset assíncrono ativo-alto
    input  wire           start,     // Pulso de 1 ciclo para iniciar
    input  wire [N-1:0]   a,         // Multiplicando (sem sinal)
    input  wire [N-1:0]   b,         // Multiplicador (sem sinal)
    output wire [2*N-1:0] product,   // Produto (2N bits, sem sinal)
    output wire           done       // Alto por 1 ciclo quando resultado está pronto
);
```

**Diagrama de temporização:**

```
       ___     ___     ___     ___               ___     ___
clk  _|   |___|   |___|   |___|   |___ ... ___|   |___|   |___
           ___
start ____| 1 |___________________________________________________
                                              ___
done  _______________________________________| 1 |_______________
                                        ____________
product _________________________________XXXX_______XXXXXXXXXXXX
                                             ^
                                       válido quando done=1
```

---

## Estrutura do Repositório

```
.
├── src/
│   ├── fsm_controller.v   — Controlador FSM (Moore, 6 estados)
│   ├── datapath.v         — Registradores, somador e deslocadores
│   └── multiplier_top.v   — Top-level: conecta FSM e Datapath
├── sim/
│   └── multiplier_tb.v    — Testbench com 10 casos de teste
├── Makefile               — Automação: compilação e simulação
└── README.md
```

---

## Como Simular

**Pré-requisitos:** [Icarus Verilog](https://steveicarus.github.io/iverilog/) e [GTKWave](https://gtkwave.sourceforge.net/) instalados.

```bash
# Compilar e simular (exibe resultados no terminal)
make sim

# Visualizar formas de onda
make wave

# Remover arquivos gerados
make clean
```

**Compilação e execução manual:**

```bash
iverilog -g2005 -Wall \
    -o sim.out \
    src/fsm_controller.v \
    src/datapath.v \
    src/multiplier_top.v \
    sim/multiplier_tb.v

vvp sim.out
gtkwave waves.vcd
```

**Alterar a largura de bits:** edite `localparam N = 8` no testbench para o valor desejado (4, 16, 32…). O módulo é totalmente parametrizável.

---

## Casos de Teste e Resultados

Todos os 10 casos passam com `N = 8`:

| `A`   | `B`   | Produto esperado | Resultado | Status   |
|------:|------:|-----------------:|:---------:|:--------:|
|     5 |     3 |               15 | 15        | ✓ PASS  |
|    10 |     7 |               70 | 70        | ✓ PASS  |
|    15 |    15 |              225 | 225       | ✓ PASS  |
|     0 |     5 |                0 | 0         | ✓ PASS  |
|     5 |     0 |                0 | 0         | ✓ PASS  |
|     1 |     1 |                1 | 1         | ✓ PASS  |
|     7 |     9 |               63 | 63        | ✓ PASS  |
|   100 |   100 |            10000 | 10000     | ✓ PASS  |
|   128 |     2 |              256 | 256       | ✓ PASS  |
|   255 |   255 |            65025 | 65025     | ✓ PASS  |

**Saída da simulação:**

```
============================================
 Testbench - Multiplicador Shift-Add (8 bits)
============================================
[PASS] 5 x 3 = 15
[PASS] 10 x 7 = 70
[PASS] 15 x 15 = 225
[PASS] 0 x 5 = 0
[PASS] 5 x 0 = 0
[PASS] 1 x 1 = 1
[PASS] 7 x 9 = 63
[PASS] 100 x 100 = 10000
[PASS] 128 x 2 = 256
[PASS] 255 x 255 = 65025
--------------------------------------------
 Resultado: 10 passou | 0 falhou
============================================
```

---

## Síntese em FPGA

O módulo `multiplier_top` é sintetizável em qualquer ferramenta RTL moderna.

**Quartus (Intel/Altera):**
1. Criar novo projeto e adicionar os arquivos de `src/`.
2. Definir `multiplier_top` como entidade top-level.
3. Atribuir pinos de clock, reset, start, a, b, product e done via Pin Planner.
4. Compilar → programar a FPGA.

**Vivado (AMD/Xilinx):**
1. `Create Project` → adicionar fontes de `src/`.
2. Definir `multiplier_top` como `Top Module`.
3. Criar constraints (`.xdc`) para pinos e clock.
4. `Run Synthesis` → `Run Implementation` → `Generate Bitstream`.

> **Nota:** a função `$clog2()` requer Verilog-2005 ou posterior. Use a flag `-g2005` no Icarus Verilog (já inclusa no Makefile).

---

## Equipe

- Yasmin Cordeiro Meira

---

## Referências

> - [1] Patterson, D. A.; Hennessy, J. L. *Computer Organization and Design: Hardware/Software Interface*. 5. ed. Morgan Kaufmann, 2014.
> - [2] Wakerly, J. F. *Digital Design: Principles and Practices*. 4. ed. Prentice Hall, 2005.
> - [3] Mano, M. M.; Ciletti, M. D. *Digital Design: With an Introduction to the Verilog HDL*. 5. ed. Pearson, 2012.
> - [4] Icarus Verilog. "Icarus Verilog — Open Source Verilog Simulator." https://steveicarus.github.io/iverilog/
> - [5] IEEE Standard for Verilog Hardware Description Language. *IEEE Std 1364-2005*. IEEE, 2005.
