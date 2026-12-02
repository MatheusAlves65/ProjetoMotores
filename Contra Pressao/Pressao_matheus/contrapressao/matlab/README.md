# Contrapressão: sintonia do PID (MATLAB/Simulink)

A planta são os modelos do System Identification em `matlab_degrau60.mat`, estimados com a
média dos 8 degraus 0 → 60 % de `../test/logs_degraus_60` (entrada: posição estimada da
válvula; saída: pressão normalizada):

- `tf1`: (−0,978 s + 6,84) / (s² + 78,1 s + 408,5), fit 93,4 %. É a planta de projeto.
- `nlarx1`: ARX não-linear, fit 98,0 %. É a planta de validação.

Para bar: `p = p0 + escala·y`, com p0 e escala do `degraus_mq_parametros.csv` da mesma pasta.

## Arquivos

- `carrega_planta.m`: junta os modelos, a escala e os parâmetros do firmware. **Quando
  identificar de novo, troque `ARQ_MODELOS` e `PASTA_ENSAIOS` no topo dele.**
- `cria_modelo_simulink.m`: gera o `malha_contrapressao.slx` com o PID 2DOF discreto igual
  ao `include/pid.h` (Ts = 20 ms, saída de 0 a 90 %, anti-windup, derivada na medição), a
  malha de posição igual à do firmware (500 Hz, parte com erro de 5 %, para com 0,7 %,
  117 %/s) e o `tf1` ou o `nlarx1`.
- `sintonia_pid.m`: aplica Z-N (curva de reação e malha fechada) e IMC PI/PID com
  λ = 1, 2 e 3 × L_ef sobre o `tf1`. Simula no `tf1` e no `nlarx1`, com ganho ±25 % e com
  ruído, e escolhe a de menor ITAE com sobressinal ≤ 15 mbar, GM ≥ 6 dB, PM ≥ 45° e
  ≤ 1,5 partida da válvula por segundo.
- `avalia_pid.m`: `[J, res] = avalia_pid([Kp Ki Kd], P, opc)` devolve o custo
  (ITAE + w_tv·TV + w_part·partidas/s) e as métricas. É a função-objetivo para o PSO/GA.
- `plota_log.m`: lê um log do monitor serial e plota pressão/setpoint, posição e PWM.

Para separar os degraus de um log: `python ../test/separa_degraus.py <log>`, depois
`python ../test/degraus_mq.py ../test/logs_degraus_60`.

## Resultado (02/12/2026)

IMC PI com λ = 3·L_ef: `kp 122.9`, `ki 863.7`, `kd 0`. Na bancada, a 0,10 bar: erro médio
0,0 mbar, ±9,7 mbar, 0,9 partida/s, 1,1 s até 90 % do setpoint.

Os ganhos ficam nas unidades do firmware (`kp` em %/bar, `ki` em %/(bar·s), `kd` em %·s/bar).
