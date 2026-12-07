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
- `sintonia_pid.m`: Ziegler-Nichols (P, PI, PID) pela tangente no ponto de inflexão da curva
  de degrau **medida** (`tangente_inflexao.m`) e IMC pela tabela do modelo de 2ª ordem do `tf1`
  (sem o zero no semiplano direito), com λ = 0,4; 0,6; 0,8 e 1,0 s. Simula no `tf1` e no
  `nlarx1`, com ganho ±25 % e com ruído, e escolhe a de menor ITAE com sobressinal ≤ 15 mbar,
  GM ≥ 6 dB, PM ≥ 45° e ≤ 1,5 partida da válvula por segundo. As referências (bancada,
  firmware, PID Tuner) aparecem nas figuras, mas não concorrem.
- `curva_reacao_zn.m`: figuras da curva de reação (`curva_reacao_medida.png`, `curva_reacao_tf1.png`).
- `avalia_pid.m`: `[J, res] = avalia_pid([Kp Ki Kd], P, opc)` devolve o custo
  (ITAE + w_tv·TV + w_part·partidas/s) e as métricas. É a função-objetivo para o PSO/GA.
- `plota_log.m`: lê um log do monitor serial e plota pressão/setpoint, posição e PWM.
- `metricas_degrau.m`: extrai Mp, e_ss, Tr e Ts de cada degrau de setpoint dos logs da
  bancada (entrada em AUTO ou mudança de setpoint). `custo_degrau.m` calcula
  J = w1·Mp/Mp_ref + w2·|e_ss|/e_ss,ref + w3·Tr/Tr_ref + w4·Ts/Ts_ref, com as referências
  tiradas de um controlador de base. Definições no cabeçalho de cada arquivo.
- `identifica_fopdt.m`: modelo K e^(−θs)/(τs + 1) para o preditor de Smith, a partir de
  degraus de posição em MANUAL (`m <pos>`). Descarta os degraus que invertem o sentido
  (folga da válvula) ou ficam no ruído; devolve a tabela por degrau e o modelo médio.
- Simulador e função de custo para a otimização (PSO, DE, ABC):
  - `plantas_contrapressao.m`: plantas A (tf1) e B (FOPDT 35->60 %), válvula (banda 5 %,
    117 %/s, folga 8 %), ruído do sensor, cenário de degraus e pesos de J.
  - `sim_contrapressao.m`: PID do firmware + malha de posição + planta + ruído.
  - `metricas_resposta.m`: Mp, e_ss, Tr, Ts por degrau (mesmas definições do `metricas_degrau.m`).
  - `custo_pid.m`: J da proposta (Mp, e_ss, Tr, Ts normalizados pelo C1), média em
    sementes de ruído fixas; partidas/s da válvula saem em `info` para analisar o esforço.
    É a função-objetivo: `@(g) custo_pid(g, 'A', ref)`.
  - `config_otimizacao.m`: plantas A e B, C1 e C2 dos slides e as referências de J
    (`[S, C1, C2, refA, refB] = config_otimizacao()`), fixos, para todos os algoritmos.
    J usa 20 sementes de ruído (1:20) e Ts com faixa fixa de 5 mbar e última saída
    (`S.custo.ts_modo = 'antigo'` volta à faixa de 3σ, que premiava a oscilação).
    A validação usa as sementes 101:120 (`S.custo.sementes_val`).
  - `pso_pid.m`, `de_pid.m`, `abc_pid.m`: os três algoritmos com a mesma interface,
    `[sol, J, hist] = alg_pid(fobj, lb, ub, opc)`, e o mesmo orçamento (510 avaliações).
    PSO adaptado do PSO.m (W. Mansour); DE e ABC baseados no de.m e no abc.m da
    disciplina (DE/rand/1/bin, F 0,5, CR 0,9; ABC de Karaboga, 10 fontes, limit 20).
    `roda_otimizador.m` roda uma execução (ALG = 'PSO', 'DE' ou 'ABC'; planta A ou B),
    compara com C1 e C2 e valida o resultado em sementes de ruído não vistas.
  - `roda_experimento.m`: protocolo da proposta, 32 execuções × PSO/DE/ABC × plantas A e B,
    com J de validação (sementes 101:120) em cada uma. Salva em `resultados_otimizacao.mat`
    a cada execução e continua de onde parou. `junta_resultados.m` junta arquivos de
    computadores diferentes.
  - `estatistica_otimizacao.m`: resumo, Lilliefors, Kruskal-Wallis, Wilcoxon rank-sum par
    a par, Wilcoxon signed-rank contra o C1, boxplots de J_val e partidas/s e convergência.
  - `pid_modelo1_cenario.m` e `pid_modelo2_cenario.m`: scripts curtos para os slides. Cada um
    parte do modelo identificado, calcula os ganhos pela tabela do IMC (C1: 2ª ordem, λ 0,8;
    C2: PI sobre o FOPDT, λ 0,4), simula o cenário de degraus, imprime Mp, |e_ss|, Tr e Ts por
    degrau (média de 5 sementes) e J, e salva a figura `pid_modeloN_cenario.png`.
  - `compara_custo_C1_C2.m`: J dos dois controladores convencionais nas duas plantas.
  - `identifica_plantas.m`: **ponto de partida da otimização.** Identifica a planta pelos
    dois métodos (tfest 2p1z sobre os degraus 0->60; procest P1D sobre os 12 degraus
    35->60, com comando e com posição), projeta C1 e C2 pelo IMC, monta as plantas A/B
    do simulador e salva `plantas_identificadas.mat` com `S`, `C1`, `C2`, `refA`, `refB`,
    `JA`, `JB`. Depois: `load plantas_identificadas; J = JA([kp ki kd])`.
    Sem a toolbox (ou no Octave) usa mínimos quadrados com fminsearch.
- `prepara_ident.m`: monta um `iddata` (um experimento por janela de tempo) de um log, para
  identificar no `ident` (Process Models, 1 polo + atraso) ou com `procest(dados, 'P1D')`.

```matlab
B   = metricas_degrau('logs_base');                 % pasta com os logs do controlador de base
ref = custo_degrau(B);                              % médias de B -> referências
M   = metricas_degrau('logs_novo', 'grafico', true);
J   = custo_degrau(M, ref);                         % J < 1: melhor que a base
```

Outros arquivos desta pasta:

- `Sintonia do PID de contrapressão.docx`: relatório da sintonia (versão de 02/12, com a
  escolha IMC PID λ = 3β, anterior aos testes de bancada com ganhos menores).
- `log_set006bar.txt`, `log_set008bar.txt`, `log_set01bar.txt`, `log_set01barkd0.txt`,
  `log_set012bar.txt`, `device-monitor-261201-143023.log`: logs de bancada em AUTO por setpoint
  (abrir com `plota_log`). `pid_imc_0_08bar.png`: gráfico do ensaio a 0,08 bar.
- `60.sid`: sessão do System Identification com os degraus 0 → 60 %.
- `degraus_mq_normalizado_dr60.mat`: degrau médio normalizado (cópia do que está em
  `../test/logs_degraus_60`).

Os slides estão em `../../slides` (`roteiro_slides.md` e figuras).

Para separar os degraus de um log: `python ../test/separa_degraus.py <log>`, depois
`python ../test/degraus_mq.py ../test/logs_degraus_60`.

## Resultado (02/12/2026)

IMC PI com λ = 3·L_ef: `kp 122.9`, `ki 863.7`, `kd 0`. Na bancada, a 0,10 bar: erro médio
0,0 mbar, ±9,7 mbar, 0,9 partida/s, 1,1 s até 90 % do setpoint.

Os ganhos ficam nas unidades do firmware (`kp` em %/bar, `ki` em %/(bar·s), `kd` em %·s/bar).
