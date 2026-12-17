%% PID_MODELO1_CENARIO  C1: IMC sobre o modelo de 2ª ordem (método 1), cenário e métricas
%
% 1. Modelo identificado: G1(s) = (-0,1010 s + 0,7064) / (s² + 78,09 s + 408,5)  [bar/%]
% 2. Ganhos pela tabela do IMC para K/[(τs+1)(σs+1)], com λ = 0,8 s
% 3. Simulação da malha (PID do firmware + válvula + planta A + ruído) no cenário
%    0,06 -> 0,10 -> 0,08 -> 0,04 -> 0,06 bar, 10 s por degrau
% 4. Mp, e_ss, Tr, Ts de cada degrau (média de 5 sementes de ruído) e J
%
% Usa: plantas_contrapressao, sim_contrapressao, metricas_resposta, custo_pid.

% ---- 1. modelo
num = [-0.1010 0.7064];
den = [1 78.09 408.5];
K   = num(2) / den(3);                    % ganho estático (bar/%)
pol = sort(-roots(den));                  % 1/τ e 1/σ
tau = 1 / pol(1);  sig = 1 / pol(2);

% ---- 2. IMC (o zero no semiplano direito é desprezado)
lambda = 0.8;
kp = (tau + sig) / (K * lambda);
Ti = tau + sig;
Td = tau * sig / (tau + sig);
C1 = [kp, kp / Ti, kp * Td];              % [kp ki kd] na forma paralela
C1 = round(C1 .* [10 10 100]) ./ [10 10 100];   % arredondados como foram digitados no ESP32
fprintf('K = %.5f bar/%%, tau = %.3f s, sigma = %.4f s\n', K, tau, sig);
fprintf('C1: kp = %.1f | ki = %.1f | kd = %.2f\n\n', C1);

% ---- 3. simulação na planta A
S = plantas_contrapressao();
S.A.num = num;  S.A.den = den;  S.A.p_off = 0.0209;   % p_off: pressão com a válvula aberta
sementes = 1:5;
for i = sementes
    r = sim_contrapressao(C1, 'A', i, S);
    m = metricas_resposta(r, 'p');        % métricas na pressão real
    Tr = [m.Tr_s];  Tr(isnan(Tr)) = [m(isnan(Tr)).dur_s];       % não chegou: vale
    Tset = [m.Ts_s];  Tset(isnan(Tset)) = [m(isnan(Tset)).dur_s];  % a duração do degrau
    M(:, :, i) = [[m.Mp_pct]' abs([m.ess_mbar])' Tr' Tset'];   %#ok<SAGROW>
end
M = mean(M, 3);                           % degrau x [Mp |e_ss| Tr Ts]

% ---- 4. métricas e J
deg = S.cen.degraus(:, 2);
ant = [S.cen.sp0; deg(1:end-1)];
fprintf('%-16s %7s %12s %7s %7s\n', 'degrau (bar)', 'Mp (%)', '|e_ss| (mbar)', 'Tr (s)', 'Ts (s)');
for q = 1:numel(deg)
    fprintf('%.2f -> %.2f     %7.1f %12.2f %7.2f %7.2f\n', ant(q), deg(q), M(q, :));
end
fprintf('média            %7.1f %12.2f %7.2f %7.2f\n', mean(M, 1));
ref = custo_pid(C1, 'A', [], S);          % referências = métricas do próprio C1
[J, info] = custo_pid(C1, 'A', ref, S);
fprintf('\nJ_A(C1) = %.3f  (referência)   partidas/s = %.2f\n', J, info.partidas_s);

% ---- figura (semente 1)
r = sim_contrapressao(C1, 'A', 1, S);
figure('Color', 'w', 'Position', [80 80 1000 560]);
subplot(3, 1, [1 2]); hold on; grid on; box on
plot(r.t, 1000 * r.y, 'Color', [0.75 0.75 0.75]);
plot(r.t, 1000 * r.p, 'Color', [0 0.45 0.74], 'LineWidth', 1.5);
stairs(r.t, 1000 * r.sp, 'k--', 'LineWidth', 1.2);
for q = 1:numel(deg)
    text(S.cen.degraus(q, 1) + 0.3, 1000 * max(deg) + 55, ...
         sprintf('Mp %.0f %%\nTr %.2f s\nTs %.2f s', M(q, 1), M(q, 3), M(q, 4)), ...
         'FontSize', 9, 'VerticalAlignment', 'top');
end
ylim([0 1000 * max(deg) + 60]);
ylabel('pressão (mbar)');
legend('medida (com ruído)', 'real', 'setpoint', 'Location', 'southwest');
title(sprintf('C1 no modelo 1 (2ª ordem): kp %.1f · ki %.1f · kd %.2f   |   J_A = %.3f', C1, J));
subplot(3, 1, 3); hold on; grid on; box on
stairs(r.t, r.u, 'Color', [0.85 0.33 0.1]);
plot(r.t, r.pos, 'k', 'LineWidth', 1.2);
ylabel('válvula (%)'); xlabel('t (s)');
legend('saída do PID', 'posição', 'Location', 'southwest');
print('-dpng', '-r150', 'pid_modelo1_cenario.png');
