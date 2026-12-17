function S = plantas_contrapressao()
%PLANTAS_CONTRAPRESSAO  Parâmetros do simulador da malha de contrapressão.
%
%   S.A, S.B   as duas plantas identificadas (entrada: posição REAL da borboleta, %;
%              saída: pressão em bar como o firmware a enxerga, com a média móvel de
%              10 amostras que estava ligada nos ensaios)
%   S.valv     malha de posição do firmware (valvula.h / config.h) + folga mecânica
%   S.ruido    ruído do sensor
%   S.cen      cenário de degraus de setpoint usado na função de custo
%
%   Planta A: tf1 do System Identification (8 degraus 0 -> 60 %, entrada = posição
%             estimada), em bar/%:  G(s) = (-0,1010 s + 0,7064) / (s² + 78,09 s + 408,5)
%             p = p_off + G·pos   (p_off = pressão com a válvula aberta)
%   Planta B: 1ª ordem com atraso dos 12 degraus 35 -> 60 % de 04/12, reajustada com a
%             POSIÇÃO ESTIMADA como entrada (o modelo com o comando como entrada,
%             0,00332 e^(-0,157 s)/(0,135 s + 1), já inclui o percurso da válvula, que
%             aqui é simulado à parte):  G(s) = 0,00342 e^(-0,040 s) / (0,120 s + 1)
%             p = p_off + G·(pos - 35)
%
%   Ruído: branco a 50 Hz, desvio 22 mbar, passando pela média móvel de 10 amostras
%   (~7 mbar no fim). A autocorrelação dos logs de 04/12 (triangular, zera na 10ª
%   amostra) mostra que a média móvel ainda estava ligada; com N_MEDIA_MOVEL_P = 1,
%   use S.ruido.n_media = 1 e refaça a identificação.

S.Ts = 0.020;          % s, malha externa (PID)
S.Ti = 0.002;          % s, malha interna (válvula)

S.A = struct('nome', 'A: tf1 (System Identification, 0->60 %)', 'tipo', 'tf2', ...
             'num', [-0.1010 0.7064], 'den', [1 78.09 408.5], 'p_off', 0.0209, 'u_off', 0);
S.B = struct('nome', 'B: FOPDT (degraus 35->60 %)', 'tipo', 'fopdt', ...
             'K', 0.00342, 'tau', 0.120, 'theta', 0.040, 'p_off', 0.0208, 'u_off', 34.7);

S.valv = struct('v', 117, ...          % %/s com PWM_MAX
                'partir', 5.0, ...      % BANDA_PARTIR
                'parar', 0.7, ...       % BANDA_PARAR
                'pwm_min', 120, 'pwm_max', 170, 'kp_pos', 8, ...
                'folga', 8.0, ...       % % de folga entre motor e borboleta (log de 04/12)
                'u_max', 90);           % PID_SAIDA_MAX / POS_MAX_FECHAMENTO

S.ruido = struct('sigma', 0.022, 'n_media', 10);

S.tf_deriv = 0.05;     % s, filtro da derivada (TF_DERIV_S)

% cenário: regime em sp0 por 'aquece' s (não entra nas métricas), depois os degraus
S.cen = struct('sp0', 0.06, 'aquece', 5, 'fim', 40, ...
               'degraus', [0 0.10; 10 0.08; 20 0.04; 30 0.06]);   % [t (s)  setpoint (bar)]

% função de custo
S.custo = struct('w', [0.35 0.15 0.15 0.35], ...
                 'piso', [1 1 0.05 0.05], ...           % Mp %, e_ss mbar, Tr s, Ts s
                 'sementes', 1:20, ...                  % J = média nessas sementes de ruído
                 ...                                    % (com 5, o otimizador aprende o ruído)
                 'sinal', 'p', ...                      % 'p' pressão real | 'y' medida
                 'ts_modo', 'novo', ...                 % 'novo': faixa fixa, última saída
                 'faixa_mbar', 5, ...                   % | 'antigo': faixa 3σ (premia oscilar)
                 'sementes_val', 101:120);              % validação: ruídos que o otimizador não vê
end
