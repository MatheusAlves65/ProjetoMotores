function [F, R] = identifica_fopdt(arquivos, varargin)
%IDENTIFICA_FOPDT  Modelo de 1ª ordem com atraso, G(s) = K e^(-θs) / (τs + 1), a partir
% dos degraus de posição em MANUAL ('m <pos>') de logs da bancada.
%
%   [F, R] = identifica_fopdt('device-monitor-261204-150049.log')
%   [F, R] = identifica_fopdt({'log_a.log', 'log_b.log'})     ou uma pasta
%   [F, R] = identifica_fopdt(arq, 'faixa', [35 55], 'grafico', true)
%
%   F: tabela com um degrau por linha (arquivo, t0_s, de_pct, para_pct, du_pct,
%      sentido, dp_mbar, K_mbar_pct, theta_s, tau_s, R2, theta_28_63, tau_28_63, usado)
%   R: struct com o modelo final (média dos degraus usados) e a dispersão:
%      R.K (bar/%), R.theta, R.tau, R.N (θ em amostras de Ts), R.G (tf, se houver a
%      Control System Toolbox), R.K_faixa, R.theta_faixa, R.tau_faixa ([min max])
%
%   Cada degrau vai do comando '# MANUAL: valvula em X %' até o próximo comando.
%     K     (pressão final − inicial) / (posição final − inicial), com a posição
%           ESTIMADA (a válvula para dentro da banda, não exatamente no comando)
%     θ, τ  mínimos quadrados de p0 + A·(1 − e^(−(t−θ)/τ)) nos primeiros 'janela_ajuste'
%           s, com o tempo contado do COMANDO: θ inclui o movimento da válvula e o
%           filtro da medição, que é o atraso que o PID enxerga
%     28/63 método de Smith (do professor), só para comparar
%
%   Degraus descartados (usado = false):
%     - inversão de sentido em relação ao movimento anterior (a folga da válvula come
%       os primeiros ~8 %; passe do ponto e volte antes de cada série)
%     - |Δposição| < du_min (a válvula não saiu do lugar, banda de 5 %)
%     - fora de 'faixa' (posição inicial e final dentro dela)
%     - |Δp| < k_ruido · desvio da pressão em regime (degrau afogado no ruído)
%     - R² < R2_min ou trecho mais curto que janela_ajuste
%
%   Opções: 'faixa' [0 90] %, 'du_min' 3 %, 'janela_pre' 1 s, 'janela_final' 2 s,
%   'janela_ajuste' 2.5 s, 'theta_max' 0.6 s, 'k_ruido' 2, 'R2_min' 0.6,
%   'Ts' 0.02 s (para R.N), 'grafico' false

o = inputParser;
addParameter(o, 'faixa',         [0 90]);
addParameter(o, 'du_min',        3);
addParameter(o, 'janela_pre',    1.0);
addParameter(o, 'janela_final',  2.0);
addParameter(o, 'janela_ajuste', 2.5);
addParameter(o, 'theta_max',     0.6);
addParameter(o, 'k_ruido',       2);
addParameter(o, 'R2_min',        0.6);
addParameter(o, 'Ts',            0.02);
addParameter(o, 'grafico',       false);
parse(o, varargin{:});
o = o.Results;

arquivos = lista_arquivos(arquivos);
F = table();
for a = 1:numel(arquivos)
    F = [F; um_arquivo(arquivos{a}, o)]; %#ok<AGROW>
end
if isempty(F), error('identifica_fopdt: nenhum degrau em MANUAL encontrado.'); end

%% ------------------------------------------------------------ tabela
fprintf('\n%-26s %6s %9s %7s %8s %7s %7s %6s %8s %8s  %s\n', 'arquivo', 't0 (s)', 'posição', ...
        'Δp mbar', 'K mbar/%', 'θ (s)', 'τ (s)', 'R²', 'θ 28/63', 'τ 28/63', 'usado');
for i = 1:height(F)
    fprintf('%-26s %6.1f %4.0f→%-4.0f %+7.1f %8.2f %7.3f %7.3f %6.2f %8.3f %8.3f  %s\n', ...
            F.arquivo{i}, F.t0_s(i), F.de_pct(i), F.para_pct(i), F.dp_mbar(i), F.K_mbar_pct(i), ...
            F.theta_s(i), F.tau_s(i), F.R2(i), F.theta_28_63(i), F.tau_28_63(i), F.motivo{i});
end

%% ------------------------------------------------------------ modelo
U = F(F.usado, :);
if isempty(U), error('identifica_fopdt: nenhum degrau passou nos critérios (veja a coluna "usado").'); end
R.n         = height(U);
R.K         = mean(U.K_mbar_pct) / 1000;                 % bar/%
R.theta     = mean(U.theta_s);
R.tau       = mean(U.tau_s);
R.N         = max(0, round(R.theta / o.Ts));
R.K_faixa     = [min(U.K_mbar_pct) max(U.K_mbar_pct)] / 1000;
R.theta_faixa = [min(U.theta_s) max(U.theta_s)];
R.tau_faixa   = [min(U.tau_s) max(U.tau_s)];
R.Ts        = o.Ts;
R.degraus   = U;
if exist('tf', 'file')
    R.G = tf(R.K, [R.tau 1], 'InputDelay', R.theta);
end

fprintf('\nModelo (média de %d degraus):  G(s) = %.5f e^(-%.3f s) / (%.3f s + 1)   [bar/%%]\n', ...
        R.n, R.K, R.theta, R.tau);
fprintf('  K = %.2f mbar/%% (%.2f a %.2f) | θ = %.3f s (%.3f a %.3f) = %d amostras de %.0f ms | τ = %.3f s (%.3f a %.3f)\n', ...
        1000*R.K, 1000*R.K_faixa, R.theta, R.theta_faixa, R.N, 1000*o.Ts, R.tau, R.tau_faixa);
for s = [1 -1]
    k = U.sentido == s;
    if any(k)
        fprintf('  %-9s (%d): K = %.2f mbar/%%, θ = %.3f s, τ = %.3f s\n', ...
                ternario(s > 0, 'fechando', 'abrindo'), nnz(k), mean(U.K_mbar_pct(k)), ...
                mean(U.theta_s(k)), mean(U.tau_s(k)));
    end
end
fprintf('  θ/τ = %.2f  (> ~0,3: o atraso pesa e o preditor de Smith tende a ajudar)\n', R.theta / R.tau);

%% ------------------------------------------------------------ gráfico
if o.grafico
    figure('Name', 'identifica_fopdt', 'Color', 'w'); hold on; grid on
    cores = lines(height(U));
    for i = 1:height(U)
        c = U.curva{i};
        plot(c.t, c.yn, '.', 'Color', 0.6 + 0.4 * cores(i, :), 'HandleVisibility', 'off');
        plot(c.t, c.yfit, '-', 'Color', cores(i, :), 'LineWidth', 1, 'DisplayName', ...
             sprintf('%.0f→%.0f %% (θ %.2f, τ %.2f)', U.de_pct(i), U.para_pct(i), U.theta_s(i), U.tau_s(i)));
    end
    tm = linspace(0, o.janela_ajuste, 300);
    plot(tm, (tm > R.theta) .* (1 - exp(-(tm - R.theta) / R.tau)), 'k', 'LineWidth', 2.5, ...
         'DisplayName', sprintf('modelo médio (θ %.2f, τ %.2f)', R.theta, R.tau));
    xlabel('t desde o comando (s)'); ylabel('pressão normalizada  (p − p_0)/Δp');
    title(sprintf('Degraus em MANUAL: K = %.2f mbar/%%, θ = %.3f s, τ = %.3f s', 1000*R.K, R.theta, R.tau));
    legend('Location', 'southeast'); ylim([-0.5 1.6]);
end
F.curva = [];
R.degraus.curva = [];
end

%% =====================================================================
function F = um_arquivo(arq, o)
L  = plota_log(arq, 'grafico', false);
ev = L.Properties.UserData;
[~, nome, ext] = fileparts(arq);
t = L.t_s;  p = L.pressao_bar;  x = L.pos_pct;  n = numel(t);
dt = median(diff(t), 'omitnan');
am = @(s) max(1, round(s / dt));

% todo evento interrompe o trecho; só os 'manual' iniciam degrau
kev   = [ev.k];
cmd   = find(strcmp({ev.tipo}, 'manual'));
F     = table();
sent_ant = 0;                                             % sentido do último movimento real
for c = cmd
    k0 = min(ev(c).k, n);
    prox = kev(kev > ev(c).k);
    k1 = n;  if ~isempty(prox), k1 = min(n, min(prox) - 1); end
    if k0 <= am(o.janela_pre), continue, end

    pre = k0 - am(o.janela_pre):k0 - 1;
    k   = (k0:k1)';
    tt  = t(k) - t(k0);
    dur = tt(end);
    fim = k(tt >= dur - o.janela_final);
    u0 = median(x(pre), 'omitnan');   u1 = median(x(fim), 'omitnan');
    p0 = mean(p(pre), 'omitnan');     pf = mean(p(fim), 'omitnan');
    du = u1 - u0;  dp = pf - p0;
    sig = std(p(fim), 'omitnan');
    sentido = sign(du) * (abs(du) >= o.du_min);

    % ajuste: grade em θ e τ, amplitude A por mínimos quadrados
    th = NaN; tau = NaN; R2 = NaN; th2 = NaN; tau2 = NaN; curva = []; Aot = NaN;
    ka = k(tt <= o.janela_ajuste);
    ta = t(ka) - t(k0);  ya = p(ka) - p0;
    ok = ~isnan(ya);  ta = ta(ok);  ya = ya(ok);
    if dur >= o.janela_ajuste && abs(dp) > 0 && numel(ya) > 10
        melhor = Inf;
        for thc = 0:dt:o.theta_max
            for tauc = 0.01:0.005:1.0
                s = (ta > thc) .* (1 - exp(-(ta - thc) / tauc));
                A = (s' * ya) / max(s' * s, eps);
                e = sum((ya - A * s).^2);
                if e < melhor, melhor = e; th = thc; tau = tauc; Aot = A; end
            end
        end
        R2 = 1 - melhor / sum((ya - mean(ya)).^2);
        yn = movmean(ya, 3) / dp;                         % 28/63 sobre a curva suavizada
        i28 = find(yn >= 0.283, 1);  i63 = find(yn >= 0.632, 1);
        if ~isempty(i28) && ~isempty(i63)
            tau2 = 1.5 * (ta(i63) - ta(i28));  th2 = ta(i63) - tau2;
        end
        curva = struct('t', ta, 'yn', ya / dp, ...
                       'yfit', Aot / dp * (ta > th) .* (1 - exp(-(ta - th) / tau)));
    end

    % critérios
    motivo = 'sim';
    if abs(du) < o.du_min
        motivo = 'não: válvula não andou';
    elseif sentido ~= 0 && sent_ant ~= 0 && sentido ~= sent_ant
        motivo = 'não: inverteu o sentido (folga)';
    elseif min(u0, u1) < o.faixa(1) || max(u0, u1) > o.faixa(2)
        motivo = 'não: fora da faixa';
    elseif dur < o.janela_ajuste
        motivo = 'não: trecho curto';
    elseif abs(dp) < o.k_ruido * sig
        motivo = 'não: Δp no ruído';
    elseif R2 < o.R2_min
        motivo = sprintf('não: R² baixo');
    end
    if sentido ~= 0, sent_ant = sentido; end

    F = [F; table({[nome ext]}, t(k0), u0, u1, du, sentido, 1000*dp, 1000*dp/du, th, tau, R2, ...
                  th2, tau2, strcmp(motivo, 'sim'), {motivo}, {curva}, ...
                  'VariableNames', {'arquivo', 't0_s', 'de_pct', 'para_pct', 'du_pct', 'sentido', ...
                  'dp_mbar', 'K_mbar_pct', 'theta_s', 'tau_s', 'R2', 'theta_28_63', 'tau_28_63', ...
                  'usado', 'motivo', 'curva'})]; %#ok<AGROW>
end
end

function arquivos = lista_arquivos(a)
if ischar(a) || isstring(a)
    a = char(a);
    if isfolder(a)
        d = [dir(fullfile(a, '*.txt')); dir(fullfile(a, '*.log'))];
        arquivos = fullfile({d.folder}, {d.name});
    else
        arquivos = {a};
    end
else
    arquivos = cellstr(a);
end
end

function r = ternario(c, a, b)
if c, r = a; else, r = b; end
end
