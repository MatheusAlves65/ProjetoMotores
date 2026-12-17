# Painel MATLAB NMOG — Container 17

**Container:** [[Container 17|Container-17]] · **Código:** [`Container 17/NMOG_matlab`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2017/NMOG_matlab)

## O que faz

Painel em MATLAB para operar o sistema ARC pela interface Vector VN1630A (canal 2, 500 kbps):

1. Conectar o hardware Vector
2. Verificar os módulos CAN (handshake com os 9 módulos)
3. Iniciar o controle automático
4. Modo filtragem (bomba ligada)
5. Modo arrefecimento (bomba + NA1)

Também configura os limites de temperatura (`0x403`) e a aquisição (taxa + start/stop).

## Arquivos

| Arquivo | Para que serve |
|---|---|
| `Controle_NMOG.m` | Script principal (menu) |
| `app1.mlapp` | Versão em App Designer |
| `Controle_NMOG_test*.prj` e pastas | Projetos de compilação (executável standalone) |
| `canmod_genmath.dbc` | Banco de mensagens CAN |

## Como usar

_Passo a passo no laboratório: ligar a Vector, abrir o MATLAB, rodar o script, o que conferir._

## Histórico

| Data | O que foi feito |
|---|---|
| | |
