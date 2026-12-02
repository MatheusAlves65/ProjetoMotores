function [J, res] = avalia_pid(ganhos, P, opc)
%AVALIA_PID  Simula malha_contrapressao.slx com [Kp Ki Kd] e devolve o custo.
%
%   P = carrega_planta;
%   [J, res] = avalia_pid([Kp Ki Kd], P)
%   [J, res] = avalia_pid([Kp Ki Kd], P, opc)
%
%   Ganhos nas unidades do firmware (comandos kp/ki/kd):
%     Kp %/bar,  Ki %/(bar·s),  Kd %·s/bar
%
%   opc (todos opcionais):
%     modelo     1 = tf1, 2 = nlarx1 (padrão 1)
%     cenario    'padrao' (degraus + perturbação) | 'saturacao' (setpoint > 0,12 bar)
%     ruido_std  desvio do ruído de medição em bar (padrão 0)
%     ganho      multiplica o ganho da planta (robustez; padrão 1)
%     tf_deriv   filtro da derivada em s (padrão P.tf_deriv = 0,05)
%     w_tv       peso do esforço de controle no custo (padrão 0)
%     w_part     peso das partidas da válvula por segundo no custo (padrão 0)
%
%   J = ITAE (tempo contado a partir de cada mudança de setpoint/perturbação)
%       + w_tv * variação total de u + w_part * partidas/s. Pensado para ser a
%       função-objetivo do otimizador bioinspirado (PSO, GA, ...).
%       Simulação que falha -> J = 1e9.
%
%   res: t, r, y, u, pos e métricas IAE, ISE, ITAE, TV, Mp (% de sobressinal,
%        pior degrau), ts (s, acomodação 5 %, pior degrau), e_rp (erro final
%        médio), partidas (partidas da válvula por segundo), movendo (% do
%        tempo com a válvula em movimento).

if nargin < 3, opc = struct(); end
d = struct('modelo', 1, 'cenario', 'padrao', 'ruido_std', 0, 'ganho', 1, ...
           'tf_deriv', P.tf_deriv, 'w_tv', 0, 'w_part', 0);
if d.modelo == 2 && ~P.tem_nl, error('avalia_pid: não há nlarx1 no arquivo de modelos'); end
f = fieldnames(opc);
for k = 1:numel(f), d.(f{k}) = opc.(f{k}); end

mdl = 'malha_contrapressao';
if ~bdIsLoaded(mdl)
    aqui = fileparts(mfilename('fullpath'));
    if ~isfile(fullfile(aqui, [mdl '.slx'])), cria_modelo_simulink(mdl); end
    load_system(fullfile(aqui, [mdl '.slx']));
end

[ref, eventos, t_final, dist_t, dist_amp] = cenario(d.cenario, P.p0);

v = { ...
    'Ts', P.Ts, 'Kp', ganhos(1), 'Ki', ganhos(2), 'Kd', ganhos(3), ...
    'N_filt', 1/d.tf_deriv, 'b_sp', 1, 'c_sp', 0, 'u_ini', 0, ...
    'u_min', P.u_min, 'u_max', P.u_max, 'v_valv', P.v_valv, ...
    'banda_partir', P.banda_partir, 'banda_parar', P.banda_parar, 'Ts_int', P.Ts_int, ...
    'G_num', P.G_num, 'G_den', P.G_den, 'G_atraso', P.G_atraso, ...
    'modelo_nl', nl_ou_vazio(P), 'modelo_planta', d.modelo, ...
    'escala', P.escala * d.ganho, 'p0', P.p0, 'tau_f', P.tau_f, ...
    'ref_sinal', ref, 't_final', t_final, 'dist_t', dist_t, 'dist_amp', dist_amp, ...
    'ruido_std', d.ruido_std};
in = Simulink.SimulationInput(mdl);
for k = 1:2:numel(v), in = in.setVariable(v{k}, v{k+1}); end

try
    out = sim(in, 'ShowProgress', 'off');
catch err
    warning('avalia_pid: simulação falhou (%s)', err.message);
    J = 1e9; res = struct(); return
end

res.t   = out.y.Time;
res.y   = squeeze(out.y.Data);
res.r   = squeeze(out.r.Data);
res.u   = squeeze(out.u.Data);
res.pos = squeeze(out.pos.Data);
e       = res.r - res.y;
dt      = P.Ts;

% tempo desde o último evento (degrau de setpoint ou perturbação)
t_ev = zeros(size(res.t));
for k = 1:numel(res.t)
    te = eventos(eventos <= res.t(k));
    t_ev(k) = res.t(k) - max([te; 0]);
end

res.IAE  = sum(abs(e)) * dt;
res.ISE  = sum(e.^2) * dt;
res.ITAE = sum(t_ev .* abs(e)) * dt;
res.TV   = sum(abs(diff(res.u)));

% movimento da válvula: partidas por segundo e fração do tempo andando
mov = [false; abs(diff(res.pos)) > 1e-6];
res.partidas = sum(diff([false; mov]) == 1) / (res.t(end) - res.t(1));
res.movendo  = 100 * mean(mov);

% sobressinal e acomodação de cada degrau de setpoint
%   Mp em % do degrau e Mp_mbar em valor absoluto: com a banda da malha de
%   posição a pressão anda em saltos de ~banda*K (~8 mbar), então num degrau
%   pequeno o Mp em % fica grande mesmo com resposta boa.
res.Mp = 0; res.Mp_mbar = 0; res.ts = 0;
mud = find(abs(diff(ref(:, 2))) > 1e-6);
for k = 1:numel(mud)
    t0 = ref(mud(k) + 1, 1);
    t1 = min([eventos(eventos > t0 + 1e-9); t_final]);
    r1 = ref(mud(k) + 1, 2);
    j  = res.t >= t0 & res.t < t1;
    yy = res.y(j);  tt = res.t(j) - t0;
    if r1 > P.P_MAX || numel(yy) < 2, continue, end     % inalcançável: não mede
    sd = r1 - yy(1);                     % degrau efetivo (a partir de onde y estava)
    if abs(sd) < 1e-4, continue, end
    sobre  = max(0, max(sign(sd) * (yy - r1)));          % bar
    res.Mp = max(res.Mp, 100 * sobre / abs(sd));
    res.Mp_mbar = max(res.Mp_mbar, 1000 * sobre);
    fora   = find(abs(yy - r1) > max(0.05*abs(sd), 0.005), 1, 'last');   % 5 mbar: resolução da banda
    if isempty(fora), tsk = 0; else, tsk = tt(min(fora + 1, numel(tt))); end
    res.ts = max(res.ts, tsk);
end
res.e_rp = mean(abs(e(t_ev > 2.5)));

J = res.ITAE + d.w_tv * res.TV + d.w_part * res.partidas;
if ~all(isfinite(res.y)) || max(abs(res.y)) > 1, J = 1e9; end
end

%% =====================================================================
function m = nl_ou_vazio(P)
% o bloco Nonlinear ARX precisa de um modelo válido mesmo quando não é usado
if P.tem_nl, m = P.nlarx; else, m = idnlarx([2 2 1]); end
end

function [ref, eventos, t_final, dist_t, dist_amp] = cenario(nome, p0)
% ref = [t  setpoint(bar)]  (degraus, sem interpolação)
switch lower(nome)
    case 'padrao'
        ref      = [0 p0; 1 0.06; 5 0.10; 9 0.08; 13 0.04];
        dist_t   = 16;  dist_amp = -0.01;          % queda de 10 mbar (vazão menor)
        t_final  = 20;
    case 'saturacao'                                % pede mais que o máximo (~0,17 bar)
        ref      = [0 p0; 1 0.08; 4 0.20; 8 0.08];
        dist_t   = 1e3; dist_amp = 0;
        t_final  = 12;
    otherwise
        error('cenário desconhecido: %s', nome);
end
eventos = unique([ref(2:end, 1); dist_t]);
eventos = eventos(eventos < t_final);
end
