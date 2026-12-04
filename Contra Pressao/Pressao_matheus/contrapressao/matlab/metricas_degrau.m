function M = metricas_degrau(arquivos, varargin)
%METRICAS_DEGRAU  Mp, e_ss, Tr e Ts de cada degrau de setpoint de logs da bancada.
%
%   M = metricas_degrau('log_set008bar.txt')
%   M = metricas_degrau({'log_a.txt', 'log_b.txt'})      vários logs (uma tabela só)
%   M = metricas_degrau('pasta_dos_logs')                todos os .txt/.log da pasta
%   M = metricas_degrau(arq, 'grafico', true)            uma figura por degrau
%   M = metricas_degrau(arq, 'ganhos', [138.2 722.9 1.77])  se o log não tiver "# kp = ..."
%
%   Degrau = entrada em AUTO (comando 'a <bar>') ou mudança de setpoint em AUTO.
%   O trecho de cada degrau vai até o próximo degrau ou até sair do AUTO.
%
%   Definições (Δ = setpoint − valor inicial; y_n = (y − y0)/Δ, então descidas também valem):
%     y0     setpoint anterior, se já estava em AUTO; senão, média da pressão em
%            'janela_pre' s antes do degrau
%     Mp     sobressinal: max(0, max(y_n) − 1), em % de Δ e em mbar. y = pressão com
%            média móvel de 'filtro_mp' s (o ruído sozinho já dá pico de ~10 mbar)
%     e_ss   média de (setpoint − pressão) nos últimos 'janela_ss' s do trecho, em mbar
%     Tr     tempo de 10 % a 90 % de Δ (mesmo y do Mp)
%     Ts     primeiro instante, contado do degrau, a partir do qual a pressão com média
%            móvel de 'filtro_ts' s fica dentro da faixa por 'permanencia' s seguidos.
%            Faixa = max(banda_pct % de |Δ|, k_sigma · desvio da mesma pressão filtrada
%            na janela de regime). A faixa fica acima do ruído, senão Ts nunca acaba.
%   NaN quando não dá para medir (não chegou a 90 %, não acomodou, trecho curto).
%
%   Saída: tabela com uma linha por degrau (arquivo, t0_s, sp_ini_bar, sp_bar,
%   delta_mbar, Mp_pct, Mp_mbar, ess_mbar, Tr_s, Ts_s, faixa_mbar, sigma_mbar,
%   dur_s, kp, ki, kd). O custo J sai de custo_degrau(M, ...).

o = inputParser;
addParameter(o, 'janela_pre',  1.0);     % s
addParameter(o, 'janela_ss',   3.0);     % s
addParameter(o, 'filtro_mp',   0.2);     % s
addParameter(o, 'filtro_ts',   1.0);     % s
addParameter(o, 'banda_pct',   5);       % % de |Δ|
addParameter(o, 'k_sigma',     3);
addParameter(o, 'permanencia', 2.0);     % s
addParameter(o, 'degrau_min',  0.010);   % bar: degraus menores são ignorados
addParameter(o, 'ganhos',      [NaN NaN NaN]);
addParameter(o, 'grafico',     false);
parse(o, varargin{:});
o = o.Results;

arquivos = lista_arquivos(arquivos);
M = table();
for a = 1:numel(arquivos)
    M = [M; um_arquivo(arquivos{a}, o)]; %#ok<AGROW>
end
if isempty(M)
    warning('metricas_degrau: nenhum degrau encontrado.');
    return
end

fprintf('\n%-24s %7s %6s %7s %7s %7s %6s %6s %7s\n', 'arquivo', 't0 (s)', 'sp', ...
        'Δ mbar', 'Mp %', 'Mp mbar', 'ess', 'Tr s', 'Ts s');
for i = 1:height(M)
    fprintf('%-24s %7.1f %6.3f %+7.1f %7.1f %7.1f %+6.1f %6.2f %7.2f\n', M.arquivo{i}, ...
            M.t0_s(i), M.sp_bar(i), M.delta_mbar(i), M.Mp_pct(i), M.Mp_mbar(i), ...
            M.ess_mbar(i), M.Tr_s(i), M.Ts_s(i));
end
end

%% =====================================================================
function M = um_arquivo(arq, o)
L  = plota_log(arq, 'grafico', false);
ev = L.Properties.UserData;
[~, nome, ext] = fileparts(arq);
t  = L.t_s;  p = L.pressao_bar;  sp = L.setpoint_bar;  au = L.auto;
n  = numel(t);
dt = median(diff(t), 'omitnan');
amostras = @(s) max(1, round(s / dt));

% início de cada degrau: entra em AUTO ou muda o setpoint em AUTO
muda = [true; ~au(1:end-1)] | [false; abs(diff(sp)) > 1e-6];
ini  = find(au & muda);
M = table();
for q = 1:numel(ini)
    k0 = ini(q);
    % fim: antes do próximo degrau ou da saída do AUTO
    k1 = find(~au(k0:end), 1) + k0 - 2;
    if isempty(k1), k1 = n; end
    if q < numel(ini), k1 = min(k1, ini(q+1) - 1); end
    k = (k0:k1)';
    tt = t(k) - t(k0);
    r  = sp(k0);

    if k0 > 1 && au(k0-1)
        y0 = sp(k0-1);                                    % mudança de setpoint
    else
        kp0 = max(1, k0 - amostras(o.janela_pre)):k0-1;   % entrada em AUTO
        if isempty(kp0), continue, end
        y0 = mean(p(kp0), 'omitnan');
    end
    d = r - y0;
    dur = tt(end);
    if abs(d) < o.degrau_min
        fprintf('   %s t = %.1f s: degrau de %.1f mbar ignorado (< degrau_min)\n', [nome ext], t(k0), 1000*d);
        continue
    end
    if dur < o.janela_ss + o.permanencia
        fprintf('   %s t = %.1f s: trecho de %.1f s, curto demais\n', [nome ext], t(k0), dur);
        continue
    end

    % Mp e Tr
    ymp = movmean(p(k), amostras(o.filtro_mp), 'omitnan');
    yn  = (ymp - y0) / d;
    Mp  = max(0, max(yn) - 1);
    i10 = find(yn >= 0.1, 1);  i90 = find(yn >= 0.9, 1);
    Tr  = NaN;
    if ~isempty(i10) && ~isempty(i90), Tr = tt(i90) - tt(i10); end

    % e_ss
    ss  = tt >= dur - o.janela_ss;
    ess = mean(r - p(k(ss)), 'omitnan');

    % Ts
    yts   = movmean(p(k), amostras(o.filtro_ts), 'omitnan');
    sigma = std(yts(ss), 'omitnan');
    faixa = max(o.banda_pct/100 * abs(d), o.k_sigma * sigma);
    dentro = abs(yts - r) <= faixa;
    m  = amostras(o.permanencia);
    Ts = NaN;
    fora = [find(~dentro); numel(dentro) + 1];            % sentinela no fim
    ant  = 0;
    for f = fora'                                         % primeira sequência "dentro" com >= m amostras
        if f - ant - 1 >= m, Ts = tt(ant + 1); break, end
        ant = f;
    end

    g = ganhos_em(ev, k0, o.ganhos);
    lin = table({[nome ext]}, t(k0), y0, r, 1000*d, 100*Mp, 1000*Mp*abs(d), 1000*ess, Tr, Ts, ...
                1000*faixa, 1000*sigma, dur, g(1), g(2), g(3), ...
                'VariableNames', {'arquivo', 't0_s', 'sp_ini_bar', 'sp_bar', 'delta_mbar', ...
                'Mp_pct', 'Mp_mbar', 'ess_mbar', 'Tr_s', 'Ts_s', 'faixa_mbar', 'sigma_mbar', ...
                'dur_s', 'kp', 'ki', 'kd'});
    M = [M; lin]; %#ok<AGROW>

    if o.grafico
        figure('Name', sprintf('%s%s t=%.1f s', nome, ext, t(k0)), 'Color', 'w');
        hold on; grid on
        plot(tt, 1000*p(k), 'Color', [0.75 0.82 0.92], 'DisplayName', 'pressão');
        plot(tt, 1000*ymp, 'Color', [0 0.45 0.74], 'LineWidth', 1.2, ...
             'DisplayName', sprintf('média %.1f s (Mp, Tr)', o.filtro_mp));
        plot(tt, 1000*yts, 'Color', [0.85 0.33 0.1], 'LineWidth', 1.2, ...
             'DisplayName', sprintf('média %.1f s (Ts)', o.filtro_ts));
        yline(1000*r, 'k', 'LineWidth', 1.4, 'DisplayName', 'setpoint');
        yline(1000*(r + faixa), 'k:', 'HandleVisibility', 'off');
        yline(1000*(r - faixa), 'k:', 'DisplayName', sprintf('faixa ±%.1f mbar', 1000*faixa));
        if ~isnan(Ts), xline(Ts, 'g--', sprintf('Ts %.2f s', Ts), 'HandleVisibility', 'off'); end
        if ~isnan(Tr), xline(tt(i90), 'm--', sprintf('90 %% (Tr %.2f s)', Tr), 'HandleVisibility', 'off'); end
        yl = ylim;
        patch([dur - o.janela_ss, dur, dur, dur - o.janela_ss], yl([1 1 2 2]), [0.5 0.5 0.5], ...
              'FaceAlpha', 0.1, 'EdgeColor', 'none', 'DisplayName', 'janela de regime');
        ylim(yl);
        xlabel('t desde o degrau (s)'); ylabel('pressão (mbar)');
        title(sprintf('%s: %.0f → %.0f mbar | Mp %.1f %% (%.1f mbar) | e_{ss} %+.1f mbar', ...
              strrep([nome ext], '_', '\_'), 1000*y0, 1000*r, 100*Mp, 1000*Mp*abs(d), 1000*ess));
        legend('Location', 'best');
    end
end
end

function g = ganhos_em(ev, k0, padrao)
% último kp/ki/kd informado no log antes do degrau; senão o valor de 'ganhos'
g = padrao(:)';
nomes = {'kp', 'ki', 'kd'};
for e = ev(:)'
    if ~strcmp(e.tipo, 'ganho') || e.k > k0, continue, end
    j = find(strcmp(nomes, extractBefore(e.texto, ' =')), 1);
    if ~isempty(j), g(j) = e.valor; end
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
