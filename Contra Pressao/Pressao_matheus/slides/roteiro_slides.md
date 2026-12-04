# Roteiro dos slides — Sintonia do PID de contrapressão

Figuras desta pasta (`Contrapressão\slides`):
`degraus_mq_normalizado.png`, `curva_reacao_medida.png`, `imc_lambdas.png`,
`sintonia_nlarx1.png`, `sintonia_ruido.png`, `bancada_lambda08.png`.

Cada slide traz: **título**, texto do slide, figura/equação e, em *Fala*, o que dizer.
São 15 slides: ~15 a 20 min.

---

## Slide 1 — Título

**Sintonia de PID para controle de contrapressão no escapamento**
Ziegler-Nichols e IMC aplicados a uma válvula borboleta

Nome · Programa de Mestrado · data

---

## Slide 2 — Objetivo

- Controlar a contrapressão no escapamento com uma válvula borboleta motorizada
- Projetar e comparar um PID pelos métodos de **Ziegler-Nichols** e **IMC**
- Validar em simulação (MATLAB/Simulink) e na bancada (ESP32)
- Base para a próxima etapa: otimização dos ganhos com algoritmos bioinspirados

*Fala:* a pressão é a variável controlada; a abertura da válvula é a manipulada.

---

## Slide 3 — O sistema

- Válvula borboleta + ponte H (BTS7960) + ESP32 + transdutor XDB305
- **Malha externa (50 Hz):** PID de pressão → posição desejada da válvula (% de fechamento)
- **Malha interna (500 Hz):** posição da válvula, sem sensor (estimada pela corrente)
- PID paralelo: **u = kp·e + ki·∫e dt + kd·d(−y)/dt**

**Figura:** diagrama de blocos (desenhar no PowerPoint):
`setpoint → [PID 50 Hz, saída 0–90 %] → [malha de posição: banda 5 %, 117 %/s] → [escapamento] → pressão`, com realimentação da pressão medida (média móvel) + ruído.

---

## Slide 4 — Restrições

| Restrição | Valor |
| --- | --- |
| Fechamento máximo | 90 % (não pode fechar totalmente) |
| Pressão máxima alcançável | ~0,17 bar |
| Velocidade da válvula | ~117 %/s (curso completo em ~0,85 s) |
| Banda da malha de posição | só move com erro > 5 %, para com < 0,7 % |
| Ruído da pressão medida | σ ≈ 7 mbar |

*Fala:* a posição vai de 0 % (aberta) a 100 % (fechada); a válvula anda ~117 % do curso por segundo — medido nos degraus e conferido pelo tempo de curso da autocalibração (~0,8 s). Ela não muda de posição instantaneamente, e esse tempo vira atraso na malha. A banda e o ruído também pesam: ganhos altos fazem a válvula ficar indo e voltando.

---

## Slide 5 — Identificação da planta

- 8 degraus de 0 → 60 % de fechamento, 5 s cada, amostragem de 20 ms
- Média normalizada → System Identification (MATLAB)
- Entrada: posição estimada da válvula · saída: pressão

**Equação (modelo identificado, em bar/%):**
G(s) = (−0,1010 s + 0,7064) / (s² + 78,09 s + 408,5)   — fit 93,4 %
Validação com ARX não-linear (nlarx1) — fit 98,0 %

**Figura:** `degraus_mq_normalizado.png`

*Fala:* K = 0,7064 / 408,5 = 0,001729 bar/% (1,7 mbar por % de fechamento).

---

## Slide 6 — Ziegler-Nichols: curva de reação

- Degrau em malha aberta (0 → 60 % comandado)
- Tangente no ponto de inflexão → **L** (atraso) e **T** (constante de tempo)
- **K = Δp / Δu = 0,1018 bar / 60 % = 0,001697 bar/%**

**Figura:** `curva_reacao_medida.png`

**Resultado:** L = 0,390 s · T = 0,308 s · **L/T = 1,26**

*Fala:* dividir por 60 % porque o K da figura clássica é para degrau unitário. O L de 0,39 s é praticamente o tempo de a válvula chegar a ~45 %, onde a pressão começa a subir (45/117 ≈ 0,38 s). L/T > 1: fora da faixa de validade do Z-N (0,1 a 1) — processo dominado pelo atraso.

---

## Slide 7 — Ziegler-Nichols: ganhos

| Controlador | Kp | Ti | Td |
| --- | --- | --- | --- |
| P | T/(K·L) | ∞ | 0 |
| PI | 0,9·T/(K·L) | L/0,3 | 0 |
| PID | 1,2·T/(K·L) | 2·L | 0,5·L |

T/(K·L) = 0,308 / (0,001697 × 0,390) = **466,2 %/bar**

| | kp | ki | kd |
| --- | --- | --- | --- |
| P | 466,2 | — | — |
| PI | 419,5 | 322,9 | 0 |
| PID | 559,4 | 717,5 | 109,04 |

---

## Slide 8 — IMC: ideia

- Controlador construído a partir do modelo: **q(s) = G̃(s)⁻¹ · f(s)**, com **f(s) = 1/(λs + 1)**
- Malha fechada ideal: **y/r = 1/(λs + 1)**
- **λ = constante de tempo desejada da malha fechada** (único parâmetro de ajuste)
- Forma clássica: C(s) = q / (1 − G̃·q) → tabela de sintonia

| Modelo da planta | Kp | Ti | Td |
| --- | --- | --- | --- |
| K/(τs+1) | τ/(Kλ) | τ | — |
| **K/[(τs+1)(σs+1)]** | **(τ+σ)/(Kλ)** | **τ+σ** | **τσ/(τ+σ)** |
| K/(τ²s²+2ξτs+1) | 2ξτ/(Kλ) | 2ξτ | τ/(2ξ) |

---

## Slide 9 — IMC aplicado ao modelo

Denominador na forma (τs+1)(σs+1) = τσ·s² + (τ+σ)·s + 1:

- τ + σ = 78,09 / 408,5 = **0,1912 s**
- τσ = 1 / 408,5 = **0,002448 s²** → τ = 0,1774 s, σ = 0,0138 s
- K = **0,001729 bar/%**

**Kp = (τ+σ)/(Kλ) = 110,6/λ   ·   Ti = 0,1912 s   ·   Td = 0,0128 s**

Para λ = 0,8 s: **kp = 138,2 · ki = 722,9 · kd = 1,77**

*Fala:* modelo cai na 2ª linha da tabela; a 3ª linha dá o mesmo (ξ = 1,93).

---

## Slide 10 — E o zero no semiplano direito?

- O modelo tem um zero em s = +6,99 rad/s → fator (1 − βs), β = 0,143 s
- Não pode ser invertido (geraria polo instável no controlador) → **parte não invertível G₊**
- O IMC inverte só G₋ = K/[(τs+1)(σs+1)] — exatamente a linha da tabela
- Com o zero, o IMC exato dá Kp = (τ+σ)/[K(λ' + β)] → **λ_tabela = λ' + β**
- Condição: **λ > β = 0,143 s**; com λ = 0,8 s equivale a λ' = 0,657 s
- O degrau medido não tem resposta inversa: o zero é a forma de o ajuste representar o atraso

---

## Slide 11 — O papel do λ

- Ti e Td **não dependem de λ** (cancelam os polos da planta)
- **Kp ∝ 1/λ**: λ pequeno → rápido, mas kp alto (ruído vira movimento da válvula, menos robustez)
- Dinâmicas fora da tabela (~0,2 s): zero 0,143 s + banda da válvula 0,043 s + amostragem 0,010 s
- λ escolhido várias vezes maior que isso

| λ (s) | kp | Sobressinal (mbar) | Partidas da válvula/s | GM / PM |
| --- | --- | --- | --- | --- |
| 0,4 | 276 | 17,5 | 2,10 | 7,3 dB / 68° |
| 0,6 | 184 | 16,0 | 1,10 | 10,9 dB / 75° |
| **0,8** | **138** | **13,4** | **1,00** | **13,4 dB / 79°** |
| 1,0 | 111 | 10,7 | 0,95 | 15,3 dB / 81° |

**Figura:** `imc_lambdas.png`

---

## Slide 12 — Simulação e critérios

- Simulink: PID discreto igual ao firmware (20 ms, saída 0–90 %, anti-windup) + malha de posição com a banda + modelo (tf1 e nlarx1) + ruído medido
- Cenário: degraus de setpoint 0,06 → 0,10 → 0,08 → 0,04 bar e perturbação de −10 mbar
- **Critérios:** sobressinal ≤ 15 mbar (inclusive com ganho ±25 %), GM ≥ 6 dB, PM ≥ 45°, ≤ 1,5 partida da válvula por segundo → menor ITAE

| Regra | kp | ki | kd | Sobressinal (mbar) | Partidas/s | Atende? |
| --- | --- | --- | --- | --- | --- | --- |
| Z-N PI | 419,5 | 322,9 | 0 | 14,4 | 3,40 | não |
| Z-N PID | 559,4 | 717,5 | 109 | 25,5 | 2,55 | não |
| **IMC λ = 0,8 s** | **138,2** | **722,9** | **1,77** | **13,4** | **1,00** | **sim** |

**Figura (opcional):** `sintonia_nlarx1.png`

---

## Slide 13 — Bancada: IMC com λ = 0,8 s

Ganhos no firmware: **kp 138,2 · ki 722,9 · kd 1,77** (testes de 03/12)

| Setpoint | Erro médio | Desvio | Até 90 % | Pico na subida | Partidas da válvula/s | Válvula em movimento |
| --- | --- | --- | --- | --- | --- | --- |
| 0,06 bar | 0,0 mbar | ±10,4 mbar | 1,9 s | +28 mbar | 0,87 | 5 % |
| 0,08 bar | +0,1 mbar | ±12,0 mbar | 1,6 s | +28 mbar | 1,34 | 11 % |
| 0,12 bar | +0,6 mbar | ±10,4 mbar | 1,0 s | +19 mbar | 1,19 | 9 % |
| 0,12 bar, kd = 0 | 0,0 mbar | ±10,6 mbar | 1,1 s | +21 mbar | 0,92 | 7 % |

**Figura:** `bancada_lambda08.png`

*Fala:*
- uma única sintonia funciona de 0,06 a 0,12 bar: o erro médio é praticamente zero em todos, mesmo com a válvula trabalhando de ~34 % a ~50 % de fechamento;
- a válvula fica parada ~90 % do tempo, com ~1 correção por segundo;
- o desvio de ~±10 mbar é o ruído do sensor (~7 mbar) mais os degraus de ~8 mbar que a banda de 5 % da válvula impõe;
- com kd = 0 o resultado é igual: o kd da tabela (1,77) é tão pequeno que não faz diferença — na prática é um PI.

---

## Slide 14 — Simulação × bancada (λ = 0,8 s)

| | Simulação | Bancada (0,06 a 0,12 bar) |
| --- | --- | --- |
| Erro médio | — | ~0 mbar |
| Partidas da válvula/s | 1,00 | 0,87 a 1,34 |
| Válvula em movimento | 7 % | 5 a 11 % |
| Desvio da pressão | ±6,5 mbar | ±10,4 a 12,0 mbar |
| Pico na subida | ≤ 13,4 mbar | +19 a +28 mbar |

*Fala:* o movimento da válvula bateu com a simulação, o que valida o modelo com a malha de posição e a banda. O pico real é maior porque o modelo é linear (o ganho da borboleta perto de 40–55 % é maior que a média) e porque o pico de um sinal com ±10 mbar de ruído sempre passa um pouco do valor real.

---

## Slide 15 — Conclusões e próximos passos

- Z-N não é adequado: L/T = 1,26 (dominado pelo atraso) → ganhos altos, válvula oscilando
- IMC pela tabela, com **λ = 0,8 s**, atende a todos os critérios na simulação
- **Validado na bancada** de 0,06 a 0,12 bar: erro médio ~0, ~1 partida da válvula por segundo
- λ é o parâmetro que troca velocidade por robustez e por desgaste da válvula
- **Próximos passos:**
  - otimizar os ganhos com algoritmos bioinspirados (PSO, GA), partindo do IMC
  - função-objetivo: ITAE + partidas da válvula, com restrições de sobressinal e margens
  - testar degraus de setpoint e perturbações (carga do motor) na bancada
