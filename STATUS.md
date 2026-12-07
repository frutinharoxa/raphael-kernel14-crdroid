# Status de testes (atualizado 05/12/2026)

| Recurso | Status |
|---|---|
| Boot | OK, sem erros |
| Bluetooth interno via `bluebinder` (BT Arsenal) | **confirmado** — `hci0` sobe (tipo Virtual/VHCI), `hcitool lescan` encontra dispositivos |
| Modo monitor no wifi interno (`con_mode=4`) | **confirmado** |
| Injeção de frames no wifi interno (patch Loukious) | **confirmado de verdade** — ver abaixo |
| AWUS036NH (rt2800usb) via OTG | driver e firmware no kernel; **ainda não testado** — cabo OTG com defeito, teste adiado |

## Injeção no wifi interno — resultado do teste real

Teste feito com `test-all.sh` (ver raiz do repo), seção 3: `con_mode=4` →
`airmon-ng start wlan0` (monitor confirmado, canal 10) → `aireplay-ng --test
wlan0` contra uma rede real nas vizinhanças (não forjada), resultado do
próprio `aireplay-ng`:

```
19:29:22  Trying directed probe requests...
19:29:22  [BSSID/SSID ocultados] - channel: 9
...
19:29:23  Ping (min/avg/max): 1.697ms/12.648ms/143.803ms Power: -71.81
19:29:23  Injection is working!
```

Frame injetado e resposta real recebida — confirma que o firmware da ROM
aceita o caminho de TX do patch. Esse é o resultado mais forte possível
(a própria ferramenta validando, contra um AP de terceiros).

Os logs de depuração do kernel (`monitor tx path active`, etc.) não
apareceram no `dmesg` durante esse teste especificamente porque são logs de
disparo único por boot (`static bool ... logged` no código) — o wifi já
tinha sido usado antes do teste, então provavelmente já haviam disparado e
foram perdidos num `dmesg -c` anterior. Não é um problema; o resultado do
`aireplay-ng` já é prova suficiente.

## Gadget HID USB — resultado do teste incremental (`test-hid-v2.sh`)

Log completo em `logs/test-hid-v2-results.txt`. Teste incremental (liga 1
função HID por vez, com pausa pra conferir no Windows antes de ir pra
próxima):

| Fase | Funções ligadas | Resultado no Windows |
|---|---|---|
| A | teclado (hid.usb0) | **detectado e instalado** |
| B | teclado + mouse | **ambos detectados** |
| C | + consumer control (hid.usb2) | **falhou já na criação** — ver abaixo |
| D | + system control (hid.usb3) | mesma falha |

Teclado e mouse (as duas primeiras funções HID do gadget) funcionam de
ponta a ponta — enumeram e o Windows instala o driver. A 3ª e a 4ª função
(consumer control, system control) **nem chegam a ser criadas**: o próprio
`mkdir functions/hid.usb2` (configfs) falha com `No such device`, antes de
qualquer tentativa de bind no UDC. Isso acontece logo depois do
`echo '' > UDC` (desligar) da fase anterior.

Hipótese mais provável: limite de endpoints IN disponíveis no controlador
USB `a600000.dwc3` deste SoC — cada função HID consome um endpoint de
interrupção IN dedicado, e o gadget composto (Android + ADB + MTP, etc.)
já usa vários antes mesmo de chegar nas funções HID extras. A pergunta do
usuário no teste ("falta de sn ou identificação de barramento talvez?") é
uma hipótese alternativa, mas menos provável, já que o erro ocorre na
criação do nó em configfs (antes de qualquer string ser lida) e não no
bind/enumeração.

Não investigado ainda:
- Confirmar via `dmesg` o motivo exato do ENODEV no momento do `mkdir`
  (pode não aparecer nada, já que é um erro de configfs/kobject e não do
  driver `dwc3` em si).
- Testar se apenas 2 funções HID simultâneas é um teto rígido deste
  controlador, ou se dá pra liberar endpoint reduzindo outras funções do
  gadget padrão do Android antes do teste (ideia: desligar MTP/ADB
  temporariamente e tentar de novo só com as 4 HID).
- Testar a ordem invertida (criar as 4 funções HID todas de uma vez, antes
  de qualquer bind) para ver se o problema é específico do ciclo
  liga/desliga entre fases, e não da quantidade de funções em si.

## Pendências

- **AWUS036NH**: testar quando o cabo OTG novo chegar. No teste anterior, o
  adaptador não estava conectado — o script pegou por engano outra interface
  virtual do chip interno (`wlan1`, driver `icnss`) pensando ser o adaptador
  externo. O `test-all.sh` já foi corrigido para só considerar "externa"
  uma interface cujo driver (no `airmon-ng`) **não** seja `icnss`.
- Confirmar detecção do adaptador antes do teste de monitor/injeção:
  ```bash
  dmesg | grep -iE "rt2800|new high-speed USB device"
  ```
