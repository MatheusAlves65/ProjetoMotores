function P = carrega_planta()
%CARREGA_PLANTA  Reúne os modelos identificados (System Identification) e os
%   limites da malha num struct usado pela sintonia e pela simulação.
%
%   >>> AJUSTE AQUI quando refizer a identificação: ARQ_MODELOS e PASTA_ENSAIOS <<<
%
%   Modelos (exportados do System Identification para o workspace e salvos com
%       save(ARQ_MODELOS, 'tf1', 'nlarx1')
%   ). Atual: matlab_degrau60.mat (degraus 0 -> 60 %, 02/12/2026)
%     tf1 = (-0,978 s + 6,84) / (s^2 + 78,1 s + 408,5)   fit 93,4 %
%     nlarx1                                              fit 98,0 %
%     tf1     função de transferência (planta de projeto). Qualquer estrutura:
%             polos, zeros e atraso (IODelay) são aceitos.
%     nlarx1  ARX não-linear (planta de validação). Opcional.
%     C       PID do PID Tuner (só para comparação). Opcional.
%
%   Entrada dos modelos: POSIÇÃO ESTIMADA da válvula (% de fechamento): o curso
%     da válvula não está no modelo, a simulação põe a malha de posição antes.
%   Saída dos modelos: pressão NORMALIZADA (0 = válvula aberta, 1 = regime do
%     degrau). Para bar:  p = p0 + escala * y_normalizado,  com p0 e escala =
%     média dos ensaios (degraus_mq_parametros.csv da PASTA_ENSAIOS).

aqui = fileparts(mfilename('fullpath'));
raiz = fileparts(aqui);

% ======================================================== ARQUIVOS
ARQ_MODELOS   = fullfile(aqui, 'matlab_degrau60.mat');           % tf1, nlarx1 (C opcional)
PASTA_ENSAIOS = fullfile(raiz, 'test', 'logs_degraus_60');      % degraus 0 -> 60 % (02/12/2026)

if ~isfile(ARQ_MODELOS)
    error(['carrega_planta: não achei %s.\n' ...
           'No System Identification, exporte os modelos (To Workspace), renomeie para tf1 e\n' ...
           'nlarx1 e salve:  save(''%s'', ''tf1'', ''nlarx1'')'], ARQ_MODELOS, ARQ_MODELOS);
end
M = load(ARQ_MODELOS);
P.G_norm = tf(M.tf1);                       % normalizada, por % de posição (atraso incluído)
P.G_norm = P.G_norm(1, 1);
P.tem_nl = isfield(M, 'nlarx1');
if P.tem_nl, P.nlarx = M.nlarx1; else, P.nlarx = []; end
if isfield(M, 'C'), P.C_tuner = M.C; else, P.C_tuner = []; end

% ---- escala física (média dos ensaios de degrau)
arq = fullfile(PASTA_ENSAIOS, 'degraus_mq_parametros.csv');
opts = detectImportOptions(arq);
opts = setvartype(opts, 'ensaio', 'string');
E = readtable(arq, opts);
E = E(~startsWith(E.ensaio, "GLOBAL"), :);
P.p0     = mean(E.p0_bar);        % bar, válvula aberta
P.escala = mean(E.dp_bar);        % bar por unidade normalizada (Δp do degrau)
P.K_ens  = E.K_bar_por_pct;       % ganhos de cada ensaio (faixa de incerteza do ganho)

% degrau médio normalizado (para a curva de reação de Ziegler-Nichols)
P.arq_degrau = fullfile(PASTA_ENSAIOS, 'degraus_mq_normalizado_dr60.mat');
P.du_degrau  = 60;                % % de fechamento do degrau dos ensaios

P.G = P.escala * P.G_norm;        % bar por % de fechamento -> ganhos em %/bar
[num, den] = tfdata(P.G_norm, 'v');
P.G_num = num;  P.G_den = den;
P.G_atraso = P.G_norm.IODelay + P.G_norm.InputDelay + P.G_norm.OutputDelay;   % s

% ---- malha do firmware (include/config.h)
P.Ts       = 0.020;   % s, TS_EXTERNO_MS
P.u_min    = 0;       % %, válvula aberta
P.u_max    = 90;      % %, POS_MAX_FECHAMENTO / PID_SAIDA_MAX (não fecha 100 %)
P.tf_deriv = 0.05;    % s, TF_DERIV_S
P.P_MAX    = 0.17;    % bar, maior pressão observada (ensaio estático 01/12, ~85 %)

% ---- malha de posição (atuador, fora do modelo identificado)
P.v_valv       = 117;   % %/s, posição estimada nos degraus 0 -> 60 % (PWM_MAX 170)
P.banda_partir = 5.0;   % %, BANDA_PARTIR: só move se o erro de posição passar disso
P.banda_parar  = 0.7;   % %, BANDA_PARAR: para quando o erro cai abaixo disso
P.Ts_int       = 0.002; % s, TS_INTERNO_US (malha de posição a 500 Hz)

% ---- ruído da pressão medida (desvio-padrão nos logs dos degraus, em regime)
% Medido com a média móvel de 10 amostras (N_MEDIA_MOVEL_P = 10). Desde 04/12 o
% firmware usa N = 1: refazer ruido_std com um log em MANUAL, válvula parada.
P.ruido_std = 0.0070; % bar
P.tau_f     = 0.01;   % s, cor do ruído: só a média do bloco de 20 ms (era 0,10 com a média móvel)
end
