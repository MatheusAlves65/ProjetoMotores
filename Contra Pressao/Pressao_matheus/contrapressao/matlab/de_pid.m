function [sol, J, hist] = de_pid(fobj, lb, ub, opc)
%DE_PID  Sintonia do PID por evolução diferencial (DE/rand/1/bin).
%
%   [sol, J, hist] = de_pid(fobj, lb, ub)
%   [sol, J, hist] = de_pid(fobj, lb, ub, opc)
%
%   fobj   função custo, J = fobj([kp ki kd]); ex.: @(g) custo_pid(g, 'A', refA, S)
%   lb, ub limites de busca [kp ki kd]
%   opc    (opcional) campos: M (população, 10), iter (50), F (0,5), C (0,9),
%          semente (1), mostrar (true)
%   sol    melhores ganhos [kp ki kd];  J  custo de sol
%   hist   .J (melhor J após cada geração), .aval (avaliações até ali),
%          .pos (melhor posição), .n_aval (total)
%
%   Baseado no de.m da disciplina (mesmos F = 0,5 e C = 0,9, mutação rand/1,
%   cruzamento binomial com jrand, seleção gulosa). Mudanças:
%    - função custo passada como argumento (custo_pid) e limites por variável
%    - o custo de cada indivíduo é guardado: 1 avaliação por filho (o de.m
%      avaliava Func(U), Func(X) e de novo Func(X) a cada indivíduo)
%    - semente como argumento: cada uma das 32 execuções usa uma semente
%    - orçamento: M·(iter + 1) avaliações (10 + 10·50 = 510), o mesmo do PSO e do ABC

d = struct('M', 10, 'iter', 50, 'F', 0.5, 'C', 0.9, 'semente', 1, 'mostrar', true);
if nargin >= 4 && ~isempty(opc)
    for f = fieldnames(opc)', d.(f{1}) = opc.(f{1}); end
end
rng(d.semente, 'twister');

lb = lb(:)';  ub = ub(:)';
N = numel(lb);  M = d.M;

%% População inicial
X = lb + (ub - lb) .* rand(M, N);
Y = zeros(M, 1);
for m = 1:M
    Y(m) = fobj(X(m, :));
end
n_aval = M;
[J, ib] = min(Y);

hist = struct('J', zeros(d.iter, 1), 'aval', zeros(d.iter, 1), ...
              'pos', zeros(d.iter, N), 'n_aval', 0);
if d.mostrar
    fprintf('ger %3d | J = %.4f | kp %7.2f  ki %7.2f  kd %6.3f\n', 0, J, X(ib, :));
end

%% Gerações
for it = 1:d.iter
    for m = 1:M
        % mutação rand/1: três indivíduos diferentes entre si e de m
        r = randperm(M);  r(r == m) = [];
        V = X(r(1), :) + d.F * (X(r(2), :) - X(r(3), :));
        V = min(max(V, lb), ub);                 % limites

        % cruzamento binomial (pelo menos a variável jrand vem do mutante)
        jrand = floor(rand() * N) + 1;
        U = X(m, :);
        troca = rand(1, N) < d.C;  troca(jrand) = true;
        U(troca) = V(troca);

        % seleção gulosa
        JU = fobj(U);  n_aval = n_aval + 1;
        if JU < Y(m)
            X(m, :) = U;  Y(m) = JU;
        end
    end

    [J, ib] = min(Y);
    hist.J(it) = J;  hist.aval(it) = n_aval;  hist.pos(it, :) = X(ib, :);
    if d.mostrar
        fprintf('ger %3d | J = %.4f | kp %7.2f  ki %7.2f  kd %6.3f\n', it, J, X(ib, :));
    end
end

sol = X(ib, :);
hist.n_aval = n_aval;
end
