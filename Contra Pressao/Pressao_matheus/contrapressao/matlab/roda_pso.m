%% RODA_PSO  Sintonia do PID de contrapressão por PSO, com a função custo da proposta
%
% Plantas, C1, C2 e referências vêm do config_otimizacao (os mesmos dos slides).
% Escolha a planta (A: modelo de 2ª ordem; B: 1ª ordem com atraso), os limites e a
% semente. Imprime a convergência, compara o resultado com C1 e C2 e desenha:
%   1) melhor J por iteração;   2) resposta no cenário de degraus (C1 x PSO).
% No fim, VALIDA: recalcula J com sementes de ruído que o PSO não viu
% (S.custo.sementes_val). Se o J de validação ficar perto de 1, a melhora era sorte
% das sementes usadas na otimização.
%
% Para as 32 execuções da proposta, chame pso_pid com semente = 1..32.

PLANTA  = 'A';                       % 'A' ou 'B'
SEMENTE = 1;                         % semente do PSO (não é a do ruído)
lb = [20   50   0];                  % limites [kp ki kd]
ub = [400 2000 15];
opc = struct('n', 10, 'iter', 50, 'semente', SEMENTE);

% ---- planta, referências e função custo
[S, C1, C2, refA, refB] = config_otimizacao();
if PLANTA == 'A', ref = refA; else, ref = refB; end
fobj = @(g) custo_pid(g, PLANTA, ref, S);

% ---- PSO
tic
[sol, J, hist] = pso_pid(fobj, lb, ub, opc);
t_exec = toc;

% ---- resultado x controladores convencionais
[~, iPSO] = custo_pid(sol, PLANTA, ref, S);
[J1, i1]  = custo_pid(C1,  PLANTA, ref, S);
[J2, i2]  = custo_pid(C2,  PLANTA, ref, S);
fprintf('\nPlanta %s | %d avaliações de J em %.0f s\n\n', PLANTA, hist.n_aval, t_exec);
fprintf('%-6s %8s %8s %7s %7s %8s %7s %7s %8s\n', '', 'kp', 'ki', 'kd', ...
        'Mp %', 'ess mbar', 'Tr s', 'Ts s', 'J');
lin = '%-6s %8.1f %8.1f %7.2f %7.1f %8.2f %7.2f %7.2f %8.3f   partidas/s %.2f\n';
fprintf(lin, 'C1',  C1,  i1.Mp_pct,   i1.ess_mbar,   i1.Tr_s,   i1.Ts_s,   J1, i1.partidas_s);
fprintf(lin, 'C2',  C2,  i2.Mp_pct,   i2.ess_mbar,   i2.Tr_s,   i2.Ts_s,   J2, i2.partidas_s);
fprintf(lin, 'PSO', sol, iPSO.Mp_pct, iPSO.ess_mbar, iPSO.Tr_s, iPSO.Ts_s, J,  iPSO.partidas_s);

% ---- validação: ruídos que o PSO não viu
Sv = S;  Sv.custo.sementes = S.custo.sementes_val;
refv = custo_pid(C1, PLANTA, [], Sv);
Jv2 = custo_pid(C2,  PLANTA, refv, Sv);
[JvP, ivP] = custo_pid(sol, PLANTA, refv, Sv);
fprintf('\nValidação (sementes %d a %d): J C2 = %.3f | J PSO = %.3f (otimização: %.3f) | partidas/s %.2f\n', ...
        Sv.custo.sementes(1), Sv.custo.sementes(end), Jv2, JvP, J, ivP.partidas_s);

% ---- figuras
figure('Color', 'w');
plot(0:numel(hist.J), [hist.J(1); hist.J], 'LineWidth', 1.5); grid on
yline(1, '--k', 'C1');
xlabel('iteração'); ylabel('melhor J');
title(sprintf('Convergência do PSO, planta %s (semente %d)', PLANTA, SEMENTE));

r1 = sim_contrapressao(C1,  PLANTA, 1, S);
rP = sim_contrapressao(sol, PLANTA, 1, S);
figure('Color', 'w', 'Position', [80 80 1000 560]);
subplot(3, 1, [1 2]); hold on; grid on; box on
plot(r1.t, 1000 * r1.p, 'Color', [0.6 0.6 0.6], 'LineWidth', 1.2);
plot(rP.t, 1000 * rP.p, 'Color', [0 0.45 0.74], 'LineWidth', 1.5);
stairs(rP.t, 1000 * rP.sp, 'k--', 'LineWidth', 1.2);
ylabel('pressão real (mbar)');
legend(sprintf('C1 (J = %.3f)', J1), sprintf('PSO (J = %.3f)', J), 'setpoint', ...
       'Location', 'southwest');
title(sprintf('Planta %s, PSO: kp %.1f · ki %.1f · kd %.2f', PLANTA, sol));
subplot(3, 1, 3); hold on; grid on; box on
plot(r1.t, r1.pos, 'Color', [0.6 0.6 0.6]);
plot(rP.t, rP.pos, 'Color', [0 0.45 0.74], 'LineWidth', 1.2);
ylabel('válvula (%)'); xlabel('t (s)');
