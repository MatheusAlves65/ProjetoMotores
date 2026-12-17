# Firmware CAN Input — Container 22

**Container:** [[Container 22|Container-22]] · **Código:** [`Container 22/CanInput_Container22`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2022/CanInput_Container22) · **Versão atual:** v2.1.16

## O que faz

Mesma base do [[firmware do Container 17|Container-17-Firmware-CanInput]], adaptada para ler as temperaturas do FuelTech EGT-4 a 1 Mbps.

_Descrever aqui o que mudou: leitura do EGT-4, histerese, novos IDs de configuração._

## Mensagens CAN

| ID | Sentido | Conteúdo |
|---|---|---|
| `0x02400000` (estendido) | EGT-4 → placa | Temperaturas (broadcast FuelTech) |
| `0x402` | PC → placa | Saídas digitais (relés) |
| `0x403`–`0x406` | PC → placa | Limites e histerese por sensor |
| `0x409` | PC → placa | Configuração da aquisição |
| `0x423`–`0x426` | placa → PC | Respostas e dados |

Protocolo: [`canmod-gen1.dbc`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2022/CanInput_Container22/canmod-gen1.dbc) e [`Protocol_FTCAN20.pdf`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2022).

## Como compilar e gravar

1. Compilar no PlatformIO; `copy_firmware.py` salva o `.hex` em `firmwares/`.
2. A gravação pela CAN está comentada no `platformio.ini`: hoje a gravação é pela USB. _Confirmar._
3. `test_CAN.py` é um sniffer em Python (Vector, canal 1) para conferir o tráfego.

## Versões

| Versão | Data | Mudanças |
|---|---|---|
| v2.1.16 | 31/07/2026 | _descrever_ |

## Problemas conhecidos

_a preencher_
