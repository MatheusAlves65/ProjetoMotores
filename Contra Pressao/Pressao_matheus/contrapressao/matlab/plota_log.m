function L = plota_log(arquivo, varargin)
%PLOTA_LOG  Lê um log do monitor serial (.log / .txt) e plota o ensaio.
%
%   plota_log                       abre uma janela para escolher o arquivo
%   plota_log('device-monitor-261201-142103.log')
%   plota_log(arq, 'janela', [200 230])   só esse trecho (s)
%   plota_log(arq, 'salvar', true)        grava <log>.png ao lado do log
%   plota_log(arq, 'grafico', false)      só lê (sem figura nem resumo no console)
%   L = plota_log(...)                    devolve uma tabela com os dados
%                                         (L.Properties.UserData = eventos "#")
%
%   Lê as linhas de telemetria "T," nos dois formatos do firmware:
%     T,tempo_ms,pressao_bar,pos_%,pwm                                  (atual)
%     T,tempo_ms,modo,setpoint_bar,pressao_bar,temp_C,ref_%,pos_%,...   (antigo)
%   e as mensagens "#" que marcam eventos:
%     AUTO: setpoint X bar | MANUAL: valvula em X % | kp/ki/kd = X |
%     Batente aberto/fechado | DESARME | PID desligado | Modo FALHA | DEGRAU
%   As mensagens não têm tempo: cada uma recebe o tempo da próxima linha "T,".
%
%   Gráficos: (1) pressão e setpoint, com os trechos em AUTO sombreados;
%   (2) posição estimada (e referência, no formato antigo); (3) PWM.
%   No console: média e desvio da pressão e da posição em cada trecho AUTO.

if nargin < 1 || isempty(arquivo)
    [f, p] = uigetfile({'*.log;*.txt', 'Logs do monitor serial (*.log, *.txt)'}, 'Escolha o log');
    if isequal(f, 0), L = []; return, end
    arquivo = fullfile(p, f);
end
o = inputParser;
addParameter(o, 'janela', []);
addParameter(o, 'salvar', false);
addParameter(o, 'grafico', true);
parse(o, varargin{:});
o = o.Results;

%% ------------------------------------------------------------ leitura
linhas = splitlines(fileread(arquivo));
N   = numel(linhas);
t   = nan(N, 1);  p = t;  pos = t;  pwm = t;  sp_col = t;  ref = t;
modo_col = repmat(' ', N, 1);
col = struct('tempo', 1, 'pressao', 2, 'pos', 3, 'pwm', 4, ...
             'setpoint', 0, 'modo', 0, 'ref', 0);        % formato atual
ev  = struct('k', {}, 'tipo', {}, 'valor', {}, 'texto', {}, 'rotulo', {}, 't', {});
n   = 0;                                                  % amostras lidas

for i = 1:N
    s = strtrim(linhas{i});
    if startsWith(s, 'T,tempo')                           % cabeçalho: descobre as colunas
        nomes = lower(split(s(3:end), ','));
        col = struct('tempo', acha(nomes, 'tempo'), 'pressao', acha(nomes, 'pressao'), ...
                     'pos', acha(nomes, 'pos'), 'pwm', acha(nomes, 'pwm'), ...
                     'setpoint', acha(nomes, 'setpoint'), 'modo', acha(nomes, 'modo'), ...
                     'ref', acha(nomes, 'ref'));
    elseif startsWith(s, 'T,')
        c = split(s(3:end), ',');
        if numel(c) < max([col.tempo col.pressao col.pos col.pwm]), continue, end
        tt = str2double(c{col.tempo});
        if isnan(tt), continue, end
        n = n + 1;
        t(n)   = tt;
        p(n)   = str2double(c{col.pressao});
        pos(n) = str2double(c{col.pos});
        pwm(n) = str2double(c{col.pwm});
        if col.setpoint, sp_col(n) = str2double(c{col.setpoint}); end
        if col.ref,      ref(n)    = str2double(c{col.ref}); end
        if col.modo && ~isempty(c{col.modo}), modo_col(n) = c{col.modo}(1); end
    elseif startsWith(s, '#')
        e = evento(s);
        if ~isempty(e), e.k = n + 1; ev(end+1) = e; end %#ok<AGROW>
    end
end
if n == 0, error('plota_log: nenhuma linha "T," em %s', arquivo); end
t = t(1:n); p = p(1:n); pos = pos(1:n); pwm = pwm(1:n);
sp_col = sp_col(1:n); ref = ref(1:n); modo_col = modo_col(1:n);

% o ESP32 reiniciou no meio do log? (millis volta a zero) -> emenda os tempos
dtn = median(diff(t), 'omitnan');
for k = 2:n
    if t(k) < t(k-1) - 1000
        t(k:end) = t(k:end) - t(k) + t(k-1) + dtn;
    end
end
ts = (t - t(1)) / 1000;                                   % s desde a 1ª amostra
for j = 1:numel(ev), ev(j).t = ts(min(ev(j).k, n)); end

%% ------------------------------------------------------------ setpoint e modo
if any(~isnan(sp_col)) && any(modo_col ~= ' ')            % formato antigo: vem nas colunas
    sp = sp_col;  sp(modo_col ~= 'A') = NaN;
    em_auto = modo_col == 'A';
else                                                      % formato atual: pelos eventos
    sp = nan(n, 1);  em_auto = false(n, 1);
    atual = NaN;  j = 1;
    for k = 1:n
        while j <= numel(ev) && ev(j).k <= k
            switch ev(j).tipo
                case 'auto',                          atual = ev(j).valor;
                case {'manual', 'desarme', 'falha'},  atual = NaN;
            end
            j = j + 1;
        end
        sp(k) = atual;  em_auto(k) = ~isnan(atual);
    end
end

L = table(ts, p, sp, pos, pwm, em_auto, 'VariableNames', ...
          {'t_s', 'pressao_bar', 'setpoint_bar', 'pos_pct', 'pwm', 'auto'});
if any(~isnan(ref)), L.ref_pct = ref; end
L.Properties.UserData = ev;                               % eventos: k (amostra), tipo, valor, texto
if ~o.grafico, return, end

%% ------------------------------------------------------------ janela
if ~isempty(o.janela)
    sel = ts >= o.janela(1) & ts <= o.janela(2);
else
    sel = true(n, 1);
end
evj = ev(arrayfun(@(e) e.t >= min(ts(sel)) && e.t <= max(ts(sel)), ev));

% ganhos mudados no mesmo instante viram um rótulo só ("kp = 413.8  ki = 2558.3 ...")
ig = find(strcmp({evj.tipo}, 'ganho'));
for a = numel(ig):-1:2
    if evj(ig(a)).k == evj(ig(a-1)).k
        evj(ig(a-1)).rotulo = [evj(ig(a-1)).rotulo '  ' evj(ig(a)).rotulo];
        evj(ig(a-1)).texto  = [evj(ig(a-1)).texto ' | ' evj(ig(a)).texto];
        evj(ig(a)) = [];
    end
end

% trechos sem telemetria (t 0, pausa) não são ligados por uma reta
gap = 5 * dtn / 1000;
[tg, pg, spg, posg, pwmg, refg] = quebra(ts(sel), gap, p(sel), sp(sel), pos(sel), pwm(sel), ref(sel));

%% ------------------------------------------------------------ resumo no console
[~, nome, ext] = fileparts(arquivo);
fprintf('\n%s%s: %d amostras, %.1f s, período %.0f ms\n', nome, ext, n, ts(end), dtn);
ganhos = evj(strcmp({evj.tipo}, 'ganho'));
for g = ganhos, fprintf('   t = %6.1f s  %s\n', g.t, g.texto); end
seg = trechos(em_auto & sel);
for q = 1:size(seg, 1)
    k  = seg(q, 1):seg(q, 2);
    k2 = k(ts(k) >= ts(k(1)) + 2);                        % descarta os 2 s iniciais
    if numel(k2) < 3, continue, end
    fprintf(['   AUTO %6.1f a %6.1f s | setpoint %.3f bar | pressão %.4f ± %.4f bar ' ...
             '(erro médio %+.4f) | posição %.1f ± %.1f %%\n'], ts(k(1)), ts(k(end)), sp(k(1)), ...
             mean(p(k2)), std(p(k2)), mean(p(k2) - sp(k2)), mean(pos(k2)), std(pos(k2)));
end
for e = evj(ismember({evj.tipo}, {'batente', 'desarme', 'falha'}))
    fprintf('   t = %6.1f s  %s\n', e.t, e.texto);
end

%% ------------------------------------------------------------ gráfico
fig = figure('Name', [nome ext], 'Color', 'w', 'Position', [80 80 1150 780]);
tl  = tiledlayout(3, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
title(tl, strrep([nome ext], '_', '\_'), 'FontWeight', 'bold');

ax1 = nexttile([1 1]); hold on; grid on
plot(tg, pg, 'Color', [0 0.45 0.74], 'LineWidth', 1.1, 'DisplayName', 'pressão');
stairs(tg, spg, 'k', 'LineWidth', 1.6, 'DisplayName', 'setpoint');
ylabel('pressão (bar)');
legend('Location', 'northwest');

ax2 = nexttile; hold on; grid on
plot(tg, posg, 'Color', [0.85 0.33 0.1], 'LineWidth', 1.1, 'DisplayName', 'posição estimada');
if any(~isnan(ref(sel)))
    stairs(tg, refg, '--', 'Color', [0.3 0.3 0.3], 'DisplayName', 'referência');
end
yline(90, 'r:', 'limite 90 %', 'HandleVisibility', 'off');
ylabel('fechamento (%)'); ylim([-5 105]);
legend('Location', 'northwest');

ax3 = nexttile; hold on; grid on
stairs(tg, pwmg, 'Color', [0.47 0.67 0.19]);
ylabel('PWM (+ fecha, − abre)'); xlabel('t (s)'); ylim([-260 260]);

linkaxes([ax1 ax2 ax3], 'x');
xlim(ax1, [min(ts(sel)) max(ts(sel))]);
for ax = [ax1 ax2 ax3]                     % sombreia os trechos em AUTO (depois de fixar o eixo y)
    ylim(ax, ylim(ax));
    sombra(ax, ts, em_auto & sel);
end

% eventos: linhas verticais nos três gráficos, rótulo no de cima
cores = struct('auto', [0 0.6 0], 'manual', [0.4 0.4 0.4], 'ganho', [0.49 0.18 0.56], ...
               'batente', [0.85 0.1 0.1], 'desarme', [0.85 0.1 0.1], 'falha', [0.85 0.1 0.1], ...
               'degrau', [0.3 0.3 0.3]);
for e = evj
    cor = cores.(e.tipo);
    for ax = [ax1 ax2 ax3]
        xline(ax, e.t, ':', 'Color', cor, 'LineWidth', 1, 'HandleVisibility', 'off');
    end
    text(ax1, e.t, ax1.YLim(2), [' ' e.rotulo], 'Rotation', 90, 'FontSize', 8, ...
         'Color', cor, 'HorizontalAlignment', 'right', 'VerticalAlignment', 'bottom', 'Clipping', 'on');
end

if o.salvar
    for a = findall(fig, 'Type', 'axes')', a.Toolbar.Visible = 'off'; end
    png = fullfile(fileparts(arquivo), [nome '.png']);
    exportgraphics(fig, png, 'Resolution', 130);
    fprintf('   figura salva em %s\n', png);
end
end

%% =====================================================================
function j = acha(nomes, chave)
j = find(startsWith(nomes, chave), 1);
if isempty(j), j = 0; end
end

function e = evento(s)
% interpreta uma mensagem "#" do firmware; [] se não for evento
e = [];
regras = {
    'AUTO: setpoint ([-\d.]+) bar',          'auto'
    'MANUAL: valvula em ([-\d.]+) %',        'manual'
    '^# (k[pid]) = ([-\d.]+)',               'ganho'
    'Batente (aberto|fechado)',              'batente'
    'DESARME',                               'desarme'
    'PID desligado|Modo FALHA',              'falha'
    'DEGRAU: ([-\d.]+) -> ([-\d.]+) % agora','degrau'};
for r = 1:size(regras, 1)
    tk = regexp(s, regras{r, 1}, 'tokens', 'once');
    if isempty(tk) && isempty(regexp(s, regras{r, 1}, 'once')), continue, end
    tipo = regras{r, 2};
    v = NaN;
    switch tipo
        case 'auto',    v = str2double(tk{1}); rot = sprintf('AUTO %.3f bar', v);
        case 'manual',  v = str2double(tk{1}); rot = sprintf('MANUAL %.0f %%', v);
        case 'ganho',   v = str2double(tk{2}); rot = sprintf('%s = %g', tk{1}, v);
        case 'batente', rot = ['batente ' tk{1}];
        case 'desarme', rot = 'DESARME';
        case 'falha',   rot = 'PID desligado';
        case 'degrau',  rot = sprintf('degrau %s→%s %%', tk{1}, tk{2});
    end
    e = struct('k', 0, 'tipo', tipo, 'valor', v, 'texto', strtrim(erase(s, '#')), ...
               'rotulo', rot, 't', 0);
    return
end
end

function [tq, varargout] = quebra(t, gap, varargin)
% insere NaN onde a telemetria parou por mais de 'gap' s (a linha não liga os trechos)
i  = find(diff(t) > gap);
tq = t;  varargout = varargin;
for a = numel(i):-1:1
    tq = [tq(1:i(a)); NaN; tq(i(a)+1:end)];
    for v = 1:numel(varargout)
        x = varargout{v};
        varargout{v} = [x(1:i(a)); NaN; x(i(a)+1:end)];
    end
end
end

function seg = trechos(m)
% [início fim] de cada trecho contínuo em que m é verdadeiro
d   = diff([false; m(:); false]);
seg = [find(d == 1), find(d == -1) - 1];
end

function sombra(ax, ts, m)
seg = trechos(m);
for q = 1:size(seg, 1)
    x = ts(seg(q, :));
    yl = ax.YLim;
    h = patch(ax, [x(1) x(2) x(2) x(1)], [yl(1) yl(1) yl(2) yl(2)], [0 0.6 0], ...
          'FaceAlpha', 0.08, 'EdgeColor', 'none', 'HandleVisibility', 'off');
    uistack(h, 'bottom');
end
end
