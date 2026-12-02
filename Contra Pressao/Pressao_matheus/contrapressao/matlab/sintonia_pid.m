%% SINTONIA_PID  Ziegler-Nichols e IMC sobre o tf1 (System Identification)
%
% Planta de projeto: o tf1 de carrega_planta (hoje: degraus 0 -> 60 %),
% levado para bar por % de fechamento:  G(s) = escala * tf1(s).
%
% Regras (todas a partir do degrau do tf1):
%   Z-N curva de reação   tangente no ponto de inflexão -> L, T
%   Z-N malha fechada     Ku e Pu pela margem de ganho do tf1
%   IMC PI e PID          Rivera, Morari & Skogestad sobre o FOPDT (K, T, L_ef),
%                         com lambda = 1, 2 e 3 x L_ef  (regra: lambda >= atraso)
%     L_ef = L da tangente + Ts/2 (amostragem) + banda_partir / v_valv (válvula)
%   + referências: o que funcionou na bancada (250/600), o PID Tuner (se houver
%     a variável C no arquivo de modelos) e o padrão do firmware
%
% Cada sintonia é simulada no Simulink (PID discreto 20 ms, saída 0..90 %,
% anti-windup, malha de posição com banda e velocidade iguais às do firmware)
% com o tf1 e com o nlarx1, com o ganho variando, e com o ruído medido
% (partidas da válvula por segundo).
%
% Ganhos em unidades do firmware:  kp %/bar | ki %/(bar·s) | kd %·s/bar

clear; close all; clc
aqui = fileparts(mfilename('fullpath'));
P = carrega_planta();
G = P.G;
cria_modelo_simulink();

%% ------------------------------------------------------------ parâmetros do tf1
K = dcgain(G);                                      % bar / %
fprintf('tf1 em bar: K = %.6f bar/%%   polos %s   zeros %s   atraso %.3f s\n', K, ...
        mat2str(pole(G).', 3), mat2str(zero(G).', 3), P.G_atraso);

% tangente no ponto de inflexão (curva de reação sobre o degrau do tf1)
[yS, tS] = step(G, 3);
dy = gradient(yS, tS);  [s_max, i] = max(dy);
L  = tS(i) - yS(i) / s_max;                         % onde a tangente cruza o valor inicial
T  = K / s_max;                                     % de L até cruzar o regime
fprintf('Curva de reação do tf1:   L = %.4f s   T = %.4f s   (L/T = %.2f)\n', L, T, L/T);

% Atraso EFETIVO da malha: o tf1 não vê a válvula nem a amostragem. Somam-se
%   Ts/2 (segurador de ordem zero do PID) e o tempo de a válvula atravessar a
%   banda da malha de posição (banda_partir / v_valv).
L_ef = L + P.Ts/2 + P.banda_partir / P.v_valv;
fprintf('Atraso efetivo da malha:  L_ef = %.4f s  (tf1 %.3f + Ts/2 %.3f + banda/v %.3f)\n', ...
        L_ef, L, P.Ts/2, P.banda_partir / P.v_valv);

% ganho e período críticos do tf1
[Gm, ~, Wcg] = margin(G);
Ku = Gm;  Pu = 2*pi / Wcg;
fprintf('Malha fechada do tf1:     Ku = %.1f %%/bar   Pu = %.3f s\n\n', Ku, Pu);

%% ------------------------------------------------------------ regras
R = struct('nome', {}, 'Kp', {}, 'Ti', {}, 'Td', {});
add = @(R, nome, Kp, Ti, Td) [R, struct('nome', nome, 'Kp', Kp, 'Ti', Ti, 'Td', Td)];

% Ziegler-Nichols (curva de reação e oscilação sustentada)
R = add(R, 'ZN-CR PI',  0.9*T/(K*L), L/0.3, 0);
R = add(R, 'ZN-CR PID', 1.2*T/(K*L), 2*L,   0.5*L);
R = add(R, 'ZN-MF PI',  0.45*Ku, Pu/1.2, 0);
R = add(R, 'ZN-MF PID', 0.60*Ku, Pu/2,   Pu/8);

% IMC (Rivera, Morari & Skogestad) sobre o FOPDT K, T, L_ef  ->  lambda >= L_ef
%   PI : Kp = T/(K(lambda+L)),          Ti = T
%   PID: Kp = (2T+L)/(K(2lambda+L)),    Ti = T + L/2,  Td = T L/(2T+L)
for m = [1 2 3]
    lam = m * L_ef;
    R = add(R, sprintf('IMC PI  l=%dL', m), T/(K*(lam + L_ef)), T, 0);
    R = add(R, sprintf('IMC PID l=%dL', m), (2*T + L_ef)/(K*(2*lam + L_ef)), T + L_ef/2, T*L_ef/(2*T + L_ef));
end
for k = 1:numel(R)
    R(k).Ki = R(k).Kp / R(k).Ti;
    R(k).Kd = R(k).Kp * R(k).Td;
end
% referências: o que funcionou na bancada, o PID Tuner (se houver) e o padrão do firmware
R(end+1) = struct('nome', 'bancada 250/600', 'Kp', 250, 'Ti', 250/600, 'Td', 0, 'Ki', 600, 'Kd', 0);
if ~isempty(P.C_tuner)
    C = P.C_tuner;              % unidades normalizadas: divide pela escala para %/bar
    R(end+1) = struct('nome', 'PID Tuner (C)', 'Kp', C.Kp/P.escala, 'Ti', C.Kp/C.Ki, ...
                      'Td', C.Kd/max(C.Kp, eps), 'Ki', C.Ki/P.escala, 'Kd', C.Kd/P.escala);
end
R(end+1) = struct('nome', 'firmware padrao', 'Kp', 50, 'Ti', 50/20, 'Td', 0, 'Ki', 20, 'Kd', 0);
n_ref = 2 + ~isempty(P.C_tuner);                    % linhas que só entram para comparar

%% ------------------------------------------------------------ avaliação
% Robustez de ganho: a faixa dos ensaios ou +-25 % (o ganho local da borboleta
% muda com a posição e o tf1 é linear), o que for maior.
g_rob = [min(min(P.K_ens)/mean(P.K_ens), 0.75), max(max(P.K_ens)/mean(P.K_ens), 1.25)];
fprintf('Robustez: ganho da planta de %.2fx a %.2fx\n\n', g_rob);
s = tf('s');
tem2 = P.tem_nl;
fprintf('%-16s %7s %7s %6s | %-13s | %-13s | %5s | %-10s | %-21s\n', '', '', '', '', ...
        '     tf1', '   nlarx1', 'ganho', ' margens', ' com ruído (nlarx1)');
fprintf('%-16s %7s %7s %6s | %6s %6s | %6s %6s | %5s | %5s %4s | %6s %6s %6s\n', ...
        'regra', 'kp', 'ki', 'kd', 'ITAE', 'Mp mb', 'ITAE', 'Mp mb', 'Mp mb', 'GMdB', 'PM°', ...
        'part/s', 'mov%', 'sp mb');
fprintf('%s\n', repmat('-', 1, 112));
for k = 1:numel(R)
    g = [R(k).Kp R(k).Ki R(k).Kd];
    [R(k).J1, R(k).res1] = avalia_pid(g, P, struct('modelo', 1));
    if tem2, [R(k).J2, R(k).res2] = avalia_pid(g, P, struct('modelo', 2));
    else,    R(k).J2 = R(k).J1;  R(k).res2 = R(k).res1; end
    R(k).MpG = 0;
    for gg = g_rob
        [~, rg] = avalia_pid(g, P, struct('modelo', 1, 'ganho', gg));
        R(k).MpG = max(R(k).MpG, rg.Mp_mbar);
    end
    [~, rn] = avalia_pid(g, P, struct('modelo', 1 + tem2, 'ruido_std', P.ruido_std));
    R(k).partidas = rn.partidas;  R(k).movendo = rn.movendo;
    R(k).sig_p = std(rn.y(rn.t > 10.5 & rn.t < 13));   % trecho em regime (0,08 bar)
    % margens da malha linear: PID com filtro da derivada * tf1 * atraso de Ts/2 (ZOH)
    Cs = g(1) + g(2)/s + g(3)*s/(P.tf_deriv*s + 1);
    Lo = Cs * G;  Lo.InputDelay = Lo.InputDelay + P.Ts/2;
    [gm, pm] = margin(Lo);
    R(k).GMdB = 20*log10(gm);  R(k).PM = pm;
    fprintf('%-16s %7.1f %7.1f %6.2f | %6.3f %6.1f | %6.3f %6.1f | %5.1f | %5.1f %4.0f | %6.2f %6.0f %6.1f\n', ...
        R(k).nome, g, R(k).res1.ITAE, R(k).res1.Mp_mbar, R(k).res2.ITAE, R(k).res2.Mp_mbar, R(k).MpG, ...
        R(k).GMdB, R(k).PM, R(k).partidas, R(k).movendo, 1000*R(k).sig_p);
end

% Escolha: menor ITAE no nlarx1 (melhor fit) entre as regras com
%   sobressinal <= MP_MAX mbar no tf1, no nlarx1 e nos extremos de ganho
%   (em mbar, não em %: a banda de posição faz a pressão andar em saltos de ~8 mbar),
%   margem de ganho >= 6 dB, margem de fase >= 45° e
%   no máximo 1,5 partida da válvula por segundo com o ruído medido.
MP_MAX = 15;                                        % mbar (~2 x o ruído)
ok = [R.MpG] <= MP_MAX & arrayfun(@(r) r.res1.Mp_mbar, R) <= MP_MAX ...
     & arrayfun(@(r) r.res2.Mp_mbar, R) <= MP_MAX ...
     & [R.GMdB] >= 6 & [R.PM] >= 45 & [R.partidas] <= 1.5;
ok(end-n_ref+1:end) = false;                        % referências não concorrem
Jc = [R.J2];  Jc(~ok) = inf;
if any(ok)
    [~, ib] = min(Jc);
    B = R(ib);
    fprintf('\nAtendem aos critérios: %s\n', strjoin({R(ok).nome}, ', '));
    fprintf('>> Escolhido (menor ITAE no nlarx1): %s\n', B.nome);
    fprintf('   No monitor serial do firmware:\n      kp %.1f\n      ki %.1f\n      kd %.2f\n      salvar\n', ...
            B.Kp, B.Ki, B.Kd);
else
    nr = numel(R) - n_ref;
    pen = arrayfun(@(r) max([r.res1.Mp_mbar r.res2.Mp_mbar r.MpG]), R(1:nr));
    [~, ib] = min(pen);
    B = R(ib);
    fprintf('\nNenhuma regra atende a todos os critérios; a de menor sobressinal é %s.\n', B.nome);
end
save(fullfile(aqui, 'resultados_sintonia.mat'), 'R', 'B', 'P', 'Ku', 'Pu', 'L', 'T', 'L_ef', 'K');

%% ------------------------------------------------------------ figuras
cores  = [lines(7); 0.35 0.35 0.35; 0.85 0.45 0.85; 0.55 0.35 0.15; 0.2 0.6 0.6; 0.6 0.6 0.2; 0.9 0.6 0.1; 0 0 0];
nomes  = {'tf1', 'nlarx1'};
for mdl = 1:2
    figure('Name', nomes{mdl}, 'Color', 'w', 'Position', [60 60 1250 800]);
    ax1 = subplot(2, 1, 1); hold on; grid on
    rr = R(1).(sprintf('res%d', mdl));
    stairs(rr.t, rr.r, 'k', 'LineWidth', 1.8, 'DisplayName', 'setpoint');
    for k = 1:numel(R)
        rk = R(k).(sprintf('res%d', mdl));
        plot(rk.t, rk.y, estilo(R(k)), 'Color', cores(k, :), 'LineWidth', 1.2, 'DisplayName', R(k).nome);
    end
    yline(P.P_MAX, 'r:', sprintf('máx. %.2f bar', P.P_MAX), 'HandleVisibility', 'off');
    ylabel('pressão (bar)'); ylim([0 1.3*P.P_MAX]);
    title(sprintf('Planta %s — degraus de setpoint e perturbação de -10 mbar em t = 16 s', nomes{mdl}));
    legend('Location', 'eastoutside');
    ax2 = subplot(2, 1, 2); hold on; grid on
    for k = 1:numel(R)
        rk = R(k).(sprintf('res%d', mdl));
        stairs(rk.t, rk.u, estilo(R(k)), 'Color', cores(k, :), 'LineWidth', 1.0);
    end
    yline(P.u_max, 'r--', 'limite 90 %');
    ylabel('saída do PID (% fech.)'); xlabel('t (s)'); ylim([0 100]);
    p1 = get(ax1, 'Position'); p2 = get(ax2, 'Position'); p2(3) = p1(3); set(ax2, 'Position', p2);
    linkaxes([ax1 ax2], 'x');
    salva(gcf, fullfile(aqui, sprintf('sintonia_%s.png', nomes{mdl})));
end

% robustez do escolhido: ganho da planta nos extremos dos ensaios
figure('Name', 'Robustez', 'Color', 'w', 'Position', [80 80 1100 420]); hold on; grid on
stairs(B.res1.t, B.res1.r, 'k', 'LineWidth', 1.6);
plot(B.res1.t, B.res1.y, 'LineWidth', 1.3);
for gg = g_rob
    [~, rg] = avalia_pid([B.Kp B.Ki B.Kd], P, struct('modelo', 1, 'ganho', gg));
    plot(rg.t, rg.y, '--', 'LineWidth', 1.1);
end
legend('setpoint', 'tf1 nominal', sprintf('ganho %.2fx', g_rob(1)), sprintf('ganho %.2fx', g_rob(2)), ...
       'Location', 'southeast');
ylabel('pressão (bar)'); xlabel('t (s)');
title(sprintf('%s com o ganho da planta na faixa dos 20 ensaios', B.nome));
salva(gcf, fullfile(aqui, 'sintonia_robustez.png'));

% saturação: setpoint inalcançável, com e sem anti-windup
mdl = 'malha_contrapressao';
[~, rs]  = avalia_pid([B.Kp B.Ki B.Kd], P, struct('modelo', 2, 'cenario', 'saturacao'));
set_param([mdl '/PID'], 'AntiWindupMode', 'none');
[~, rsn] = avalia_pid([B.Kp B.Ki B.Kd], P, struct('modelo', 2, 'cenario', 'saturacao'));
set_param([mdl '/PID'], 'AntiWindupMode', 'clamping');
figure('Name', 'Saturação', 'Color', 'w', 'Position', [100 100 1000 600]);
subplot(2, 1, 1); hold on; grid on
stairs(rs.t, rs.r, 'k', 'LineWidth', 1.5);
plot(rs.t, rs.y, 'LineWidth', 1.4); plot(rsn.t, rsn.y, '--', 'LineWidth', 1.4);
yline(P.P_MAX, 'r:', sprintf('máx. observado %.2f bar', P.P_MAX));
legend('setpoint', 'com anti-windup (clamping)', 'sem anti-windup', 'Location', 'northwest');
ylabel('pressão (bar)');
title(sprintf('%s — setpoint de 0,20 bar (inalcançável) entre 4 e 8 s', B.nome));
subplot(2, 1, 2); hold on; grid on
stairs(rs.t, rs.u, 'LineWidth', 1.4); stairs(rsn.t, rsn.u, '--', 'LineWidth', 1.4);
plot(rs.t, rs.pos, ':', 'LineWidth', 1.2);
yline(P.u_max, 'r--', 'limite 90 %'); ylim([0 100]);
legend('u com anti-windup', 'u sem anti-windup', 'posição da válvula', 'Location', 'northwest');
ylabel('% de fechamento'); xlabel('t (s)');
salva(gcf, fullfile(aqui, 'sintonia_saturacao.png'));

% ruído de medição
[~, rr] = avalia_pid([B.Kp B.Ki B.Kd], P, struct('modelo', 2, 'ruido_std', P.ruido_std));
figure('Name', 'Ruído', 'Color', 'w', 'Position', [120 120 1000 550]);
subplot(2, 1, 1); stairs(rr.t, rr.r, 'k', 'LineWidth', 1.4); hold on; grid on
plot(rr.t, rr.y); ylabel('pressão (bar)');
title(sprintf('%s no nlarx1 com o ruído medido (σ = %.1f mbar na pressão filtrada)', B.nome, 1000*P.ruido_std));
subplot(2, 1, 2); stairs(rr.t, rr.u); hold on; grid on; plot(rr.t, rr.pos, ':', 'LineWidth', 1.2);
yline(P.u_max, 'r--', 'limite 90 %'); ylim([0 100]); legend('u (PID)', 'posição da válvula');
ylabel('% de fechamento'); xlabel('t (s)');
salva(gcf, fullfile(aqui, 'sintonia_ruido.png'));

close_system(mdl, 0);

%% =====================================================================
function e = estilo(r)
if r.Td > 0, e = '--'; else, e = '-'; end
end

function salva(fig, arq)
for a = findall(fig, 'Type', 'axes')', a.Toolbar.Visible = 'off'; end
exportgraphics(fig, arq, 'Resolution', 120);
end
