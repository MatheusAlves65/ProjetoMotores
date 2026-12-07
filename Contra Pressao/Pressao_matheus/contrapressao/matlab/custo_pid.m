function [J, info] = custo_pid(ganhos, planta, ref, S)
%CUSTO_PID  Função de custo da proposta, avaliada no simulador:
%
%   J = w1·Mp/Mp_ref + w2·|e_ss|/e_ss,ref + w3·Tr/Tr_ref + w4·Ts/Ts_ref
%
%   ref = custo_pid([138.2 722.9 1.77], 'A')        referências (controlador de base)
%   J   = custo_pid([kp ki kd], 'A', ref)           custo de outro conjunto de ganhos
%   [J, info] = custo_pid(..., S)                   S = plantas_contrapressao (editável)
%
%   É a função-objetivo do PSO, DE e ABC: @(g) custo_pid(g, 'A', ref).
%
%   - Métricas: média dos degraus do cenário S.cen (subidas e descidas); em cada
%     semente de ruído de S.custo.sementes, J é calculado e depois tirada a média.
%     As sementes são fixas: os mesmos ganhos dão sempre o mesmo J.
%   - Tr ou Ts que não existem (não chegou a 90 % / não acomodou) valem a duração do
%     degrau (pior caso). Simulação com NaN ou saída sempre saturada: J = 1e3.
%   - Esforço de controle: não entra em J (como na proposta). As partidas da válvula
%     por segundo saem em info.partidas_s, para analisar o esforço depois.
%   - ref: struct com Mp_pct, ess_mbar, Tr_s, Ts_s (com os pisos de S.custo.piso).
%     Com ref do próprio controlador de base, J_base ≈ 1 e J < 1 é melhor que ele.
%
%   info: métricas médias (Mp_pct, ess_mbar, Tr_s, Ts_s, partidas_s), J por semente
%   e as parcelas de J.

if nargin < 4 || isempty(S), S = plantas_contrapressao(); end
c = S.custo;
calc_ref = nargin < 3 || isempty(ref);

opc_m = struct();                                         % definição do Ts
if isfield(c, 'ts_modo'),    opc_m.ts_modo = c.ts_modo;       end
if isfield(c, 'faixa_mbar'), opc_m.faixa_mbar = c.faixa_mbar; end
nsem = numel(c.sementes);
R = zeros(nsem, 5);                                       % Mp ess Tr Ts partidas
falhou = false;
for i = 1:nsem
    r = sim_contrapressao(ganhos, planta, c.sementes(i), S);
    if any(~isfinite(r.p)) || all(r.u >= S.valv.u_max) || all(r.u <= 0)
        falhou = true; break
    end
    [m, part] = metricas_resposta(r, c.sinal, opc_m);
    dur = [m.dur_s];
    Tr = [m.Tr_s];  Tr(isnan(Tr)) = dur(isnan(Tr));
    Tset = [m.Ts_s]; Tset(isnan(Tset)) = dur(isnan(Tset));
    R(i, :) = [mean([m.Mp_pct]) mean(abs([m.ess_mbar])) mean(Tr) mean(Tset) part];
end

if calc_ref
    if falhou, error('custo_pid: o controlador de base falhou na simulação.'); end
    med = mean(R, 1);
    J = struct('Mp_pct', max(med(1), c.piso(1)), 'ess_mbar', max(med(2), c.piso(2)), ...
               'Tr_s', max(med(3), c.piso(3)), 'Ts_s', max(med(4), c.piso(4)), ...
               'ganhos', ganhos, 'planta', planta);
    info = J;
    return
end

if falhou
    J = 1e3;
    info = struct('falhou', true);
    return
end
den = [max(ref.Mp_pct, c.piso(1)) max(ref.ess_mbar, c.piso(2)) ...
       max(ref.Tr_s, c.piso(3)) max(ref.Ts_s, c.piso(4))];
parc = (R(:, 1:4) ./ den) .* c.w;                         % nsem x 4
Jsem = sum(parc, 2);
J = mean(Jsem);
med = mean(R, 1);
info = struct('falhou', false, 'Mp_pct', med(1), 'ess_mbar', med(2), 'Tr_s', med(3), ...
              'Ts_s', med(4), 'partidas_s', med(5), 'J_sementes', Jsem', ...
              'parcelas', mean(parc, 1));
end
