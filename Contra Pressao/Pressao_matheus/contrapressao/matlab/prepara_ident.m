function dados = prepara_ident(arquivo, janelas, varargin)
%PREPARA_IDENT  Monta um iddata de um log da bancada para o System Identification (ident).
%
%   dados = prepara_ident('device-monitor-261204-150049.log', [130 150])
%   dados = prepara_ident(arq, [130 150; 160 185])      várias janelas -> multi-experimento
%   dados = prepara_ident(arq, janelas, 'entrada', 'estimada')
%
%   Depois:  ident   e, no app, Import data > Data object > dados
%            (ou direto:  sys = procest(dados, 'P1D'))
%
%   Saída y: pressão (bar). Entrada u (% de fechamento):
%     'comando'  (padrão) o valor do último 'm <pos>' do log, em degrau. É o que o PID
%                vai mandar, então o atraso estimado inclui o movimento da válvula,
%                que é o certo para o preditor de Smith.
%     'estimada' a posição estimada da válvula (como no tf1/nlarx1).
%
%   Cada janela [t_ini t_fim] (s, como no eixo do plota_log) vira um experimento.
%   Escolha janelas sem inversão de sentido (folga da válvula) e dentro da faixa de
%   operação. Em cada experimento, u e y são deslocados para começar em zero (média do
%   primeiro 'janela_pre' s), porque o modelo é de variações em torno do ponto inicial.
%   A amostragem é refeita em uma grade uniforme de Ts.
%
%   Opções: 'entrada' 'comando' | 'estimada', 'Ts' 0.02 s, 'janela_pre' 0.5 s,
%           'grafico' true

o = inputParser;
addParameter(o, 'entrada',    'comando');
addParameter(o, 'Ts',         0.02);
addParameter(o, 'janela_pre', 0.5);
addParameter(o, 'grafico',    true);
parse(o, varargin{:});
o = o.Results;

L  = plota_log(arquivo, 'grafico', false);
ev = L.Properties.UserData;
t  = L.t_s;  n = numel(t);

% entrada "comando": degrau com o valor de cada '# MANUAL: valvula em X %'
switch lower(o.entrada)
    case 'comando'
        u = nan(n, 1);  atual = NaN;  j = 1;
        evm = ev(strcmp({ev.tipo}, 'manual'));
        for k = 1:n
            while j <= numel(evm) && evm(j).k <= k, atual = evm(j).valor; j = j + 1; end
            u(k) = atual;
        end
        u(isnan(u)) = L.pos_pct(isnan(u));               % antes do primeiro comando
    case 'estimada'
        u = L.pos_pct;
    otherwise
        error('prepara_ident: entrada deve ser ''comando'' ou ''estimada''.');
end
if any(L.auto), warning('prepara_ident: o log tem trechos em AUTO; use janelas só em MANUAL.'); end

exps = {};
for q = 1:size(janelas, 1)
    tg = (janelas(q, 1):o.Ts:janelas(q, 2))';
    ok = ~isnan(t) & ~isnan(L.pressao_bar);
    [tu, iu] = unique(t(ok));
    pv = L.pressao_bar(ok);  uv = u(ok);
    y  = interp1(tu, pv(iu), tg, 'linear');
    ui = interp1(tu, uv(iu), tg, 'previous');             % degrau continua degrau
    if any(isnan(y)) || any(isnan(ui))
        error('prepara_ident: janela [%g %g] s sai do log.', janelas(q, :));
    end
    pre = tg < tg(1) + o.janela_pre;
    y  = y - mean(y(pre));
    ui = ui - mean(ui(pre));
    e = iddata(y, ui, o.Ts, 'Tstart', 0, 'OutputName', 'pressao', 'OutputUnit', 'bar', ...
               'InputName', 'posicao', 'InputUnit', '%', ...
               'ExperimentName', sprintf('%.0f-%.0f s', janelas(q, :)));
    exps{end+1} = e; %#ok<AGROW>
end
dados = exps{1};
if numel(exps) > 1, dados = merge(exps{:}); end

if o.grafico
    figure('Name', 'prepara_ident', 'Color', 'w');
    plot(dados);
end
fprintf('iddata com %d experimento(s), Ts = %.3f s, entrada = %s.\n', numel(exps), o.Ts, o.entrada);
fprintf('No ident: Import data > Data object > dados | Estimate > Process Models > 1 polo + Delay.\n');
end
