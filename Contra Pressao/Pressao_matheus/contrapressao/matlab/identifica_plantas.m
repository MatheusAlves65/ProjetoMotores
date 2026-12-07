function R = identifica_plantas(desenhar, pasta_dados)
%IDENTIFICA_PLANTAS  Identifica a planta pelos dois métodos, projeta os dois controladores
% convencionais e deixa pronta a função de custo para a otimização bioinspirada.
%
%   identifica_plantas            roda tudo, desenha e salva plantas_identificadas.mat
%   R = identifica_plantas(false) sem figuras
%   identifica_plantas(true, 'C:\...\pasta')  pasta onde estão os dois .mat de dados
%
% Os dados (degraus_0_60_ident.mat e degraus_35_60_ident.mat) são procurados, nesta
% ordem: na pasta dada, em ../test/logs_degraus_60 e ../test/logs_degraus_35_60 (layout
% do repositório), na pasta deste script, na pasta atual e no path do MATLAB.
% Precisam estar junto (ou no path): plantas_contrapressao.m, sim_contrapressao.m,
% metricas_resposta.m e custo_pid.m.
%
% MÉTODO 1: System Identification, 2 polos e 1 zero (tfest), sobre os 8 degraus
%   0 -> 60 % de 02/12 (test/logs_degraus_60). Entrada: posição estimada.
%   -> planta A do simulador e controlador C1 (IMC pela tabela de 2ª ordem, λ = 0,8 s)
% MÉTODO 2: 1ª ordem com atraso (procest 'P1D'), sobre os 12 degraus 35 -> 60 % de
%   04/12 (test/logs_degraus_35_60).
%   - entrada = COMANDO: o modelo da tabela do IMC (o atraso inclui o percurso da
%     válvula) -> controlador C2 (PI pela tabela, λ = 0,4 s)
%   - entrada = POSIÇÃO estimada: a planta B do simulador (a válvula é simulada à parte)
%
% Saídas (também no workspace e em plantas_identificadas.mat):
%   R.S        parâmetros do simulador (plantas_contrapressao com A e B identificadas)
%   R.G1, R.G2cmd, R.G2pos   modelos (tf/idproc se houver a toolbox; senão structs)
%   R.C1, R.C2               [kp ki kd] no formato do firmware
%   R.refA, R.refB           referências de J (métricas do C1 em cada planta)
%   R.JA, R.JB               funções de custo: J = R.JA([kp ki kd])  -> PSO, DE, ABC
%
% Sem a System Identification Toolbox (ou no Octave), usa mínimos quadrados próprios
% (fminsearch) com o mesmo modelo.

if nargin < 1, desenhar = true; end
if nargin < 2, pasta_dados = ''; end
aqui = fileparts(mfilename('fullpath'));
raiz = fileparts(aqui);
for f = {'plantas_contrapressao', 'sim_contrapressao', 'metricas_resposta', 'custo_pid'}
    if ~exist(f{1}, 'file')
        error('identifica_plantas:faltaArquivo', ...
              '%s.m não encontrado: copie-o para %s ou adicione a pasta matlab do repositório ao path.', f{1}, aqui);
    end
end
D1 = load(acha_dados('degraus_0_60_ident.mat',  pasta_dados, aqui, fullfile(raiz, 'test', 'logs_degraus_60')));
D2 = load(acha_dados('degraus_35_60_ident.mat', pasta_dados, aqui, fullfile(raiz, 'test', 'logs_degraus_35_60')));
Ts = double(D1.Ts);
temSI = exist('tfest', 'file') == 2 && exist('procest', 'file') == 2;
fprintf('Identificação com %s\n', ternario(temSI, 'System Identification Toolbox (tfest/procest)', ...
        'mínimos quadrados próprios (sem a toolbox)'));

%% ============================================================ método 1
k1 = D1.t >= -1;                                   % 1 s antes do degrau já basta
if temSI
    d1 = monta_iddata(D1, 'u_pos', k1);
    G1 = tfest(d1, 2, 1);
    [num1, den1] = tfdata(G1, 'v');
else
    [num1, den1] = ajusta_tf2(D1, k1, Ts);
    G1 = struct('num', num1, 'den', den1);
end
num1 = num1 / den1(1);  den1 = den1 / den1(1);
num1 = num1(end-1:end);                            % [n1 n0]
fit1 = fit_pct(D1, k1, @(u) sim_tf2(num1, den1, u, Ts));
K1 = num1(2) / den1(3);
fprintf('\nMÉTODO 1 (System Identification, 2 polos e 1 zero, entrada = posição, %d degraus 0->60 %%)\n', size(D1.y, 2));
fprintf('  G1(s) = (%.5f s + %.5f) / (s² + %.3f s + %.3f)   [bar/%%]\n', num1(1), num1(2), den1(2), den1(3));
fprintf('  K = %.5f bar/%% | polos %s | zero %.2f\n', K1, mat2str(roots(den1).', 4), -num1(2) / num1(1));
fprintf('  fit %.1f %% na curva média | %.1f %% nos ensaios individuais\n', fit1);

%% ============================================================ método 2
k2 = D2.t >= -1;
if temSI
    G2cmd = procest(monta_iddata(D2, 'u_cmd', k2), 'P1D');
    G2pos = procest(monta_iddata(D2, 'u_pos', k2), 'P1D');
    p2c = [G2cmd.Kp G2cmd.Tp1 G2cmd.Td];
    p2p = [G2pos.Kp G2pos.Tp1 G2pos.Td];
else
    p2c = ajusta_fopdt(D2, 'u_cmd', k2, Ts);
    p2p = ajusta_fopdt(D2, 'u_pos', k2, Ts);
    G2cmd = struct('K', p2c(1), 'tau', p2c(2), 'theta', p2c(3));
    G2pos = struct('K', p2p(1), 'tau', p2p(2), 'theta', p2p(3));
end
fit2c = fit_pct(D2, k2, @(u) sim_fopdt(p2c, u, Ts), 'u_cmd');
fit2p = fit_pct(D2, k2, @(u) sim_fopdt(p2p, u, Ts), 'u_pos');
fprintf('\nMÉTODO 2 (1ª ordem com atraso, %d degraus 35->60 %%)\n', size(D2.y, 2));
fprintf('  entrada = comando : G2(s) = %.5f e^(-%.3f s) / (%.3f s + 1)   (tabela do IMC)\n', ...
        p2c(1), p2c(3), p2c(2));
fprintf('                      fit %.1f %% na curva média | %.1f %% nos ensaios individuais\n', fit2c);
fprintf('  entrada = posição : G2(s) = %.5f e^(-%.3f s) / (%.3f s + 1)   (planta B do simulador)\n', ...
        p2p(1), p2p(3), p2p(2));
fprintf('                      fit %.1f %% na curva média | %.1f %% nos ensaios individuais\n', fit2p);

%% ============================================================ controladores convencionais
% C1: IMC, tabela de 2ª ordem K/[(τs+1)(σs+1)] sem o zero no semiplano direito
lam1 = 0.8;
soma = den1(2) / den1(3);  prod_ = 1 / den1(3);      % τ+σ e τσ
kp1 = soma / (K1 * lam1);  Ti1 = soma;  Td1 = prod_ / soma;
C1 = [kp1, kp1 / Ti1, kp1 * Td1];
% C2: IMC, tabela FOPDT (PI): Kp = (2τ+θ)/(2Kλ), Ti = τ + θ/2
lam2 = 0.4;
K2 = p2c(1);  tau2 = p2c(2);  th2 = p2c(3);
kp2 = (2*tau2 + th2) / (2 * K2 * lam2);  Ti2 = tau2 + th2/2;
C2 = [kp2, kp2 / Ti2, 0];
fprintf('\nControladores convencionais (forma do firmware: kp %%/bar, ki %%/(bar·s), kd %%·s/bar)\n');
fprintf('  C1 (IMC 2ª ordem, método 1, λ = %.1f s): kp %.1f  ki %.1f  kd %.2f\n', lam1, C1);
fprintf('  C2 (IMC FOPDT PI, método 2, λ = %.1f s): kp %.1f  ki %.1f  kd %.2f\n', lam2, C2);

%% ============================================================ simulador e função de custo
S = plantas_contrapressao();
S.A = struct('nome', 'A: método 1 (System Identification, 0->60 %)', 'tipo', 'tf2', ...
             'num', num1, 'den', den1, 'p_off', mean(D1.p0), 'u_off', 0);
S.B = struct('nome', 'B: método 2 (FOPDT, 35->60 %)', 'tipo', 'fopdt', ...
             'K', p2p(1), 'tau', p2p(2), 'theta', p2p(3), ...
             'p_off', mean(D2.p0), 'u_off', mean(D2.pos0));
refA = custo_pid(C1, 'A', [], S);
refB = custo_pid(C1, 'B', [], S);
JA = @(g) custo_pid(g, 'A', refA, S);
JB = @(g) custo_pid(g, 'B', refB, S);
fprintf('\nFunção de custo (referência = C1 em cada planta, %d sementes de ruído)\n', numel(S.custo.sementes));
fprintf('  %-6s %8s %8s\n', '', 'planta A', 'planta B');
fprintf('  %-6s %8.3f %8.3f\n', 'C1', JA(C1), JB(C1));
fprintf('  %-6s %8.3f %8.3f\n', 'C2', JA(C2), JB(C2));
fprintf('\nPara otimizar:  load plantas_identificadas;  J = JA([kp ki kd])  (ou JB)\n');

R = struct('S', S, 'G1', G1, 'G2cmd', G2cmd, 'G2pos', G2pos, 'C1', C1, 'C2', C2, ...
           'refA', refA, 'refB', refB, 'JA', JA, 'JB', JB, ...
           'fit', struct('metodo1', fit1, 'metodo2_cmd', fit2c, 'metodo2_pos', fit2p));
save(fullfile(aqui, 'plantas_identificadas.mat'), 'S', 'G1', 'G2cmd', 'G2pos', 'C1', 'C2', ...
     'refA', 'refB', 'JA', 'JB');
for f = {'S', 'G1', 'G2cmd', 'G2pos', 'C1', 'C2', 'refA', 'refB', 'JA', 'JB'}
    assignin('base', f{1}, R.(f{1}));
end

%% ============================================================ figuras
if desenhar
    figure('Name', 'Identificação: dois métodos', 'Color', 'w', 'Position', [60 60 1200 450]);
    subplot(1, 2, 1); hold on; grid on
    t = D1.t(k1);
    plot(t, 1000 * D1.y(k1, :), 'Color', [0.75 0.75 0.75]);
    plot(t, 1000 * mean(sim_cols(@(u) sim_tf2(num1, den1, u, Ts), D1.u_pos(k1, :)), 2), 'b', 'LineWidth', 2);
    title(sprintf('Método 1: tf 2 polos 1 zero (fit %.1f %%)', fit1(1))); xlabel('t (s)'); ylabel('\Deltap (mbar)');
    subplot(1, 2, 2); hold on; grid on
    t = D2.t(k2);
    plot(t, 1000 * D2.y(k2, :), 'Color', [0.75 0.75 0.75]);
    plot(t, 1000 * mean(sim_cols(@(u) sim_fopdt(p2c, u, Ts), D2.u_cmd(k2, :)), 2), 'r', 'LineWidth', 2);
    plot(t, 1000 * mean(sim_cols(@(u) sim_fopdt(p2p, u, Ts), D2.u_pos(k2, :)), 2), 'm--', 'LineWidth', 2);
    legend({'ensaios', '', '', '', '', '', '', '', '', '', '', '', 'FOPDT (comando)', 'FOPDT (posição)'}, ...
           'Location', 'southeast');
    title(sprintf('Método 2: FOPDT (fit %.1f %% / %.1f %%)', fit2c(1), fit2p(1))); xlabel('t (s)');
end
end

%% ===================================================================== auxiliares
function d = monta_iddata(D, campo, k)
n = size(D.y, 2);  ex = cell(1, n);
for j = 1:n
    ex{j} = iddata(D.y(k, j), D.(campo)(k, j), double(D.Ts), 'Tstart', D.t(find(k, 1)));
end
d = merge(ex{:});
end

function y = sim_tf2(num, den, u, Ts)
% (n1 s + n0)/(s² + a1 s + a0), ZOH, estado inicial zero
A = [0 1; -den(3) -den(2)];  B = [0; 1];  C = [num(2) num(1)];
M = expm([A B; 0 0 0] * Ts);  Ad = M(1:2, 1:2);  Bd = M(1:2, 3);
x = [0; 0];  y = zeros(size(u));
for k = 1:numel(u)
    y(k) = C * x;  x = Ad * x + Bd * u(k);
end
end

function y = sim_fopdt(p, u, Ts)
% K e^(-θs)/(τs+1), ZOH, atraso fracionário por interpolação linear
K = p(1);  tau = p(2);  th = p(3);
N = th / Ts;  i0 = floor(N);  fr = N - i0;
ue = [zeros(i0 + 1, 1); u(:)];
ud = (1 - fr) * ue(2:numel(u) + 1) + fr * ue(1:numel(u));
a = exp(-Ts / tau);  y = zeros(size(u(:)));
for k = 2:numel(u)
    y(k) = a * y(k-1) + K * (1 - a) * ud(k-1);
end
end

function Y = sim_cols(f, U)
Y = zeros(size(U));
for j = 1:size(U, 2), Y(:, j) = f(U(:, j)); end
end

function f = fit_pct(D, k, sim, campo)
% fit NRMSE (como o compare do MATLAB): f = [na curva média, nos ensaios individuais]
%  - média dos degraus: é o que o ident mostra quando a identificação é feita na curva
%    média (o ruído cai com √n), comparável aos slides
%  - ensaios individuais: todos os degraus juntos, com o ruído de cada um
if nargin < 4, campo = 'u_pos'; end
Y = D.y(k, :);  U = D.(campo)(k, :);
Yh = sim_cols(sim, U);
nr = @(a, b) 100 * (1 - norm(a(:) - b(:)) / norm(a(:) - mean(a(:))));
f = [nr(mean(Y, 2), mean(Yh, 2)), nr(Y, Yh)];
end

function p = ajusta_fopdt(D, campo, k, Ts)
Y = D.y(k, :);  U = D.(campo)(k, :);
custo = @(q) sum(sum((Y - sim_cols(@(u) sim_fopdt([q(1) abs(q(2)) abs(q(3))], u, Ts), U)).^2));
melhor = Inf;
for th0 = 0:0.04:0.3                                  % vários pontos de partida para θ
    [q, c] = fminsearch(custo, [0.0034 0.12 th0], optimset('Display', 'off', 'MaxFunEvals', 2000));
    if c < melhor, melhor = c; p = [q(1) abs(q(2)) abs(q(3))]; end
end
end

function [num, den] = ajusta_tf2(D, k, Ts)
Y = D.y(k, :);  U = D.u_pos(k, :);
q0 = [-0.1010 0.7064 78.09 408.5];                     % partida: o tf1 antigo
custo = @(q) sum(sum((Y - sim_cols(@(u) sim_tf2(q(1:2), [1 q(3) q(4)], u, Ts), U)).^2));
q = fminsearch(custo, q0, optimset('Display', 'off', 'MaxFunEvals', 4000, 'MaxIter', 4000));
num = q(1:2);  den = [1 q(3) q(4)];
end

function arq = acha_dados(nome, pasta_dados, aqui, pasta_repo)
% procura o .mat de dados em vários lugares e dá um erro claro se não achar
cand = {};
if ~isempty(pasta_dados), cand{end+1} = fullfile(pasta_dados, nome); end
cand = [cand, {fullfile(pasta_repo, nome), fullfile(aqui, nome), fullfile(pwd, nome)}];
for i = 1:numel(cand)
    if exist(cand{i}, 'file') == 2, arq = cand{i}; return; end
end
w = which(nome);
if ~isempty(w), arq = w; return; end
error('identifica_plantas:faltaDados', ['%s não encontrado. Procurei em:\n  %s\n' ...
      'Copie-o da pasta test/ do repositório para a pasta deste script, ou chame\n' ...
      '  identifica_plantas(true, ''pasta onde está o arquivo'')'], nome, strjoin(cand, '\n  '));
end

function r = ternario(c, a, b)
if c, r = a; else, r = b; end
end
