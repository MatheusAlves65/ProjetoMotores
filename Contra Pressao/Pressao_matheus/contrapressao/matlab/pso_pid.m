function [sol, J, hist] = pso_pid(fobj, lb, ub, opc)
%PSO_PID  Sintonia do PID por enxame de partículas (PSO), com inércia decrescente.
%
%   [sol, J, hist] = pso_pid(fobj, lb, ub)
%   [sol, J, hist] = pso_pid(fobj, lb, ub, opc)
%
%   fobj   função custo, J = fobj([kp ki kd]); ex.: @(g) custo_pid(g, 'A', refA, S)
%   lb, ub limites de busca [kp ki kd]
%   opc    (opcional) campos: n (partículas, 10), iter (50), c1, c2 (1,49),
%          wo, wf (0,9 -> 0,4), vmax (fração de ub - lb, 0,2), semente (1),
%          mostrar (true)
%   sol    melhores ganhos [kp ki kd]
%   J      custo de sol
%   hist   .J (melhor J após cada iteração), .aval (avaliações até ali),
%          .pos (melhor posição após cada iteração), .n_aval (total)
%
%   Adaptado do PSO.m (W. Mansour), mantendo as correções:
%    - inércia decresce linearmente de wo a wf: slope = (wf - wo)/iter
%    - c1 = c2 = 1,49 (com w <= 0,9 o enxame converge)
%    - enxame inicial avaliado de verdade
%    - posições presas a [lb, ub]
%   Mudanças:
%    - função custo passada como argumento (custo_pid, sem Simulink)
%    - ganhos na ordem [kp ki kd], a mesma do custo_pid e do firmware
%    - velocidade limitada a vmax·(ub - lb), para as partículas não ficarem
%      batendo nos limites
%    - semente como argumento: cada uma das 32 execuções usa uma semente
%    - orçamento: n·(iter + 1) avaliações (10 + 10·50 = 510), o mesmo para DE e ABC

d = struct('n', 10, 'iter', 50, 'c1', 1.49, 'c2', 1.49, 'wo', 0.9, 'wf', 0.4, ...
           'vmax', 0.2, 'semente', 1, 'mostrar', true);
if nargin >= 4 && ~isempty(opc)
    for f = fieldnames(opc)', d.(f{1}) = opc.(f{1}); end
end
rng(d.semente, 'twister');

lb = lb(:);  ub = ub(:);
dim = numel(lb);  n = d.n;
vmax = d.vmax * (ub - lb);
slope = (d.wf - d.wo) / d.iter;
w = d.wo;

%% Enxame inicial: posições aleatórias nos limites, velocidade zero
x = lb + (ub - lb) .* rand(dim, n);
v = zeros(dim, n);
Jx = zeros(1, n);
for i = 1:n
    Jx(i) = fobj(x(:, i)');
end
n_aval = n;

p = x;  Jp = Jx;                  % melhor posição de cada partícula
[J, g] = min(Jp);  gbest = p(:, g);   % melhor do enxame

hist = struct('J', zeros(d.iter, 1), 'aval', zeros(d.iter, 1), ...
              'pos', zeros(d.iter, dim), 'n_aval', 0);
if d.mostrar
    fprintf('iter %3d | J = %.4f | kp %7.2f  ki %7.2f  kd %6.3f\n', 0, J, gbest);
end

%% Laço principal
for it = 1:d.iter
    R1 = rand(dim, n);
    R2 = rand(dim, n);
    v = w * v + d.c1 * R1 .* (p - x) + d.c2 * R2 .* (gbest - x);
    v = max(min(v, vmax), -vmax);
    x = max(min(x + v, ub), lb);

    for i = 1:n
        Jx(i) = fobj(x(:, i)');
    end
    n_aval = n_aval + n;

    melhorou = Jx < Jp;            % melhor de cada partícula
    p(:, melhorou) = x(:, melhorou);
    Jp(melhorou) = Jx(melhorou);
    [Jmin, g] = min(Jp);           % melhor do enxame
    if Jmin < J
        J = Jmin;  gbest = p(:, g);
    end

    hist.J(it) = J;  hist.aval(it) = n_aval;
    hist.pos(it, :) = gbest';
    w = w + slope;                 % inércia de wo até wf

    if d.mostrar
        fprintf('iter %3d | J = %.4f | kp %7.2f  ki %7.2f  kd %6.3f | w %.2f\n', ...
                it, J, gbest, w);
    end
end

sol = gbest';
hist.n_aval = n_aval;
end
