function [J, ref, termos] = custo_degrau(M, ref, w)
%CUSTO_DEGRAU  Função de custo da resposta ao degrau:
%
%   J = w1·Mp/Mp_ref + w2·|e_ss|/e_ss,ref + w3·Tr/Tr_ref + w4·Ts/Ts_ref
%
%   ref = custo_degrau(M_base)              só as referências (médias do controlador de base)
%   J   = custo_degrau(M, ref)              J de cada degrau de M, pesos padrão
%   J   = custo_degrau(M, ref, [w1 w2 w3 w4])
%   [J, ref, termos] = custo_degrau(...)    termos: tabela com as 4 parcelas já pesadas
%
%   M e M_base vêm de metricas_degrau. ref pode ser:
%     - uma tabela de metricas_degrau (controlador de base): usa as médias, e o J da
%       base fica igual a sum(w) (= 1 com os pesos padrão). J < 1 é melhor que a base;
%     - uma struct com campos Mp_pct, ess_mbar, Tr_s, Ts_s (especificação).
%   Pisos das referências: Mp_ref >= 1 %, e_ss,ref >= 1 mbar (com integral o e_ss médio
%   é ~0 e o termo explodiria). Mude os pisos em PISO abaixo.
%
%   Degraus com Tr ou Ts NaN (não chegou a 90 % ou não acomodou): Tr/Ts = duração do
%   trecho (pior caso) e um aviso. Mp = 0 é válido.
%
%   Pesos padrão: [0.35 0.15 0.15 0.35] (Mp e Ts pesam mais; o integral já cuida do e_ss).

W_PADRAO = [0.35 0.15 0.15 0.35];
PISO     = struct('Mp_pct', 1, 'ess_mbar', 1, 'Tr_s', 0.05, 'Ts_s', 0.05);

if nargin < 3 || isempty(w), w = W_PADRAO; end
if nargin < 2 || isempty(ref)                            % só calcula as referências
    J = referencias(M, PISO);
    ref = J;
    imprime_ref(J);
    return
end
if istable(ref), ref = referencias(ref, PISO); end

Tr = M.Tr_s;  Ts = M.Ts_s;
semTr = isnan(Tr);  semTs = isnan(Ts);
Tr(semTr) = M.dur_s(semTr);
Ts(semTs) = M.dur_s(semTs);
for i = find(semTr | semTs)'
    warning('custo_degrau: %s t0 = %.1f s sem %s; usada a duração do trecho (%.1f s).', ...
            M.arquivo{i}, M.t0_s(i), strjoin({'Tr', 'Ts'}([semTr(i) semTs(i)]), ' e '), M.dur_s(i));
end

termos = table(w(1) * M.Mp_pct / ref.Mp_pct, ...
               w(2) * abs(M.ess_mbar) / ref.ess_mbar, ...
               w(3) * Tr / ref.Tr_s, ...
               w(4) * Ts / ref.Ts_s, ...
               'VariableNames', {'Mp', 'ess', 'Tr', 'Ts'});
J = sum(termos{:, :}, 2);

fprintf('\nPesos w = [%s]   ref: Mp %.1f %%, e_ss %.1f mbar, Tr %.2f s, Ts %.2f s\n', ...
        num2str(w, '%.2f '), ref.Mp_pct, ref.ess_mbar, ref.Tr_s, ref.Ts_s);
fprintf('%-24s %7s %7s | %6s %6s %6s %6s | %6s\n', 'arquivo', 't0 (s)', 'Δ mbar', ...
        'Mp', 'e_ss', 'Tr', 'Ts', 'J');
for i = 1:height(M)
    fprintf('%-24s %7.1f %+7.1f | %6.3f %6.3f %6.3f %6.3f | %6.3f\n', M.arquivo{i}, ...
            M.t0_s(i), M.delta_mbar(i), termos{i, :}, J(i));
end
fprintf('J médio = %.3f  (desvio %.3f, %d degraus)\n', mean(J), std(J), numel(J));
end

%% =====================================================================
function ref = referencias(B, piso)
ref = struct('Mp_pct',   max(mean(B.Mp_pct, 'omitnan'),        piso.Mp_pct), ...
             'ess_mbar', max(mean(abs(B.ess_mbar), 'omitnan'), piso.ess_mbar), ...
             'Tr_s',     max(mean(B.Tr_s, 'omitnan'),          piso.Tr_s), ...
             'Ts_s',     max(mean(B.Ts_s, 'omitnan'),          piso.Ts_s));
end

function imprime_ref(r)
fprintf('\nReferências: Mp_ref = %.2f %%, e_ss,ref = %.2f mbar, Tr_ref = %.3f s, Ts_ref = %.3f s\n', ...
        r.Mp_pct, r.ess_mbar, r.Tr_s, r.Ts_s);
end
