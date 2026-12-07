function [sol, J, hist] = abc_pid(fobj, lb, ub, opc)
%ABC_PID  Sintonia do PID por colônia artificial de abelhas (ABC, Karaboga).
%
%   [sol, J, hist] = abc_pid(fobj, lb, ub)
%   [sol, J, hist] = abc_pid(fobj, lb, ub, opc)
%
%   fobj   função custo, J = fobj([kp ki kd]); ex.: @(g) custo_pid(g, 'A', refA, S)
%   lb, ub limites de busca [kp ki kd]
%   opc    (opcional) campos: NP (tamanho da colônia, 20 -> 10 fontes de alimento),
%          limit (20), max_aval (510), semente (1), mostrar (true)
%   sol    melhores ganhos [kp ki kd];  J  custo de sol
%   hist   .J (melhor J após cada ciclo), .aval (avaliações até ali),
%          .pos (melhor posição), .n_aval (total)
%
%   Baseado no abc.m da disciplina (runABC de D. Karaboga, versão do prof. Muñoz):
%    - fase das operárias: v_ij = x_ij + φ(x_ij − x_kj), φ em [−1, 1], uma variável j
%    - observadoras: prob = 0,9·J/max(J) + 0,1; a fonte i recebe uma observadora
%      se rand > prob(i) (fontes com J menor são visitadas mais vezes)
%    - escoteira: a fonte com mais tentativas sem melhora (> limit) é trocada por
%      uma aleatória (uma por ciclo)
%   Mudanças:
%    - função custo passada como argumento (custo_pid) e limites por variável
%    - a escoteira zera o contador da fonte trocada (no abc.m ficou "Bas(ind) = 0",
%      nome do runABC original, e trial(ind) nunca zerava: depois do primeiro
%      abandono, a mesma fonte era trocada em todo ciclo)
%    - para por número de avaliações (max_aval = 510, o mesmo do PSO e do DE), não
%      por ciclos: cada ciclo gasta 2·FoodNumber avaliações + a escoteira
%    - semente como argumento: cada uma das 32 execuções usa uma semente

d = struct('NP', 20, 'limit', 20, 'max_aval', 510, 'semente', 1, 'mostrar', true);
if nargin >= 4 && ~isempty(opc)
    for f = fieldnames(opc)', d.(f{1}) = opc.(f{1}); end
end
rng(d.semente, 'twister');

lb = lb(:)';  ub = ub(:)';
D = numel(lb);
FoodNumber = d.NP / 2;

%% Fontes de alimento iniciais
Foods = lb + (ub - lb) .* rand(FoodNumber, D);
ObjVal = zeros(1, FoodNumber);
for i = 1:FoodNumber
    ObjVal(i) = fobj(Foods(i, :));
end
n_aval = FoodNumber;
trial = zeros(1, FoodNumber);
[J, ib] = min(ObjVal);  sol = Foods(ib, :);

ciclos_max = ceil((d.max_aval - FoodNumber) / (2 * FoodNumber)) + 1;
hist = struct('J', zeros(ciclos_max, 1), 'aval', zeros(ciclos_max, 1), ...
              'pos', zeros(ciclos_max, D), 'n_aval', 0);
if d.mostrar
    fprintf('ciclo %3d | J = %.4f | kp %7.2f  ki %7.2f  kd %6.3f\n', 0, J, sol);
end

ciclo = 0;
while n_aval < d.max_aval
    ciclo = ciclo + 1;

    %% Operárias: cada fonte gera uma vizinha
    for i = 1:FoodNumber
        if n_aval >= d.max_aval, break, end
        [Foods, ObjVal, trial] = vizinha(i, Foods, ObjVal, trial);
        n_aval = n_aval + 1;
    end

    %% Observadoras: escolhem as fontes pela qualidade
    prob = 0.9 * ObjVal / max(ObjVal) + 0.1;
    i = 1;  t = 0;
    while t < FoodNumber && n_aval < d.max_aval
        if rand > prob(i)
            t = t + 1;
            [Foods, ObjVal, trial] = vizinha(i, Foods, ObjVal, trial);
            n_aval = n_aval + 1;
        end
        i = mod(i, FoodNumber) + 1;
    end

    %% Melhor fonte até aqui
    [Jc, ic] = min(ObjVal);
    if Jc < J
        J = Jc;  sol = Foods(ic, :);
    end

    %% Escoteira: abandona a fonte esgotada
    [tmax, ie] = max(trial);
    if tmax > d.limit && n_aval < d.max_aval
        Foods(ie, :) = lb + (ub - lb) .* rand(1, D);
        ObjVal(ie) = fobj(Foods(ie, :));
        n_aval = n_aval + 1;
        trial(ie) = 0;
        if ObjVal(ie) < J
            J = ObjVal(ie);  sol = Foods(ie, :);
        end
    end

    hist.J(ciclo) = J;  hist.aval(ciclo) = n_aval;  hist.pos(ciclo, :) = sol;
    if d.mostrar
        fprintf('ciclo %3d | J = %.4f | kp %7.2f  ki %7.2f  kd %6.3f | %d aval.\n', ...
                ciclo, J, sol, n_aval);
    end
end

hist.J = hist.J(1:ciclo);  hist.aval = hist.aval(1:ciclo);  hist.pos = hist.pos(1:ciclo, :);
hist.n_aval = n_aval;

    function [Foods, ObjVal, trial] = vizinha(i, Foods, ObjVal, trial)
        % v_ij = x_ij + φ(x_ij − x_kj), j e k ≠ i sorteados, φ em [−1, 1]
        j = fix(rand * D) + 1;
        k = fix(rand * FoodNumber) + 1;
        while k == i
            k = fix(rand * FoodNumber) + 1;
        end
        s = Foods(i, :);
        s(j) = Foods(i, j) + (Foods(i, j) - Foods(k, j)) * (rand - 0.5) * 2;
        s = min(max(s, lb), ub);
        Js = fobj(s);
        if Js < ObjVal(i)                  % seleção gulosa
            Foods(i, :) = s;  ObjVal(i) = Js;  trial(i) = 0;
        else
            trial(i) = trial(i) + 1;
        end
    end
end
