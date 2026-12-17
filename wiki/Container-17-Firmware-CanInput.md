# Firmware CAN Input — Container 17

**Container:** [[Container 17|Container-17]] · **Código:** [`Container 17/Firmware_CanInput`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2017/Firmware_CanInput) · **Versão atual:** v1.1.9

## O que faz

- Aciona 8 relés e as pontes H (PWM nos timers 1, 2 e 4).
- Lê as temperaturas por CAN (`0x510`) com filtro digital. Se ficar 500 ms sem mensagem, mantém o último valor.
- Se a temperatura passa do máximo configurado, inicia um temporizador de segurança (timer 5 para o sensor 1, timer 3 para o sensor 2) que desliga os motores.
- Guarda os limites na EEPROM.
- Aceita gravação de firmware pela CAN (ver [[Bootloader CAN|Bootloader-CAN]]).

## Mensagens CAN

| ID | Sentido | Conteúdo |
|---|---|---|
| `0x243` | PC → placa | Reset para o bootloader |
| `0x401` | PC → placa | Heartbeat |
| `0x402` | PC → placa | Saídas digitais (relés) |
| `0x403` | PC → placa | Limites de temperatura |
| `0x404` | PC → placa | Configuração da aquisição |
| `0x405` | PC → placa | Start/Stop |
| `0x510` | módulo → placa | Temperaturas |
| `0x422`–`0x426` | placa → PC | Respostas e dados (`0x426`: pressão + válvula) |

O protocolo completo está em [`canmod-gen1.dbc`](https://github.com/MatheusAlves65/ProjetoMotores/tree/main/Container%2017/Firmware_CanInput/canmod-gen1.dbc).

## Como compilar e gravar

1. Abrir a pasta no PlatformIO e compilar. O script `copy_firmware.py` copia o `.hex` para `firmwares/` com a versão no nome.
2. Gravar pela CAN: `upload` no PlatformIO chama `firmware_can.py firmwares/firmware_latest.hex` (o caminho do Python está fixo no `platformio.ini`).

## Versões

| Versão | Data | Mudanças |
|---|---|---|
| v1.1.9 | 23/06/2026 | _descrever_ |

## Problemas conhecidos

_a preencher_
