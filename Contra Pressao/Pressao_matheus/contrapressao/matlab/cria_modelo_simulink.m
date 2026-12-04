function cria_modelo_simulink(nome)
%CRIA_MODELO_SIMULINK  Monta malha_contrapressao.slx por script (reprodutível).
%
%   Referência (bar) -> PID discreto 2DOF (igual ao firmware) -> Válvula -> Planta -> pressão
%
%   PID (Discrete PID Controller 2DOF), igual ao include/pid.h:
%     - forma paralela  u = Kp*e + Ki*∫e + Kd*d(-y)/dt,  Ts = 20 ms
%     - derivada só na medição (c = 0), filtro tf = 0,05 s (N = 1/tf)
%     - saída limitada a [u_min, u_max] = [0, 90] % de fechamento
%     - anti-windup por integração condicional ("clamping")
%
%   Válvula (malha interna de posição, fora do modelo identificado):
%     MATLAB Function a 500 Hz igual ao firmware: parte com erro > banda_partir,
%     anda a v_valv %/s, para com erro < banda_parar, curso 0..100 %
%
%   Planta = SEUS modelos do System Identification (entrada: posição em %,
%   saída normalizada), escolhida por modelo_planta:
%     1 = tf1    (Transport Delay G_atraso + Transfer Fcn com G_num / G_den)
%     2 = nlarx1 (bloco Nonlinear ARX Model, variável modelo_nl)
%   depois  p = p0 + escala * y  (bar)  + perturbação + ruído de medição.
%
%   Todos os parâmetros são variáveis; veja avalia_pid.m.

if nargin < 1, nome = 'malha_contrapressao'; end
aqui = fileparts(mfilename('fullpath'));
arq  = fullfile(aqui, [nome '.slx']);

if bdIsLoaded(nome), close_system(nome, 0); end
if isfile(arq), delete(arq); end
new_system(nome);
m = nome;

set_param(m, 'SolverType', 'Fixed-step', 'Solver', 'ode4', 'FixedStep', '1e-3', ...
             'StopTime', 't_final', 'ReturnWorkspaceOutputs', 'on', ...
             'SignalLogging', 'off', 'SaveOutput', 'off', 'SaveTime', 'off');

%% ---------------------------------------------------------------- topo
add_block('simulink/Sources/From Workspace', [m '/Referencia'], ...
    'VariableName', 'ref_sinal', 'Interpolate', 'off', 'SampleTime', 'Ts', ...
    'OutputAfterFinalValue', 'Holding final value', 'Position', [30 90 110 120]);

add_block('simulink/Discrete/Discrete PID Controller (2DOF)', [m '/PID'], ...
    'Controller', 'PID', 'Form', 'Parallel', ...
    'P', 'Kp', 'I', 'Ki', 'D', 'Kd', 'N', 'N_filt', 'b', 'b_sp', 'c', 'c_sp', ...
    'SampleTime', 'Ts', 'IntegratorMethod', 'Backward Euler', 'FilterMethod', 'Backward Euler', ...
    'LimitOutput', 'on', 'UpperSaturationLimit', 'u_max', 'LowerSaturationLimit', 'u_min', ...
    'AntiWindupMode', 'clamping', 'InitialConditionForIntegrator', 'u_ini', ...
    'Position', [200 85 290 150]);

cria_planta([m '/Planta']);
set_param([m '/Planta'], 'Position', [380 90 480 150]);

add_block('simulink/Sinks/To Workspace', [m '/r_log'], 'VariableName', 'r', ...
    'SaveFormat', 'Timeseries', 'SampleTime', 'Ts', 'Position', [200 20 260 40]);
add_block('simulink/Sinks/To Workspace', [m '/u_log'], 'VariableName', 'u', ...
    'SaveFormat', 'Timeseries', 'SampleTime', 'Ts', 'Position', [380 200 440 220]);
add_block('simulink/Sinks/To Workspace', [m '/y_log'], 'VariableName', 'y', ...
    'SaveFormat', 'Timeseries', 'SampleTime', 'Ts', 'Position', [600 60 660 80]);
add_block('simulink/Sinks/To Workspace', [m '/pos_log'], 'VariableName', 'pos', ...
    'SaveFormat', 'Timeseries', 'SampleTime', 'Ts', 'Position', [600 160 660 180]);

add_block('simulink/Signal Routing/Mux', [m '/Mux_ry'], 'Inputs', '2', 'Position', [690 75 695 115]);
add_block('simulink/Signal Routing/Mux', [m '/Mux_u'],  'Inputs', '2', 'Position', [690 175 695 215]);
add_block('simulink/Sinks/Scope', [m '/Scope'], 'NumInputPorts', '2', 'Position', [740 90 780 200]);

add_line(m, 'Referencia/1', 'PID/1', 'autorouting', 'smart');
add_line(m, 'Referencia/1', 'r_log/1', 'autorouting', 'smart');
add_line(m, 'Referencia/1', 'Mux_ry/1', 'autorouting', 'smart');
add_line(m, 'PID/1', 'Planta/1', 'autorouting', 'smart');
add_line(m, 'PID/1', 'u_log/1', 'autorouting', 'smart');
add_line(m, 'PID/1', 'Mux_u/1', 'autorouting', 'smart');
add_line(m, 'Planta/1', 'PID/2', 'autorouting', 'smart');
add_line(m, 'Planta/1', 'y_log/1', 'autorouting', 'smart');
add_line(m, 'Planta/1', 'Mux_ry/2', 'autorouting', 'smart');
add_line(m, 'Planta/2', 'pos_log/1', 'autorouting', 'smart');
add_line(m, 'Planta/2', 'Mux_u/2', 'autorouting', 'smart');
add_line(m, 'Mux_ry/1', 'Scope/1', 'autorouting', 'smart');
add_line(m, 'Mux_u/1', 'Scope/2', 'autorouting', 'smart');

set_param(m, 'Description', ['Malha de contrapressão: PID de pressão (50 Hz) + válvula ' ...
    'borboleta + modelos tf1/nlarx1. Gerado por cria_modelo_simulink.m; rode sintonia_pid.m.']);

save_system(m, arq);
close_system(m);
fprintf('Modelo criado: %s\n', arq);
end

%% =====================================================================
function cria_planta(s)
add_block('simulink/Ports & Subsystems/Subsystem', s);
delete_line(s, 'In1/1', 'Out1/1');
set_param([s '/In1'], 'Name', 'u_cmd', 'Position', [20 148 50 162]);
set_param([s '/Out1'], 'Name', 'p_med', 'Position', [880 178 910 192]);
add_block('simulink/Sinks/Out1', [s '/pos_valv'], 'Position', [480 30 510 44]);

% ---- válvula: malha de posição do firmware (valvula.h, 500 Hz)
%   parte quando |ref - pos| > banda_partir, anda a v_valv %/s e para quando o
%   erro cai abaixo de banda_parar. É essa banda que faz a válvula andar em
%   degraus e o integrador do PID "caçar" (ciclo-limite).
add_block('simulink/User-Defined Functions/MATLAB Function', [s '/Malha_posicao'], ...
    'Position', [90 125 220 205]);
ch = find(sfroot, '-isa', 'Stateflow.EMChart', 'Path', [s '/Malha_posicao']);
ch.Script = sprintf(['function pos = malha_posicao(ref, v, bp, bs, Ts_int)\n' ...
    '%%#codegen\n' ...
    'persistent p dir\n' ...
    'if isempty(p), p = 0; dir = 0; end\n' ...
    'e = ref - p;\n' ...
    'if dir == 0 && abs(e) > bp\n' ...
    '    dir = sign(e);\n' ...
    'end\n' ...
    'if dir ~= 0\n' ...
    '    p = p + dir * min(v * Ts_int, abs(e));\n' ...
    '    e = ref - p;\n' ...
    '    if abs(e) < bs || sign(e) ~= dir\n' ...
    '        dir = 0;\n' ...
    '    end\n' ...
    'end\n' ...
    'p = min(max(p, 0), 100);\n' ...
    'pos = p;\n']);
ch.SampleTime = 'Ts_int';
% a entrada a 2 ms força o bloco a rodar na taxa da malha de posição do firmware
add_block('simulink/Discrete/Zero-Order Hold', [s '/Amostra_500Hz'], 'SampleTime', 'Ts_int', ...
    'Position', [60 140 80 160]);
add_block('simulink/Sources/Constant', [s '/v_valv'], 'Value', 'v_valv', 'Position', [20 175 60 185]);
add_block('simulink/Sources/Constant', [s '/banda_partir'], 'Value', 'banda_partir', 'Position', [20 195 60 205]);
add_block('simulink/Sources/Constant', [s '/banda_parar'], 'Value', 'banda_parar', 'Position', [20 215 60 225]);
add_block('simulink/Sources/Constant', [s '/Ts_int'], 'Value', 'Ts_int', 'Position', [20 235 60 245]);

% ---- seus modelos (saída normalizada)
add_block('simulink/Continuous/Transport Delay', [s '/Atraso_tf1'], 'DelayTime', 'G_atraso', ...
    'Position', [270 95 320 125]);
add_block('simulink/Continuous/Transfer Fcn', [s '/tf1'], 'Numerator', 'G_num', ...
    'Denominator', 'G_den', 'Position', [360 90 450 130]);
% o bloco do nlarx declara passagem direta (apesar de nk = 1) e fecha um laço
% algébrico com o PID; a Memory (1 passo de 1 ms) quebra o laço sem efeito prático
add_block('simulink/Discrete/Memory', [s '/Memoria'], 'Position', [320 185 340 215]);
add_block('slident/Models/Nonlinear ARX Model', [s '/nlarx1'], 'sys', 'modelo_nl', ...
    'ICspec', 'Input and output values', 'U0', '0', 'Y0', '0', 'Position', [360 180 450 220]);
add_block('simulink/Sources/Constant', [s '/modelo'], 'Value', 'modelo_planta', ...
    'Position', [470 60 520 80]);
add_block('simulink/Signal Routing/Multiport Switch', [s '/Seleciona'], 'Inputs', '2', ...
    'Position', [550 60 580 220]);
add_block('simulink/Math Operations/Gain', [s '/escala_bar'], 'Gain', 'escala', ...
    'Position', [610 125 660 155]);

% ---- p0, perturbação e ruído (colorido pelo mesmo filtro do firmware)
add_block('simulink/Sources/Constant', [s '/p0'], 'Value', 'p0', 'Position', [690 200 720 220]);
add_block('simulink/Sources/Step', [s '/Perturbacao'], 'Time', 'dist_t', 'Before', '0', ...
    'After', 'dist_amp', 'SampleTime', '0', 'Position', [690 240 720 270]);
add_block('simulink/Sources/Random Number', [s '/Ruido'], 'Mean', '0', ...
    'Variance', 'ruido_std^2*(2*tau_f+Ts)/Ts', 'Seed', '23341', 'SampleTime', 'Ts', ...
    'Position', [600 290 630 320]);
add_block('simulink/Discrete/Discrete Transfer Fcn', [s '/Filtro_ruido'], ...
    'Numerator', '[Ts/(tau_f+Ts)]', 'Denominator', '[1 -tau_f/(tau_f+Ts)]', ...
    'SampleTime', 'Ts', 'Position', [660 285 740 325]);
add_block('simulink/Math Operations/Sum', [s '/Soma'], 'Inputs', '++++', ...
    'Position', [800 160 820 210]);

add_line(s, 'u_cmd/1', 'Amostra_500Hz/1', 'autorouting', 'smart');
add_line(s, 'Amostra_500Hz/1', 'Malha_posicao/1', 'autorouting', 'smart');
add_line(s, 'v_valv/1', 'Malha_posicao/2', 'autorouting', 'smart');
add_line(s, 'banda_partir/1', 'Malha_posicao/3', 'autorouting', 'smart');
add_line(s, 'banda_parar/1', 'Malha_posicao/4', 'autorouting', 'smart');
add_line(s, 'Ts_int/1', 'Malha_posicao/5', 'autorouting', 'smart');
add_line(s, 'Malha_posicao/1', 'Atraso_tf1/1', 'autorouting', 'smart');
add_line(s, 'Atraso_tf1/1', 'tf1/1', 'autorouting', 'smart');
add_line(s, 'Malha_posicao/1', 'Memoria/1', 'autorouting', 'smart');
add_line(s, 'Memoria/1', 'nlarx1/1', 'autorouting', 'smart');
add_line(s, 'Malha_posicao/1', 'pos_valv/1', 'autorouting', 'smart');
add_line(s, 'modelo/1', 'Seleciona/1', 'autorouting', 'smart');
add_line(s, 'tf1/1', 'Seleciona/2', 'autorouting', 'smart');
add_line(s, 'nlarx1/1', 'Seleciona/3', 'autorouting', 'smart');
add_line(s, 'Seleciona/1', 'escala_bar/1', 'autorouting', 'smart');
add_line(s, 'escala_bar/1', 'Soma/1', 'autorouting', 'smart');
add_line(s, 'p0/1', 'Soma/2', 'autorouting', 'smart');
add_line(s, 'Perturbacao/1', 'Soma/3', 'autorouting', 'smart');
add_line(s, 'Ruido/1', 'Filtro_ruido/1', 'autorouting', 'smart');
add_line(s, 'Filtro_ruido/1', 'Soma/4', 'autorouting', 'smart');
add_line(s, 'Soma/1', 'p_med/1', 'autorouting', 'smart');
end
