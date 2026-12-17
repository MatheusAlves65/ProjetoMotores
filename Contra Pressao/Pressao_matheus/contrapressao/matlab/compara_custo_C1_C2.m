%% COMPARA_CUSTO_C1_C2  Função de custo dos dois controladores convencionais nas duas plantas
%
%   C1: IMC pela tabela de 2ª ordem sobre o tf1 (planta A), λ = 0,8 s
%   C2: IMC pela tabela de 1ª ordem com atraso sobre o modelo B, PI com λ = 0,4 s
%
% Para cada planta, as referências de J são as métricas do C1 nela (J_C1 ≈ 1).
% Imprime as métricas e J, e desenha a resposta de cada controlador.
% MAPA = true também varre kp × ki (kd = 0) e desenha J (demora alguns minutos).

MAPA = false;
FIGURAS = true;

S  = plantas_contrapressao();
S.custo.sementes = 1:20;        % aqui vale gastar: J de uma semente só varia ~±25 %
Cs = {'C1 IMC 2a ordem (lambda 0,8 s)', [138.2 722.9 1.77]; ...
      'C2 IMC FOPDT, PI (lambda 0,4 s)', [160.8 753.0 0]};
plantas = {'A', 'B'};

REF = struct();
for ip = 1:2
    pl = plantas{ip};
    REF.(pl) = custo_pid(Cs{1, 2}, pl, [], S);
    fprintf('\n=== Planta %s\n', S.(pl).nome);
    fprintf('  referências (C1): Mp %.1f %% | e_ss %.2f mbar | Tr %.2f s | Ts %.2f s\n', ...
            REF.(pl).Mp_pct, REF.(pl).ess_mbar, REF.(pl).Tr_s, REF.(pl).Ts_s);
    fprintf('  %-32s %7s %8s %6s %6s %8s %7s\n', 'controlador', 'Mp %', 'ess mbar', ...
            'Tr s', 'Ts s', 'part/s', 'J ± erro da média');
    for ic = 1:size(Cs, 1)
        [J, in] = custo_pid(Cs{ic, 2}, pl, REF.(pl), S);
        fprintf('  %-32s %7.1f %8.2f %6.2f %6.2f %8.2f %7.3f ± %.3f (desvio entre sementes %.2f)\n', ...
                Cs{ic, 1}, in.Mp_pct, in.ess_mbar, in.Tr_s, in.Ts_s, in.partidas_s, J, ...
                std(in.J_sementes) / sqrt(numel(in.J_sementes)), std(in.J_sementes));
    end
end

% ---- respostas (semente 1)
if FIGURAS
figure('Name', 'C1 x C2', 'Color', 'w', 'Position', [60 60 1200 700]);
cores = [0 0.45 0.74; 0.85 0.33 0.1];
for ip = 1:2
    pl = plantas{ip};
    subplot(2, 2, ip); hold on; grid on
    for ic = 1:size(Cs, 1)
        r = sim_contrapressao(Cs{ic, 2}, pl, 1, S);
        plot(r.t, 1000 * r.p, 'Color', cores(ic, :), 'LineWidth', 1.2, 'DisplayName', Cs{ic, 1});
    end
    stairs(r.t, 1000 * r.sp, 'k', 'LineWidth', 1.3, 'DisplayName', 'setpoint');
    ylabel('pressão real (mbar)'); title(['Planta ' S.(pl).nome]); legend('Location', 'best');
    subplot(2, 2, ip + 2); hold on; grid on
    for ic = 1:size(Cs, 1)
        r = sim_contrapressao(Cs{ic, 2}, pl, 1, S);
        stairs(r.t, r.pos, 'Color', cores(ic, :), 'LineWidth', 1.1);
    end
    ylabel('posição do motor (%)'); xlabel('t (s)');
end
end

% ---- mapa de J (kd = 0)
if MAPA
    KP = logspace(log10(40), log10(600), 13);
    KI = logspace(log10(100), log10(4000), 13);
    figure('Name', 'Mapa de J', 'Color', 'w', 'Position', [80 80 1200 500]);
    for ip = 1:2
        pl = plantas{ip};
        Jm = zeros(numel(KI), numel(KP));
        for i = 1:numel(KI)
            for j = 1:numel(KP)
                Jm(i, j) = custo_pid([KP(j) KI(i) 0], pl, REF.(pl), S);
            end
            fprintf('  mapa %s: %d/%d\n', pl, i, numel(KI));
        end
        subplot(1, 2, ip);
        imagesc(log10(KP), log10(KI), min(Jm, 3)); axis xy; colormap(flipud(gray)); colorbar
        hold on
        plot(log10(Cs{1, 2}(1)), log10(Cs{1, 2}(2)), 'wo', 'MarkerFaceColor', 'b', 'MarkerSize', 8);
        plot(log10(Cs{2, 2}(1)), log10(Cs{2, 2}(2)), 'wo', 'MarkerFaceColor', 'r', 'MarkerSize', 8);
        [~, im] = min(Jm(:)); [i, j] = ind2sub(size(Jm), im);
        plot(log10(KP(j)), log10(KI(i)), 'ks', 'MarkerSize', 10, 'LineWidth', 2);
        xlabel('log_{10} kp'); ylabel('log_{10} ki');
        title(sprintf('Planta %s: J (kd = 0), mínimo %.2f em kp %.0f, ki %.0f', pl, Jm(im), KP(j), KI(i)));
    end
end
