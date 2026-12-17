function [m, partidas_s] = metricas_resposta(r, sinal, opc)
%METRICAS_RESPOSTA  Mp, e_ss, Tr e Ts de cada degrau de setpoint de uma simulação.
% Mesmas definições do metricas_degrau.m (bancada), mas sobre vetores.
%
%   [m, part] = metricas_resposta(r)            r de sim_contrapressao
%   [m, part] = metricas_resposta(r, 'y')        sobre a pressão medida (com ruído)
%
%   sinal  'p' (padrão): pressão real, sem o ruído do sensor. É o que importa para o
%          processo; o ruído continua agindo no controle, só não entra na nota.
%          'y': pressão medida, comparável com metricas_degrau na bancada.
%   m      struct array, um por degrau: delta_mbar, Mp_pct, Mp_mbar, ess_mbar, Tr_s,
%          Ts_s, dur_s
%   part   partidas da válvula por segundo
%
%   y0 = setpoint anterior (r.sp0 no primeiro degrau); y_n = (y − y0)/Δ
%   Mp: max(0, max(y_n) − 1) com média móvel de filtro_mp s
%   e_ss: média de (sp − y) nos últimos janela_ss s
%   Tr: 10 % -> 90 %, mesmo sinal do Mp
%   Ts: primeiro instante a partir do qual a média móvel de filtro_ts s fica na faixa
%       por 'permanencia' s; faixa = max(banda_pct % de |Δ|, k_sigma · desvio em regime)
%       (ts_modo = 'antigo'). Com ts_modo = 'novo' (padrão): faixa FIXA =
%       max(banda_pct % de |Δ|, faixa_mbar) e Ts = instante logo após a ÚLTIMA saída
%       da faixa, desde que fique nela pelo menos 'permanencia' s até o fim do degrau
%       (senão NaN). O modo antigo premiava a oscilação: quanto maior o desvio no fim
%       do degrau, mais larga a faixa e mais cedo a resposta "acomodava".

if nargin < 2 || isempty(sinal), sinal = 'p'; end
d = struct('filtro_mp', 0.2, 'filtro_ts', 1.0, 'banda_pct', 5, 'k_sigma', 3, ...
           'permanencia', 2.0, 'janela_ss', 3.0, 'ts_modo', 'novo', 'faixa_mbar', 5);
if nargin >= 3 && ~isempty(opc)
    for f = fieldnames(opc)', d.(f{1}) = opc.(f{1}); end
end

t = r.t;  y = r.(sinal);  sp = r.sp;
Ts = median(diff(t));
am = @(s) max(1, round(s / Ts));
ini = find([true; abs(diff(sp)) > 1e-9]);
m = struct('delta_mbar', {}, 'Mp_pct', {}, 'Mp_mbar', {}, 'ess_mbar', {}, ...
           'Tr_s', {}, 'Ts_s', {}, 'dur_s', {});
for q = 1:numel(ini)
    k0 = ini(q);
    if q < numel(ini), k1 = ini(q+1) - 1; else, k1 = numel(t); end
    tt = t(k0:k1) - t(k0);  yy = y(k0:k1);  rr = sp(k0);
    if k0 > 1, y0 = sp(k0-1); else, y0 = r.sp0; end
    D = rr - y0;  dur = tt(end);
    yn = (mm(yy, am(d.filtro_mp)) - y0) / D;
    Mp = max(0, max(yn) - 1);
    i10 = find(yn >= 0.1, 1);  i90 = find(yn >= 0.9, 1);
    Tr = NaN;
    if ~isempty(i10) && ~isempty(i90), Tr = tt(i90) - tt(i10); end
    ss = tt >= dur - d.janela_ss;
    ess = mean(rr - yy(ss));
    yts = mm(yy, am(d.filtro_ts));
    n = am(d.permanencia);  Tset = NaN;
    if strcmp(d.ts_modo, 'antigo')
        faixa = max(d.banda_pct / 100 * abs(D), d.k_sigma * std(yts(ss)));
        dentro = abs(yts - rr) <= faixa;
        corrida = 0;
        for i = 1:numel(dentro)
            if dentro(i), corrida = corrida + 1; else, corrida = 0; end
            if corrida >= n, Tset = tt(i - n + 1); break, end
        end
    else
        faixa = max(d.banda_pct / 100 * abs(D), d.faixa_mbar / 1000);
        fora = find(abs(yts - rr) > faixa, 1, 'last');
        if isempty(fora)
            Tset = 0;
        elseif numel(yts) - fora >= n
            Tset = tt(fora + 1);
        end
    end
    m(end+1) = struct('delta_mbar', 1000*D, 'Mp_pct', 100*Mp, 'Mp_mbar', 1000*Mp*abs(D), ...
                      'ess_mbar', 1000*ess, 'Tr_s', Tr, 'Ts_s', Tset, 'dur_s', dur); %#ok<AGROW>
end
partidas_s = sum(r.partidas) / (t(end) - t(1) + Ts);
end

function z = mm(x, n)
% média móvel centrada com as pontas repetidas (igual ao protótipo em Python)
h = floor(n / 2);
xe = [repmat(x(1), h, 1); x(:); repmat(x(end), n - 1 - h, 1)];
z = conv(xe, ones(n, 1) / n, 'valid');
end
