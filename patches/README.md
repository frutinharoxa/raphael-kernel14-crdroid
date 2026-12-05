# patches/

## 0001-loukious-frame-injection.patch

Origem: commit [`8f0698b`](https://github.com/Loukious/android_kernel_xiaomi_sm8150/commit/8f0698bf92abef517980fe9a84615cd8bad16622)
de [Loukious](https://github.com/Loukious), extraído do branch `patches` do
mesmo repositório (`patches/nethunter/07_packet_injection.patch`), onde ele
mantém o patch versionado e rebasado a cada atualização do crDroid.

Mantido atualmente contra o crDroid `17.0`; a versão aqui foi testada por
aplicação real (`git apply --check`) contra:

- **`14.0-raphael`** (este repositório): 47 de 49 arquivos aplicam limpo.
  Os 2 que falham (`Kbuild`, `configs/default_defconfig`) têm apenas
  flags cosméticas de build (aviso de compilador, timestamp de build,
  memdump) — nenhuma linha da lógica de injeção se perde. A flag que liga o
  recurso, `CONFIG_FEATURE_FRAME_INJECTION_SUPPORT`, entra de qualquer forma.
- **`16.0-raphael`** (ver `raphael-kernel16-crdroid`): aplica 100% limpo,
  sem nenhuma rejeição — a base de código está mais próxima da que o autor
  mantém hoje.

O patch mexe só em `drivers/staging/qcacld-3.0/` e
`drivers/staging/qca-wifi-host-cmn/` (driver de wifi compartilhado entre
todos os aparelhos sm8150: raphael, cepheus, vayu, nabu). Não toca em nada
específico de device tree.

## O que o patch faz

- Fila própria de injeção (`wma_frame_inject.c`) com confirmação de TX pelo
  firmware.
- Intercepta `__hdd_hard_start_xmit` quando a interface está em modo
  monitor (`hdd_is_monitor_tx_dev`) — ou seja, entra no mesmo caminho que
  ferramentas como `aireplay-ng`/`wifite` já usam para escrever num monitor
  interface, sem precisar de ioctl especial.
- Aceita frame cru ou com cabeçalho radiotap.
- Preserva número de sequência e cabeçalho QoS.
- Rotina de recuperação de erro de firmware (reinicia o contexto de
  injeção sozinho).
- Também expõe um ioctl próprio (`SIOCDEVPRIVATE_FRAME_INJECT`), usado por
  ferramentas que o autor escreveu — não é necessário para `aireplay-ng`.

## Limitações conhecidas

- Depende do firmware WLAN da ROM aceitar esse caminho de TX. Patch
  compilar e aplicar não garante que o firmware obedeça — só testar no
  aparelho confirma.
- A ativação do modo monitor neste driver (QCACLD-3.0) **não** segue o
  caminho genérico `iw ... set type monitor` nem o ioctl `SIOCSIWMODE`
  (ambos retornam `Operation not supported`). É preciso passar pelo
  parâmetro de módulo:

  ```bash
  ip link set wlan0 down
  echo 4 > /sys/module/wlan/parameters/con_mode
  ip link set wlan0 up
  ```

  ou por uma ferramenta que já saiba fazer isso (o `airmon-ng` do Kali
  NetHunter sabe; `aireplay-ng --test` e o `wifite` sozinhos, não —
  rode a ativação primeiro e só então aponte-os para a interface já em
  modo monitor).
