function r = sim_contrapressao(ganhos, planta, semente, S)
%SIM_CONTRAPRESSAO  Simula a malha de contrapressão: PID do firmware + malha de posição
% da válvula (banda, velocidade, folga) + planta A ou B + ruído do sensor.
%
%   r = sim_contrapressao([kp ki kd], 'A')
%   r = sim_contrapressao([kp ki kd], 'B', semente, S)     S = plantas_contrapressao (editável)
%
%   r.t, r.sp, r.p (pressão real), r.y (medida), r.u (saída do PID), r.pos (motor),
%   r.borb (borboleta), r.partidas (lógico, a válvula começou a mover nesse passo)
%
%   Começa em regime no setpoint S.cen.sp0 (válvula parada, folga encostada no
%   sentido de fechar). Os S.cen.aquece s iniciais não são devolvidos.
%   PID igual ao include/pid.h: paralelo, derivada na medição com filtro de 1ª
%   ordem, integração condicional (anti-windup), saída de 0 a u_max.
%   Malha de posição igual à de valvula.h: parte com erro > partir, para com erro
%   < parar, PWM = pwm_min + kp_pos·|e| (até pwm_max), velocidade ∝ PWM, um ciclo
%   parado na inversão.

if nargin < 3 || isempty(semente), semente = 1; end
if nargin < 4 || isempty(S), S = plantas_contrapressao(); end
P = S.(planta);  V = S.valv;  C = S.cen;
kp = ganhos(1);  ki = ganhos(2);  kd = 0;
if numel(ganhos) >= 3, kd = ganhos(3); end
Ts = S.Ts;  Ti = S.Ti;  nint = round(Ts / Ti);

% ---- planta discreta (passo Ti)
if strcmp(P.tipo, 'tf2')
    n1 = P.num(1); n0 = P.num(2); a1 = P.den(2); a0 = P.den(3);
    A = [0 1; -a0 -a1];  B = [0; 1];  Cc = [n0 n1];
    M = expm([A B; 0 0 0] * Ti);
    Ad = M(1:2, 1:2);  Bd = M(1:2, 3);
    Kdc = n0 / a0;
else
    a = exp(-Ti / P.tau);  Kdc = P.K;
    nd = round(P.theta / Ti);
end

% ---- estado inicial em regime no sp0
pos0 = min(max(P.u_off + (C.sp0 - P.p_off) / Kdc, 0), V.u_max);
du0 = pos0 - P.u_off;
if strcmp(P.tipo, 'tf2')
    x = [du0 / a0; 0];
else
    yp = Kdc * du0;  buf = du0 * ones(nd + 1, 1);  ib = 1;
end
motor = pos0 + V.folga / 2;  borb = pos0;  dirv = 0;
integ = pos0;  deriv = 0;  med_ant = NaN;
fila = C.sp0 * ones(S.ruido.n_media, 1);  jf = 1;

% ---- ruído reprodutível
temRng = exist('rng', 'file') || exist('rng', 'builtin');
if temRng, estado = rng; rng(semente, 'twister'); else, randn('seed', semente); end %#ok<RAND>

N = round((C.aquece + C.fim) / Ts);
t = (0:N-1)' * Ts - C.aquece;
sp = C.sp0 * ones(N, 1);
for q = 1:size(C.degraus, 1)
    sp(t >= C.degraus(q, 1)) = C.degraus(q, 2);
end
ruido = S.ruido.sigma * randn(N, 1);
if temRng, rng(estado); end

y = zeros(N, 1);  p_v = y;  u_v = y;  pos_v = y;  borb_v = y;  part = false(N, 1);
p = C.sp0;  g = V.folga / 2;  af = Ts / (S.tf_deriv + Ts);
% constantes fora do laço (ler campos de struct a cada 2 ms custa caro no MATLAB)
tf2 = strcmp(P.tipo, 'tf2');
u_max = V.u_max;  parar = V.parar;  partir = V.partir;  pwm_min = V.pwm_min;
kp_pos = V.kp_pos;  pwm_max = V.pwm_max;  vmax = V.v;
u_off = P.u_off;  p_off = P.p_off;  n_media = S.ruido.n_media;
if tf2                       % x = Ad·x + Bd·du e p = p_off + Cc·x, escritos em escalares
    a11 = Ad(1, 1);  a12 = Ad(1, 2);  a21 = Ad(2, 1);  a22 = Ad(2, 2);
    b1 = Bd(1);  b2 = Bd(2);  c1 = Cc(1);  c2 = Cc(2);
    x1 = x(1);  x2 = x(2);
end
for k = 1:N
    % medição: bloco de 20 ms + ruído + média móvel do firmware
    fila(jf) = p + ruido(k);  jf = mod(jf, n_media) + 1;
    med = mean(fila);
    % PID (pid.h)
    e = sp(k) - med;
    if isnan(med_ant), med_ant = med; end
    deriv = deriv + af * (-(med - med_ant) / Ts - deriv);
    med_ant = med;
    Pp = kp * e;  Dd = kd * deriv;
    u = Pp + integ + Dd;
    if ~((u >= u_max && e > 0) || (u <= 0 && e < 0))
        integ = min(max(integ + ki * e * Ts, 0), u_max);
    end
    u = min(max(Pp + integ + Dd, 0), u_max);
    % malha de posição a 500 Hz + folga + planta
    for j = 1:nint
        err = u - motor;
        if dirv ~= 0, banda = parar; else, banda = partir; end
        novo = 0;
        if abs(err) > banda
            novo = sign(err) * min(pwm_min + kp_pos * abs(err), pwm_max);
        end
        nd_ = sign(novo);
        if nd_ ~= 0 && dirv ~= 0 && nd_ ~= dirv, novo = 0; nd_ = 0; end   % freia um ciclo
        if nd_ ~= 0 && dirv == 0, part(k) = true; end
        dirv = nd_;
        motor = min(max(motor + vmax * novo / pwm_max * Ti, 0), 100);
        if motor - borb > g, borb = motor - g; elseif borb - motor > g, borb = motor + g; end
        du = borb - u_off;
        if tf2
            x1n = a11 * x1 + a12 * x2 + b1 * du;
            x2 = a21 * x1 + a22 * x2 + b2 * du;
            x1 = x1n;
            p = p_off + (c1 * x1 + c2 * x2);
        else
            ud = buf(ib);  buf(ib) = du;  ib = mod(ib, nd + 1) + 1;
            yp = a * yp + (1 - a) * Kdc * ud;
            p = p_off + yp;
        end
    end
    y(k) = med;  p_v(k) = p;  u_v(k) = u;  pos_v(k) = motor;  borb_v(k) = borb;
end

k0 = t >= 0;
r = struct('t', t(k0), 'sp', sp(k0), 'p', p_v(k0), 'y', y(k0), 'u', u_v(k0), ...
           'pos', pos_v(k0), 'borb', borb_v(k0), 'partidas', part(k0), 'sp0', C.sp0, ...
           'planta', P.nome, 'ganhos', [kp ki kd]);
end
