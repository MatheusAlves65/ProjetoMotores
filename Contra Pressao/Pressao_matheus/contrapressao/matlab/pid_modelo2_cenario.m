%% PID_MODELO2_CENARIO  C2: IMC sobre o modelo de 1ª ordem com atraso (método 2), cenário e métricas
%
% 1. Modelo identificado (entrada: posição comandada):
%    G2(s) = 0,00332 e^(-0,157 s) / (0,135 s + 1)   [bar/%]
% 2. Ganhos pela tabela do IMC para K e^(-θs)/(τs+1), linha do PI, com λ = 0,4 s
% 3. Simulação da malha (PID do firmware + válvula + planta B + ruído) no cenário
%    0,06 -> 0,10 -> 0,08 -> 0,04 -> 0,06 bar, 10 s por degrau
% 4. Mp, e_ss, Tr, Ts de cada degrau (média de 5 sementes de ruído) e J_B, com as
%    referências do C1 na mesma planta (J_B = 1 seria igual ao C1)
%
% A planta B do simulador é o mesmo método 2 com a posição ESTIMADA como entrada,
% 0,00342 e^(-0,040 s)/(0,120 s + 1): o percurso da válvula já é simulado à parte,
% então esse percurso sai do atraso (0,157 s -> 0,040 s).
%
% Usa: plantas_contrapressao, sim_contrapressao, metricas_resposta, custo_pid.

% ---- 1. modelo
K = 0.00332;  tau = 0.135;  theta = 0.157;

% ---- 2. IMC, PI
lambda = 0.4;
kp = (2 * tau + theta) / (2 * K * lambda);
Ti = tau + theta / 2;
C2 = [kp, kp / Ti, 0];                    % [kp ki kd] na forma paralela
C2 = round(C2 .* [10 10 100]) ./ [10 10 100];   % arredondados como foram digitados no ESP32
fprintf('K = %.5f bar/%%, tau = %.3f s, theta = %.3f s\n', K, tau, theta);
fprintf('C2: kp = %.1f | ki = %.1f | kd = %.2f\n\n', C2);
C1 = [138.2 722.9 1.77];                  % base de comparação (referências de J)

% ---- 3. simulação na planta B
S = plantas_contrapressao();
S.B.K = 0.00342;  S.B.tau = 0.120;  S.B.theta = 0.040;   % entrada: posição estimada
S.B.p_off = 0.0208;  S.B.u_off = 34.7;                    % pressão e posição no início dos degraus
sementes = 1:5;
for i = sementes
    r = sim_contrapressao(C2, 'B', i, S);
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
ref = custo_pid(C1, 'B', [], S);          % referências = métricas do C1 na planta B
fprintf('ref. (C1)        %7.1f %12.2f %7.2f %7.2f\n', ref.Mp_pct, ref.ess_mbar, ref.Tr_s, ref.Ts_s);
[J, info] = custo_pid(C2, 'B', ref, S);
fprintf('\nJ_B(C2) = %.3f   parcelas Mp/e_ss/Tr/Ts = %s   partidas/s = %.2f\n', ...
        J, mat2str(info.parcelas, 3), info.partidas_s);

% ---- figura (semente 1)
r = sim_contrapressao(C2, 'B', 1, S);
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
title(sprintf('C2 no modelo 2 (1ª ordem com atraso): kp %.1f · ki %.1f · kd %.2f   |   J_B = %.3f', C2, J));
subplot(3, 1, 3); hold on; grid on; box on
stairs(r.t, r.u, 'Color', [0.85 0.33 0.1]);
plot(r.t, r.pos, 'k', 'LineWidth', 1.2);
ylabel('válvula (%)'); xlabel('t (s)');
legend('saída do PID', 'posição', 'Location', 'southwest');
print('-dpng', '-r150', 'pid_modelo2_cenario.png');
