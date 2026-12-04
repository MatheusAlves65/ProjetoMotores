%% CURVA_REACAO_ZN  Método da curva de reação de Ziegler-Nichols (tangente no
% ponto de inflexão), como na figura clássica (Ogata):
%
%   c(t) = resposta ao degrau; a tangente no ponto de inflexão (maior inclinação)
%   cruza o valor inicial em t = L e o valor final K em t = L + T.
%
% Aplicado a duas curvas:
%   1) degrau do tf1 (em bar), entrada = posição estimada (o que a sintonia usa)
%   2) degrau MEDIDO (média dos 8 ensaios 0 -> 60 %), entrada = posição COMANDADA:
%      é o ensaio de malha aberta "de verdade", com a válvula dentro
%
% K do processo = variação da saída / variação da entrada  [bar/%]
% Ganhos de Ziegler-Nichols (curva de reação):
%   P  : Kp = T/(K L)
%   PI : Kp = 0,9 T/(K L),  Ti = L/0,3
%   PID: Kp = 1,2 T/(K L),  Ti = 2 L,  Td = 0,5 L
% Firmware: ki = Kp/Ti, kd = Kp*Td

clear; close all; clc
aqui = fileparts(mfilename('fullpath'));
P = carrega_planta();
du = 60;                                            % % de fechamento do degrau

%% 1) tf1 (degrau de 60 % em posição -> pressão em bar)
[y1, t1] = step(du * P.G, 3);                       % variação de pressão (bar)
R1 = tangente_inflexao(t1, y1, du);

%% 2) degrau medido: média normalizada dos 8 ensaios, em bar
D  = load(P.arq_degrau);
t2 = D.t_s(:);  y2 = P.escala * D.pressao_bar(:);   % variação de pressão (bar)
k  = t2 >= 0 & t2 <= 3;
R2 = tangente_inflexao(t2(k), y2(k), du, 7);                 % suaviza 7 amostras (140 ms) para a derivada

%% resultados
fprintf('%-34s %9s %8s %8s %6s\n', 'curva', 'K bar/%', 'L s', 'T s', 'L/T');
fprintf('%-34s %9.6f %8.4f %8.4f %6.2f\n', 'tf1 (posição estimada)', R1.K, R1.L, R1.T, R1.L/R1.T);
fprintf('%-34s %9.6f %8.4f %8.4f %6.2f\n', 'degrau medido (posição comandada)', R2.K, R2.L, R2.T, R2.L/R2.T);
fprintf('\nGanhos de Ziegler-Nichols (unidades do firmware):\n');
fprintf('%-34s %-4s %8s %8s %8s\n', 'curva', '', 'kp', 'ki', 'kd');
for c = {{'tf1', R1}, {'degrau medido', R2}}
    nome = c{1}{1};  R = c{1}{2};  a = R.T / (R.K * R.L);
    fprintf('%-34s %-4s %8.1f %8s %8s\n', nome, 'P', a, '-', '-');
    fprintf('%-34s %-4s %8.1f %8.1f %8s\n', '', 'PI', 0.9*a, 0.9*a/(R.L/0.3), '-');
    fprintf('%-34s %-4s %8.1f %8.1f %8.2f\n', '', 'PID', 1.2*a, 1.2*a/(2*R.L), 1.2*a*0.5*R.L);
end

%% figuras no estilo da figura clássica
figura(t1, y1, R1, 'Curva de reação do tf1 (degrau de 60 % na posição estimada)', ...
       fullfile(aqui, 'curva_reacao_tf1.png'));
figura(t2(k), y2(k), R2, 'Curva de reação medida (média dos 8 degraus de 0 a 60 %)', ...
       fullfile(aqui, 'curva_reacao_medida.png'));

%% =====================================================================
function figura(t, y, R, titulo, arq)
% Figura no estilo clássico: c(t), tangente no ponto de inflexão, K, L e T cotados
f  = figure('Color', 'w', 'Position', [100 100 860 560]);
hold on; box off
cz = [0.35 0.35 0.35];
ymin = min(0, min(y));
yl = [ymin - 0.22*R.yf, 1.2*R.yf];                   % espaço embaixo para as cotas
plot(t, y, 'k', 'LineWidth', 2.4);                                   % c(t)
tt = linspace(R.L - 0.04, R.L + R.T + 0.05, 50);
plot(tt, R.s * (tt - R.L), 'Color', cz, 'LineWidth', 1.1);           % tangente
plot([0 max(t)], [R.yf R.yf], 'Color', cz, 'LineWidth', 1);          % valor final K
plot([0 max(t)], [0 0], 'k', 'LineWidth', 0.8);                      % eixo t
plot(R.ti, R.yi, 'ko', 'MarkerFaceColor', 'k', 'MarkerSize', 7);     % inflexão
plot([R.L R.L], [yl(1)+0.02*R.yf 0], 'k:', 'LineWidth', 1);          % linhas de cota
plot([R.L+R.T R.L+R.T], [yl(1)+0.02*R.yf R.yf], 'k:', 'LineWidth', 1);
plot([0 0], [yl(1)+0.02*R.yf ymin], 'k:', 'LineWidth', 1);
% cotas L e T (setas desenhadas com marcadores)
yc = ymin - 0.10*R.yf;
cota(0, R.L, yc);  cota(R.L, R.L + R.T, yc);
text(R.L/2, yc - 0.06*R.yf, 'L', 'HorizontalAlignment', 'center', 'FontSize', 12, 'FontAngle', 'italic');
text(R.L + R.T/2, yc - 0.06*R.yf, 'T', 'HorizontalAlignment', 'center', 'FontSize', 12, 'FontAngle', 'italic');
% rótulos
text(-0.012*max(t), R.yf, 'K·Δu', 'HorizontalAlignment', 'right', 'FontSize', 11);
text(R.ti + 0.02*max(t), R.yi, 'ponto de inflexão', 'FontSize', 10);
xt = R.L + 0.8*R.T;
text(xt - 0.015*max(t), R.s*(xt - R.L), 'tangente no ponto de inflexão', 'FontSize', 10, ...
     'HorizontalAlignment', 'right');
text(0.55*max(t), 0.45*R.yf, { ...
    sprintf('K = %.4f bar / %d %% = %.6f bar/%%', R.yf, round(R.yf/R.K), R.K), ...
    sprintf('L = %.3f s', R.L), sprintf('T = %.3f s', R.T), ...
    sprintf('L/T = %.2f', R.L/R.T)}, 'FontSize', 11, 'EdgeColor', [0.7 0.7 0.7], ...
    'BackgroundColor', 'w', 'Margin', 6);
xlim([-0.06*max(t) max(t)]);  ylim(yl);
xlabel('t (s)');  ylabel('c(t) = variação da pressão (bar)');
title(titulo);
ax = gca; ax.Toolbar.Visible = 'off';
exportgraphics(f, arq, 'Resolution', 140);
end

function cota(x0, x1, y)
% segmento horizontal com setas nas duas pontas
plot([x0 x1], [y y], 'k', 'LineWidth', 1);
plot(x0, y, 'k<', 'MarkerFaceColor', 'k', 'MarkerSize', 5);
plot(x1, y, 'k>', 'MarkerFaceColor', 'k', 'MarkerSize', 5);
end
