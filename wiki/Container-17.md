# Container 17

> **Resumo:** sistema ARC de arrefecimento. Um ATmega2560 com MCP2515 aciona 8 relés (bomba, válvulas NA/NF) e as pontes H, lê temperaturas por CAN e desliga tudo se passar do limite. A operação é feita por um painel em MATLAB, com uma interface Vector VN1630A.

## Visão geral

| Item | Valor |
|---|---|
| Microcontrolador | ATmega2560 (Arduino Mega) + MCP2515, cristal de 8 MHz |
| Barramento CAN | 500 kbps |
| Fonte das temperaturas | Módulos CAN Input (mensagem `0x510`) |
| Interface com o PC | Vector VN1630A, canal 2 |
| Firmware atual | v1.1.9 (23/06/2026) |
| Código | [`Container 17/`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2017) |

## Projetos

| Projeto | Pasta | Página |
|---|---|---|
| Firmware CAN Input | `Container 17/Firmware_CanInput` | [[Container-17-Firmware-CanInput]] |
| Painel de controle MATLAB (NMOG) | `Container 17/NMOG_matlab` | [[Container-17-NMOG-MATLAB]] |
| Configuração dos módulos CAN Input 1 e 2 | `Container 17/can input 1`, `can input 2` | [[Container-17-Modulos-CAN-Input]] |

## Hardware instalado

_Preencher: foto do painel, lista de sensores, de relés e o que cada um aciona, ligação elétrica._

| Saída | Função |
|---|---|
| D1 | _a preencher_ |
| D2 | _a preencher_ |
| D3 | NA2/NF2 |
| D4 | NA1/NF1 |
| D5 | Bomba |
| D6–D8 | _a preencher_ |

## Estado atual

_O que está funcionando, o que está pendente, próximos passos._

## Histórico

| Data | O que foi feito |
|---|---|
| | |
