%% IDENT_DEGRAUS_35_60  Os 12 degraus 35 -> 60 % de 04/12 prontos para o System Identification
%
% Roda este script e depois, no app ident:
%   Import data > Data object > digite  dados  (os 12 degraus, multi-experimento)
%                              ou        media  (a média dos 12, um experimento só)
%   Estimate > Process Models > Poles 1, marque Delay > Estimate
%
% Dados (../test/logs_degraus_35_60/degraus_35_60_ident.mat):
%   y = pressão − p0 (bar), p0 = média dos 2 s antes do degrau de cada ensaio
%   u_cmd = comando − 35 (%): 0 antes, 25 depois. t = 0 no instante do comando
%   Ts = 20 ms, de −2 a 4,9 s
% A entrada é o COMANDO, então o atraso estimado inclui o movimento da válvula
% (o que o preditor de Smith precisa). Como u e y começam em zero, não use
% "Remove means" no ident.

aqui = fileparts(mfilename('fullpath'));
D = load(fullfile(aqui, '..', 'test', 'logs_degraus_35_60', 'degraus_35_60_ident.mat'));

n = size(D.y, 2);
exps = cell(1, n);
for k = 1:n
    exps{k} = iddata(D.y(:, k), D.u_cmd(:, k), D.Ts, 'Tstart', D.t(1), ...
                     'OutputName', 'pressao', 'OutputUnit', 'bar', ...
                     'InputName', 'comando', 'InputUnit', '%', ...
                     'ExperimentName', sprintf('degrau%02d', k));
end
dados = merge(exps{:});                                   % 12 experimentos
media = iddata(mean(D.y, 2), D.u_cmd(:, 1), D.Ts, 'Tstart', D.t(1), ...
               'OutputName', 'pressao', 'OutputUnit', 'bar', ...
               'InputName', 'comando', 'InputUnit', '%', 'ExperimentName', 'media');

fprintf('dados: %d degraus | media: média dos %d | Ts = %.0f ms\n', n, n, 1000*D.Ts);

% Sem o app (mesmo resultado):
%   sys = procest(dados, 'P1D')          % K, Tp1, Td
%   compare(dados, sys)
% Para o Smith:  K = sys.Kp, tau = sys.Tp1, theta = sys.Td, N = round(theta/0.02)
