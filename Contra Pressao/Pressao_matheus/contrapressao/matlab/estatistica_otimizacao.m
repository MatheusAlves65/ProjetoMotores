%% ESTATISTICA_OTIMIZACAO  Análise das 32 execuções de PSO, DE e ABC (proposta)
%
% Lê resultados_otimizacao.mat (de roda_experimento) e, para cada planta:
%  1. resumo de J_val (validação), J_opt (otimização) e partidas/s por algoritmo
%  2. normalidade de J_val em cada algoritmo (Lilliefors; Shapiro-Wilk não vem no MATLAB)
%  3. Kruskal-Wallis entre os três algoritmos (α = 0,05)
%  4. se houver diferença: Wilcoxon rank-sum par a par (α = 0,05; também mostra o
%     limite de Bonferroni, 0,05/3, para comparações múltiplas)
%  5. cada algoritmo contra o C1: Wilcoxon signed-rank de J_val − 1 (J_val < 1 é
%     melhor que o C1 com significância?)
%  6. figuras: boxplot de J_val e de partidas/s; convergência mediana
%
% Usa lillietest, kruskalwallis, ranksum e signrank (Statistics and Machine Learning
% Toolbox). J_val é o J com as sementes de ruído de validação, que nenhum algoritmo
% viu na otimização: é ele que mede o desempenho.

ARQ = 'resultados_otimizacao.mat';
ALFA = 0.05;
load(ARQ, 'R', 'BASE');
ALGS = {'PSO', 'DE', 'ABC'};
cores = [0 0.45 0.74; 0.85 0.33 0.10; 0.47 0.67 0.19];
plantas = unique({R.planta});

for ip = 1:numel(plantas)
    pl = plantas{ip};
    fprintf('\n================ PLANTA %s ================\n', pl);
    fprintf('C1: J_val = 1,000 (referência), partidas/s %.2f | C2: J_val = %.3f, partidas/s %.2f\n\n', ...
            BASE.(pl).partidas_C1, BASE.(pl).J_val_C2, BASE.(pl).partidas_C2);

    % ---- 1. resumo
    G = cell(1, 3);  P = cell(1, 3);  Jo = cell(1, 3);
    fprintf('%-4s %3s | %-38s | %-13s | %s\n', 'alg', 'n', ...
            'J_val: mediana [mín máx] média', 'J_opt mediana', 'partidas/s mediana');
    for ia = 1:3
        k = strcmp({R.alg}, ALGS{ia}) & strcmp({R.planta}, pl);
        G{ia} = [R(k).J_val]';  P{ia} = [R(k).partidas_s]';  Jo{ia} = [R(k).J_opt]';
        if isempty(G{ia}), continue, end
        resumo = sprintf('%.3f [%.3f %.3f] %.3f', median(G{ia}), min(G{ia}), ...
                         max(G{ia}), mean(G{ia}));
        fprintf('%-4s %3d | %-38s | %-13.3f | %.2f\n', ALGS{ia}, numel(G{ia}), resumo, ...
                median(Jo{ia}), median(P{ia}));
    end
    ok = ~cellfun(@isempty, G);
    if sum(ok) < 2, fprintf('Poucos algoritmos com resultados.\n'); continue, end

    % ---- 2. normalidade
    fprintf('\nNormalidade de J_val (Lilliefors, α = %.2f):\n', ALFA);
    for ia = find(ok)
        if numel(G{ia}) >= 4
            [hn, pn] = lillietest(G{ia}, 'Alpha', ALFA, 'MCTol', 1e-3);   % p por Monte Carlo (a tabela só vai até 0,5)
            fprintf('  %-4s p = %.3f -> %s\n', ALGS{ia}, pn, ...
                    ifelse(hn, 'NÃO normal', 'normalidade não rejeitada'));
        end
    end

    % ---- 3. Kruskal-Wallis
    x = vertcat(G{ok});
    g = repelem(ALGS(ok), cellfun(@numel, G(ok)))';
    pkw = kruskalwallis(x, g, 'off');
    fprintf('\nKruskal-Wallis entre os algoritmos: p = %.4f -> %s\n', pkw, ...
            ifelse(pkw < ALFA, 'há diferença entre eles', 'sem diferença significativa'));

    % ---- 4. Wilcoxon rank-sum par a par
    if pkw < ALFA
        fprintf('Wilcoxon rank-sum par a par (α = %.2f; Bonferroni: %.4f):\n', ALFA, ALFA / 3);
        pares = nchoosek(find(ok), 2);
        for q = 1:size(pares, 1)
            a = pares(q, 1);  b = pares(q, 2);
            pw = ranksum(G{a}, G{b});
            melhor = ALGS{a};  if median(G{b}) < median(G{a}), melhor = ALGS{b}; end
            fprintf('  %-4s x %-4s p = %.4f -> %s\n', ALGS{a}, ALGS{b}, pw, ...
                    ifelse(pw < ALFA, ['diferentes (melhor: ' melhor ')'], 'sem diferença'));
        end
    end

    % ---- 5. contra o C1
    fprintf('\nContra o C1 (Wilcoxon signed-rank, J_val − 1; unilateral, J_val < 1):\n');
    for ia = find(ok)
        ps = signrank(G{ia} - 1, 0, 'tail', 'left');
        fprintf('  %-4s mediana %.3f, p = %.4f -> %s\n', ALGS{ia}, median(G{ia}), ps, ...
                ifelse(ps < ALFA, 'melhor que o C1', 'não é melhor que o C1'));
    end

    % ---- 6. figuras
    figure('Color', 'w', 'Position', [60 + 40*ip 60 1100 420], 'Name', ['Planta ' pl]);
    subplot(1, 2, 1); hold on; grid on; box on
    boxplot(x, g);  yline(1, '--k', 'C1');
    ylabel('J de validação'); title(sprintf('Planta %s: J_{val} (32 execuções)', pl));
    subplot(1, 2, 2); hold on; grid on; box on
    boxplot(vertcat(P{ok}), g);  yline(BASE.(pl).partidas_C1, '--k', 'C1');
    ylabel('partidas da válvula por segundo'); title(sprintf('Planta %s: esforço', pl));
    print('-dpng', '-r150', sprintf('boxplot_planta%s.png', pl));

    figure('Color', 'w', 'Name', ['Convergência ' pl]); hold on; grid on; box on
    for ia = find(ok)
        k = find(strcmp({R.alg}, ALGS{ia}) & strcmp({R.planta}, pl));
        av = 10:10:510;  M = nan(numel(k), numel(av));
        for q = 1:numel(k)               % melhor J até cada número de avaliações
            for c = 1:numel(av)
                j = find(R(k(q)).hist_aval <= av(c), 1, 'last');
                if ~isempty(j), M(q, c) = R(k(q)).hist_J(j); end
            end
        end
        med = nan(1, numel(av));
        for c = 1:numel(av)
            v = M(~isnan(M(:, c)), c);
            if ~isempty(v), med(c) = median(v); end
        end
        plot(av, med, 'Color', cores(ia, :), 'LineWidth', 1.5, ...
             'DisplayName', ALGS{ia});
    end
    yline(1, '--k', 'C1', 'HandleVisibility', 'off');
    xlabel('avaliações de J'); ylabel('melhor J (mediana das execuções)');
    title(sprintf('Planta %s: convergência', pl)); legend('Location', 'northeast');
    print('-dpng', '-r150', sprintf('convergencia_planta%s.png', pl));
end

function s = ifelse(c, a, b)
if c, s = a; else, s = b; end
end
