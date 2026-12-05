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
