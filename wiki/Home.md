# Wiki do Laboratório — ProjetoMotores

Aqui eu documento tudo o que faço no laboratório: montagem, firmware, ensaios, problemas e decisões.
O código fica no [repositório](https://github.com/MatheusAlves65/ProjetoMotores); esta wiki explica **o que** foi feito, **por quê** e **como reproduzir**.

## Containers

| Container | O que é | Projetos |
|---|---|---|
| [Container 17](Container-17) | Sistema ARC de arrefecimento, temperaturas lidas por módulos CAN Input (500 kbps) | [Firmware CAN Input (C17)](Container-17-Firmware-CanInput) · [Painel MATLAB NMOG (C17)](Container-17-NMOG-MATLAB) · [Módulos CAN Input (C17)](Container-17-Modulos-CAN-Input) |
| [Container 22](Container-22) | Sistema ARC de arrefecimento, temperaturas lidas pelo FuelTech EGT-4 (1 Mbps) | [Firmware CAN Input (C22)](Container-22-Firmware-CanInput) · [Painel MATLAB NMOG (C22)](Container-22-NMOG-MATLAB) |

## Outros projetos

- [[Contrapressão no escapamento|Contra-Pressao]]: controle PID da válvula borboleta (ESP32) e firmware do dinamômetro
- [[Bootloader CAN|Bootloader-CAN]]: gravar o ATmega2560 pela rede CAN
- [[Scripts de teste|Scripts-de-Teste]]: ferramentas em Python para testar relés e mensagens CAN

## Registro diário

- [[Diário de bordo|Diario-de-Bordo]]: o que foi feito em cada dia, em ordem cronológica
- [[Modelo de página de projeto|Modelo-de-Projeto]]: copie este modelo para criar a página de um projeto novo
