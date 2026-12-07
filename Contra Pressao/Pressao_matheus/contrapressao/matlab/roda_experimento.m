%% RODA_EXPERIMENTO  Protocolo da proposta: 32 execuções de PSO, DE e ABC nas plantas A e B
%
% Cada execução: 510 avaliações de J (sementes de ruído 1:20), semente do algoritmo
% = número da execução. No fim de cada uma, os ganhos são VALIDADOS com as sementes
% de ruído 101:120, que nenhum algoritmo viu: J_val é o número que vai para a
% estatística (o J da otimização é otimista).
%
% Salva tudo em resultados_otimizacao.mat depois de CADA execução. Se o MATLAB
% fechar, rode de novo: ele pula o que já foi feito e continua de onde parou.
% Para dividir entre dois computadores, rode PLANTAS = {'A'} em um e {'B'} no outro
% (arquivos diferentes: mude ARQ) e junte depois com junta_resultados.
%
% Tempo: ~1,5 min por execução -> 3 algoritmos x 32 x 2 plantas ≈ 5 h.
% Depois: estatistica_otimizacao.

ALGS     = {'PSO', 'DE', 'ABC'};
PLANTAS  = {'A', 'B'};
EXECUCOES = 1:32;
ARQ      = 'resultados_otimizacao.mat';
MOSTRAR_ITER = true;                 % true: uma linha por iteração/geração/ciclo
lb = [20   50   0];                  % limites [kp ki kd]
ub = [400 2000 15];

fprintf('Calculando as referências do C1 (alguns minutos)...\n');
[S, C1, C2, refA, refB] = config_otimizacao();
Sv = S;  Sv.custo.sementes = S.custo.sementes_val;

% ---- resultados já salvos
if exist(ARQ, 'file')
    load(ARQ, 'R', 'REFV', 'BASE');
    fprintf('Continuando %s: %d execuções já feitas.\n', ARQ, numel(R));
else
    R = struct('alg', {}, 'planta', {}, 'exec', {}, 'ganhos', {}, 'J_opt', {}, ...
               'J_val', {}, 'Mp_pct', {}, 'ess_mbar', {}, 'Tr_s', {}, 'Ts_s', {}, ...
               'partidas_s', {}, 'hist_J', {}, 'hist_aval', {}, 'n_aval', {}, 't_s', {});
    REFV = struct();  BASE = struct();
end

n_total = numel(PLANTAS) * numel(ALGS) * numel(EXECUCOES);
n_feitas = sum(ismember({R.planta}, PLANTAS) & ismember({R.alg}, ALGS) & ...
               ismember([R.exec], EXECUCOES));        % já feitas (ao continuar)
n_novas = 0;  t_ini = tic;
for ip = 1:numel(PLANTAS)
    pl = PLANTAS{ip};
    if pl == 'A', ref = refA; else, ref = refB; end
    fobj = @(g) custo_pid(g, pl, ref, S);

    % referência de validação e controladores convencionais (uma vez por planta)
    if ~isfield(REFV, pl)
        fprintf('Planta %s: referência de validação...\n', pl);
        REFV.(pl) = custo_pid(C1, pl, [], Sv);
        [J1, i1] = custo_pid(C1, pl, REFV.(pl), Sv);
        [J2, i2] = custo_pid(C2, pl, REFV.(pl), Sv);
        BASE.(pl) = struct('C1', C1, 'C2', C2, 'J_val_C1', J1, 'J_val_C2', J2, ...
                           'partidas_C1', i1.partidas_s, 'partidas_C2', i2.partidas_s);
        save(ARQ, 'R', 'REFV', 'BASE', 'S', 'lb', 'ub');
    end

    for ia = 1:numel(ALGS)
        alg = ALGS{ia};
        for e = EXECUCOES
            if any(strcmp({R.alg}, alg) & strcmp({R.planta}, pl) & [R.exec] == e)
                continue                                    % já feita
            end
            n_feitas = n_feitas + 1;  n_novas = n_novas + 1;
            fprintf('\n>> [%d/%d] planta %s, %s, execução %d/%d (início %s)\n', ...
                    n_feitas, n_total, pl, alg, e, numel(EXECUCOES), datestr(now, 'HH:MM'));
            tic
            switch alg
                case 'PSO', [sol, J, h] = pso_pid(fobj, lb, ub, struct('semente', e, 'mostrar', MOSTRAR_ITER));
                case 'DE',  [sol, J, h] = de_pid(fobj, lb, ub, struct('semente', e, 'mostrar', MOSTRAR_ITER));
                case 'ABC', [sol, J, h] = abc_pid(fobj, lb, ub, struct('semente', e, 'mostrar', MOSTRAR_ITER));
            end
            [Jv, iv] = custo_pid(sol, pl, REFV.(pl), Sv);
            t = toc;

            R(end+1) = struct('alg', alg, 'planta', pl, 'exec', e, 'ganhos', sol, ...
                              'J_opt', J, 'J_val', Jv, 'Mp_pct', iv.Mp_pct, ...
                              'ess_mbar', iv.ess_mbar, 'Tr_s', iv.Tr_s, 'Ts_s', iv.Ts_s, ...
                              'partidas_s', iv.partidas_s, 'hist_J', h.J, ...
                              'hist_aval', h.aval, 'n_aval', h.n_aval, 't_s', t); %#ok<SAGROW>
            save(ARQ, 'R', 'REFV', 'BASE', 'S', 'lb', 'ub');
            fprintf('%s %-3s exec %2d | kp %6.1f ki %6.1f kd %5.2f | J opt %.3f val %.3f | part/s %.2f | %3.0f s\n', ...
                    pl, alg, e, sol, J, Jv, iv.partidas_s, t);
            falta = (n_total - n_feitas) * toc(t_ini) / n_novas;
            fprintf('   salvo em %s | faltam %d execuções, ~%.1f h\n', ARQ, n_total - n_feitas, falta / 3600);
        end
    end
end
fprintf('\nPronto: %d execuções em %s. Agora rode estatistica_otimizacao.\n', numel(R), ARQ);
