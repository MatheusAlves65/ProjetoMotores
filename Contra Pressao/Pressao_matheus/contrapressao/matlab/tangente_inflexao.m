function R = tangente_inflexao(t, y, du, nsuave)
%TANGENTE_INFLEXAO  Parâmetros K, L e T pela tangente no ponto de inflexão
% (método da curva de reação de Ziegler-Nichols).
%
%   R = tangente_inflexao(t, y, du)          y = variação da saída, du = degrau de entrada
%   R = tangente_inflexao(t, y, du, nsuave)  suaviza y em nsuave amostras só para a derivada
%
%   Ponto de inflexão = máximo da derivada. A tangente nesse ponto cruza o
%   valor inicial (0) em t = L e o valor final em t = L + T.
%   R: K (saída/entrada), L, T, s (inclinação), ti, yi (ponto), yf (valor final)

if nargin < 4, nsuave = 1; end
ys = smoothdata(y(:), 'movmean', nsuave);
t  = t(:);
dy = gradient(ys, t);
[s, i] = max(dy);
yf = mean(y(t >= t(end) - 1));                      % valor final: média do último 1 s
R.ti = t(i);  R.yi = ys(i);  R.s = s;
R.L  = t(i) - ys(i) / s;                            % tangente cruza y = 0
R.T  = yf / s;                                      % de L até cruzar y = yf
R.yf = yf;
R.K  = yf / du;                                     % saída por unidade de entrada
end
