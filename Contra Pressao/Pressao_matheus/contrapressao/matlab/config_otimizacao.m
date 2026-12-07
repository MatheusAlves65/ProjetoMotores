function [S, C1, C2, refA, refB] = config_otimizacao(sementes)
%CONFIG_OTIMIZACAO  Simulador, controladores de base e referências de J para a otimização.
%
%   [S, C1, C2, refA, refB] = config_otimizacao()          sementes de S.custo.sementes
%   [S, C1, C2, refA, refB] = config_otimizacao(1:10)      outras sementes de ruído
%
%   Plantas A e B, C1 e C2 são os dos slides (fixos aqui, não dependem do que o
%   identifica_plantas achar em cada máquina):
%     A: (-0,1010 s + 0,7064)/(s² + 78,09 s + 408,5)      B: 0,00342 e^(-0,040 s)/(0,120 s + 1)
%     C1 = [138,2 722,9 1,77] (validado na bancada)        C2 = [160,8 753 0]
%   J = 1 é o C1 em cada planta.
%   Função custo: fA = @(g) custo_pid(g, 'A', refA, S);  fB = @(g) custo_pid(g, 'B', refB, S);

S = plantas_contrapressao();
if nargin >= 1 && ~isempty(sementes), S.custo.sementes = sementes; end
C1 = [138.2 722.9 1.77];
C2 = [160.8 753.0 0];
refA = custo_pid(C1, 'A', [], S);
refB = custo_pid(C1, 'B', [], S);
end
