# Contrapressão: sintonia do PID (MATLAB/Simulink)

A planta são os seus modelos do System Identification, salvos em `../matlab.mat`:

- `tf1`: G(s) = (-0,1554 s + 1,591) / (s² + 20,65 s + 127,7), fit de 95,6 %. É a planta de projeto.
- `nlarx1`: ARX não-linear, fit de 98,2 %. É a planta de validação.
- `C`: o PID do PID Tuner, usado só para comparação.

Entrada dos modelos: posição estimada da válvula (% de fechamento). Saída: pressão normalizada
(ganho DC 1/80). Para bar, `p = p0 + escala·y`, com p0 ≈ 0,0129 bar e escala ≈ 0,0803 bar
(médias do `../test/logs_teste_degraus/degraus_mq_parametros.csv`).

## Arquivos

- `carrega_planta.m`: junta os modelos, a escala em bar e os limites do firmware
  (Ts = 20 ms, saída de 0 a 90 %, velocidade da válvula, ruído medido).
- `cria_modelo_simulink.m`: gera o `malha_contrapressao.slx`, com o PID 2DOF discreto igual
  ao `include/pid.h` (anti-windup por clamping, derivada só na medição), a válvula (velocidade
  e folga) e a planta `tf1` ou `nlarx1`, escolhida por `modelo_planta`.
- `sintonia_pid.m`: aplica Z-N (curva de reação e malha fechada) e IMC (PI e PID) sobre o
  `tf1`, simula no `tf1` e no `nlarx1`, com variação de ganho e com ruído, calcula as margens
  e escolhe a sintonia. Gera as figuras `sintonia_*.png` e o `resultados_sintonia.mat`.
- `avalia_pid.m`: `[J, res] = avalia_pid([Kp Ki Kd], P, opc)` devolve o custo (ITAE) e as
  métricas. É a função-objetivo para o PSO/GA.

## Uso

```matlab
sintonia_pid          % ~2 min
```

Os ganhos ficam nas unidades do firmware (`kp` em %/bar, `ki` em %/(bar·s), `kd` em %·s/bar).
No monitor serial: `kp …`, `ki …`, `kd …`, `salvar`.

Na tabela, `l=2L` significa λ = 2·L (L da tangente) e `l=3b` significa λ = 3·β (β = 0,098 s,
constante do zero no semiplano direito do tf1).
