function junta_resultados(arquivos, saida)
%JUNTA_RESULTADOS  Junta resultados de roda_experimento rodados em computadores diferentes.
%
%   junta_resultados({'resultados_A.mat', 'resultados_B.mat'}, 'resultados_otimizacao.mat')

R = [];  REFV = struct();  BASE = struct();
for i = 1:numel(arquivos)
    X = load(arquivos{i});
    R = [R, X.R]; %#ok<AGROW>
    for f = fieldnames(X.REFV)', REFV.(f{1}) = X.REFV.(f{1}); BASE.(f{1}) = X.BASE.(f{1}); end
    S = X.S;  lb = X.lb;  ub = X.ub; %#ok<NASGU>
end
save(saida, 'R', 'REFV', 'BASE', 'S', 'lb', 'ub');
fprintf('%d execuções salvas em %s\n', numel(R), saida);
end
