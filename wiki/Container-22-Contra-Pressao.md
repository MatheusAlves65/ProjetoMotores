# Contrapressão no escapamento — Container 22

**Container:** [[Container 22|Container-22]] · **Código:** [`Contra Pressao/Pressao_matheus`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Contra%20Pressao/Pressao_matheus) · **Relatório:** [`relatorio_contrapressao.pdf`](https://github.com/MatheusAlves65/ProjetoMotores/blob/main/Contra%20Pressao/Pressao_matheus/relatorio/relatorio_contrapressao.pdf)

> **Resumo:** controle da contrapressão no escape com uma válvula borboleta motorizada, num ESP32. O PID foi sintonizado pelo IMC (C1 e C2) e depois otimizado com PSO, DE e ABC. Na bancada, a 0,10 bar, o melhor ganho (DE, planta A) teve menos sobressinal, menos oscilação (±7 contra ±10 mbar) e metade das partidas da válvula em relação ao C1.

## Objetivo

- Controlar a pressão no escape (variável controlada) pela abertura da válvula borboleta (variável manipulada).
- Projetar um PID por métodos clássicos (Ziegler-Nichols, IMC) e comparar com ganhos otimizados por algoritmos bioinspirados (PSO, DE, ABC).
- Validar em simulação (MATLAB/Simulink) e na bancada, e depois no motor.

## Hardware

| Componente | Detalhe |
|---|---|
| Microcontrolador | ESP32 (esp32dev) |
| Atuador | Válvula borboleta com motor CC de 2 fios (≈ 4,2 Ω) |
| Ponte H | BTS7960, PWM de 20 kHz |
| Sensor de pressão | XDB305, fundo de escala 10 bar, via divisor 10k/15k |
| Bancada | Bancada de fluxo de ar MotorPower 200 (o motor estava em manutenção) |

### Ligações (conferidas em 12/11/2026)

| ESP32 | Ligado em |
|---|---|
| GPIO 25 | LPWM do BTS7960 (fecha) |
| GPIO 26 | RPWM (abre) |
| GPIO 27 / 14 | R_EN / L_EN |
| GPIO 35 / 34 | L_IS / R_IS (corrente para fechar / abrir) |
| GPIO 32 | Sensor de pressão |
| GPIO 33 | Tensão da bateria (opcional, divisor 47k/10k) |

**Pendente:** medir o resistor IS→GND do módulo e conferir o pior caso da corrente de IS em falha. Recomendado um resistor de 1k a 4,7k em série no IS.

## Como o controle funciona

Duas malhas em cascata:

- **Malha de pressão:** PID a 50 Hz, derivada sobre a medição filtrada (0,05 s), anti-windup, saída de 0 a 90 % de fechamento. A pressão passa por uma média móvel de 10 amostras.
- **Malha de posição:** 500 Hz, **sem sensor de posição**. A posição é estimada pelo acionamento do motor (corrente e tensão). O motor parte com erro acima de 5 % e para abaixo de 0,7 %, a cerca de 117 %/s.

Todos os parâmetros ajustáveis ficam em [`include/config.h`](https://github.com/MatheusAlves65/ProjetoMotores/blob/main/Contra%20Pressao/Pressao_matheus/contrapressao/include/config.h).

### Limites do sistema

| Restrição | Valor |
|---|---|
| Fechamento máximo | 90 % (`POS_MAX_FECHAMENTO`) |
| Pressão máxima na bancada | ≈ 0,17 bar |
| Folga do mecanismo | ≈ 8 % |
| Borboleta | quase sem efeito de 0 a ≈ 45 % de fechamento |
| Ruído da pressão | σ ≈ 22 mbar bruto, ≈ 7 mbar após a média móvel |
| Bateria mínima na partida | 11,8 V |

## Como usar na bancada

1. Gravar o firmware pelo PlatformIO (pasta `contrapressao/`) e abrir o monitor serial (115200). O log vai para `logs/` automaticamente.
2. Informar a tensão da bateria medida no multímetro: `b 12.9`. Abaixo de 11,8 V o sistema não inicia.
3. Com o motor desligado, zerar o sensor: `z`.
4. Autocalibrar a válvula: `h`.
5. Controlar.

### Comandos do monitor serial

| Comando | O que faz |
|---|---|
| `?` | Mostra o estado atual |
| `b <V>` | Informa a tensão da bateria |
| `z` | Zera o sensor de pressão (fora do AUTO) |
| `h` | Autocalibração da válvula (busca os batentes) |
| `diag` | Diagnóstico do hardware (fora do AUTO) |
| `m <pos>` | Modo MANUAL, válvula na posição `pos` % |
| `a <bar>` | Modo AUTO (PID) com setpoint em bar |
| `s` | Para: MANUAL com a válvula aberta |
| `kp <v>`, `ki <v>`, `kd <v>` | Muda os ganhos do PID |
| `salvar` | Grava os ganhos na memória |
| `t <ms>` | Período da telemetria |
| `degrau <de> <para> [tempo_s]` | Ensaio de degrau de posição |
| `rampa`, `pwm`, `ensaio` | Ensaios de identificação da válvula |

Qualquer comando novo interrompe um ensaio em andamento.

## Identificação da planta

- **Planta A** (`tf1`): 2ª ordem com zero, identificada na média de 8 degraus de 0 → 60 % (fit 93,4 %).
- **Planta B**: 1ª ordem com atraso (FOPDT), identificada em 12 degraus de 35 → 60 %.
- Validação com um modelo ARX não linear (`nlarx1`, fit 98 %).

Logs dos degraus em `test/logs_degraus_60` e `test/logs_degraus_35_60`.

## Controladores e resultados

| Controlador | Kp | Ki | Kd | Origem |
|---|---|---|---|---|
| C1 | 138,2 | 722,9 | 1,77 | IMC 2ª ordem, λ = 0,8 s, planta A (referência) |
| C2 | 160,8 | 753,0 | 0 | IMC PI sobre o FOPDT, λ = 0,4 s, planta B |
| **DE, planta A** | **31,5** | **549,3** | **12,15** | **melhor na bancada** |
| DE, planta B | 69,7 | 777,1 | 0 | |

### Bancada a 0,10 bar (um ensaio por controlador)

| Controlador | Sobressinal | Erro em regime | Subida | Acomodação | Oscilação | Partidas/s |
|---|---|---|---|---|---|---|
| C1 | 27 % | +1,7 mbar | 0,68 s | 2,60 s | ±10,0 mbar | 0,96 |
| **DE, planta A** | **19 %** | **+0,4 mbar** | 1,64 s | **1,82 s** | **±7,0 mbar** | **0,50** |
| C2 | 26 % | +1,8 mbar | 0,72 s | 8,96 s | ±10,6 mbar | 1,21 |
| DE, planta B | 22 % | +0,9 mbar | 1,24 s | — | ±10,4 mbar | 1,29 |

**Conclusão:** a otimização melhora pouco (2 a 6 % na mediana). O limite é do hardware: a banda de 5 % e a folga de 8 % da válvula criam um ciclo-limite, e o sensor de 10 bar trabalha em ≈ 1 % da escala, com ruído da ordem dos degraus.

## Simulação e otimização (MATLAB)

Pasta [`contrapressao/matlab`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Contra%20Pressao/Pressao_matheus/contrapressao/matlab); o [README](https://github.com/MatheusAlves65/ProjetoMotores/blob/main/Contra%20Pressao/Pressao_matheus/contrapressao/matlab/README.md) explica cada arquivo.

- Ponto de partida: `identifica_plantas.m` (gera `plantas_identificadas.mat`).
- Simulador: `sim_contrapressao.m`; função custo: `custo_pid.m`.
- Algoritmos: `pso_pid.m`, `de_pid.m`, `abc_pid.m` (510 avaliações cada).
- Experimento completo: `roda_experimento.m` (32 execuções × 3 algoritmos × 2 plantas).

## Próximos passos

- [ ] Trocar o transdutor de 10 bar por um de fundo de escala menor
- [ ] Melhorar filtragem, aterramento e blindagem do sinal de pressão
- [ ] Sensor de posição ou observador para a válvula
- [ ] Medir o resistor IS→GND do BTS7960
- [ ] Refazer a identificação no motor quando o laboratório sair da manutenção
- [ ] Validar no motor o ganho do DE (planta A), em todas as referências e com repetições
- [ ] Incluir o esforço da válvula e perturbações de vazão na função custo
- [ ] Compensar a folga e ajustar as bandas da malha de posição

## Firmware do dinamômetro — `DynoControlerFirmware-main`

Também está na pasta [`Contra Pressao/`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Contra%20Pressao/DynoControlerFirmware-main): controlador do dinamômetro com ATmega2560, MCP2515 e tela Nextion. Os scripts em `Data/` convertem a serial em CSV e plotam.

_Descrever a função e o estado atual._

## Histórico

| Data | O que foi feito |
|---|---|
| 20/10/2026 | Primeiros logs no monitor serial |
| 12/11/2026 | Montagem conferida (pinos do BTS7960) |
| | Ensaios de degrau, identificação, sintonia IMC, bancada C1 e C2 |
| | Otimização PSO/DE/ABC e bancada a 0,10 bar com os ganhos do DE |
