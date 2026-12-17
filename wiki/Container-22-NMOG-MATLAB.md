# Painel MATLAB NMOG — Container 22

**Container:** [[Container 22|Container-22]] · **Código:** [`Container 22/NMOG_matlab_container_22`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2022/NMOG_matlab_container_22)

## O que faz

Painel em MATLAB para operar o sistema ARC com o EGT-4 (Vector VN1630A, canal 2, 1 Mbps):

- Leitura passiva do EGT-4 (broadcast `0x02400000`)
- Limites de temperatura independentes, com histerese (`0x403` a `0x406`)
- Configuração da aquisição (`0x409`)
- Máquina de estados e acionamento manual dos relés (`0x402`)

## Arquivos

| Arquivo | Para que serve |
|---|---|
| `Controle_NMOG.m` | Script principal (menu) |
| `Controle_NMOG_V1.prj`, `Controle_NMOG2.prj` e pastas | Projetos de compilação (executável standalone) |
| `canmod_genmath.dbc` | Banco de mensagens CAN |

## Como usar

_Passo a passo no laboratório._

## Histórico

| Data | O que foi feito |
|---|---|
| | |
