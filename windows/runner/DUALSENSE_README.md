# DualSense no v1_game

O launcher l? o DualSense (`054C:0CE6`) e o DualSense Edge (`054C:0DF2`) pelo Raw Input do Windows. O mesmo leitor do Nav Flutuante trata tr?s formatos HID.

| Formato | ID | Tamanho | In?cio dos eixos | In?cio dos bot?es |
| --- | --- | --- | --- | --- |
| USB | `0x01` | 64 bytes | 1 | 8 |
| Bluetooth simples | `0x01` | 10 bytes, ou 78 no buffer do Windows | 1 | 5 |
| Bluetooth estendido | `0x31` | 78 bytes | 2 | 9 |

Os ?ndices come?am no byte do ID. O leitor escolhe o formato a cada relat?rio, separa os relat?rios de uma mesma mensagem do Windows e valida o CRC do Bluetooth estendido.

- [raw_input_gamepad.cpp](raw_input_gamepad.cpp) identifica cada dispositivo, acompanha conex?o e desconex?o e mant?m o estado por dispositivo.
- [dualsense_controller.cpp](dualsense_controller.cpp) concentra os mapas HID. Os formatos seguem o [SDL](https://github.com/libsdl-org/SDL/blob/main/src/joystick/hidapi/SDL_hidapi_ps5.c) e o [driver PlayStation do Linux](https://github.com/torvalds/linux/blob/master/drivers/hid/hid-playstation.c).
- [bruta.dart](../../lib/Class/bruta.dart) traduz quadrado, cruz, c?rculo e tri?ngulo para `1`, `2`, `3` e `4`. O direcional usa `CIMA`, `BAIXO`, `ESQUERDA` e `DIREITA`. O anal?gico esquerdo envia os eixos juntos para a navega??o do launcher.
- [Paad.dart](../../lib/Class/Paad.dart) aplica a prioridade XInput. Quando h? um controle XInput, ele recebe os comandos e entra na contagem exibida. Quando o ?ltimo XInput desconecta, os DualSense nativos voltam a comandar o launcher e a entrar na contagem.

## Diagn?stico no Windows

O log nativo usa o prefixo `[GAMEPAD]`. A sa?da de depura??o mostra o VID/PID, o ID e o tamanho unit?rio do relat?rio, a quantidade de relat?rios na mensagem e o formato reconhecido. O runner registra tamb?m o primeiro relat?rio incompat?vel de cada conex?o.

| Mensagem | O que indica |
| --- | --- |
| `Raw Input registered` | O Windows aceitou o registro de gamepads e joysticks. |
| `DualSense connected` | O Windows exp?s um modelo reconhecido. |
| `report 0x01 size=78 ... (Bluetooth simple)` | O runner recebeu um relat?rio simples em um buffer de 78 bytes. |
| `report 0x31 size=78 ... (Bluetooth enhanced)` | O runner recebeu um relat?rio estendido com CRC v?lido. |
| `report ... (unsupported)` | O ID, o tamanho ou o CRC do relat?rio ? incompat?vel. |

As mudan?as no runner entram no execut?vel Windows gerado a partir desta vers?o.
