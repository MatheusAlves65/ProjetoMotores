# Container 22

> **Resumo:** sistema ARC de arrefecimento, na mesma linha do [[Container 17|Container-17]], mas com as temperaturas de escape lidas de um **FuelTech EGT-4** (protocolo FTCAN 2.0) num barramento de **1 Mbps**.

## Visão geral

| Item | Valor |
|---|---|
| Microcontrolador | ATmega2560 (Arduino Mega) + MCP2515 |
| Barramento CAN | 1 Mbps |
| Fonte das temperaturas | FuelTech EGT-4, broadcast `0x02400000` (ID estendido) |
| Interface com o PC | Vector VN1630A, canal 2 |
| Firmware atual | v2.1.16 (31/07/2026) |
| Documentação do protocolo | [`Protocol_FTCAN20.pdf`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2022) |
| Código | [`Container 22/`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2022) |

## Projetos

| Projeto | Pasta | Página |
|---|---|---|
| Firmware CAN Input | `Container 22/CanInput_Container22` | [[Container-22-Firmware-CanInput]] |
| Painel de controle MATLAB (NMOG) | `Container 22/NMOG_matlab_container_22` | [[Container-22-NMOG-MATLAB]] |
| Contrapressão no escape (PID da válvula borboleta, ESP32) | `Contra Pressao/` | [[Container-22-Contra-Pressao]] |

## Diferenças em relação ao Container 17

- Temperaturas vêm do EGT-4 (leitura passiva do broadcast), não dos módulos CAN Input.
- CAN a 1 Mbps em vez de 500 kbps.
- Limites de temperatura independentes por sensor, com histerese (`0x403` a `0x406`); configuração de aquisição em `0x409`.
- _Completar com outras diferenças de hardware/montagem._

## Hardware instalado

_Preencher: foto do painel, sensores, relés e o que cada um aciona._

## Estado atual

_O que está funcionando, o que está pendente, próximos passos._

## Histórico

| Data | O que foi feito |
|---|---|
| | |
