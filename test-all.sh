#!/usr/bin/env bash
# Testa de uma vez tudo que foi adicionado ao kernel14-raphael:
#   1) identificação do kernel
#   2) AWUS036NH (rt2800usb) - monitor + teste de injeção
#   3) wifi interno (QCACLD) - monitor + teste de injeção (patch Loukious)
#   4) Bluetooth interno via bluebinder
#
# Rode como root, de dentro do chroot/terminal do Kali NetHunter.
# Resultado vai para /root/test-all-results.txt - mande esse arquivo de volta.

LOG=/root/test-all-results.txt
: > "$LOG"
say() { echo -e "\n===== $1 =====" | tee -a "$LOG"; }
run() { echo "+ $*" | tee -a "$LOG"; eval "$@" >>"$LOG" 2>&1; }

# --- captura de dmesg em paralelo, do início ao fim do script ---
DMESG_LOG=/root/test-all-dmesg.txt
: > "$DMESG_LOG"
dmesg -c >/dev/null 2>&1   # limpa o buffer para só pegar eventos novos
(dmesg -w | grep -iE "monitor tx|inject|frame injection|rt2800|bluebinder|hci" >> "$DMESG_LOG" 2>&1) &
DMESG_PID=$!
trap 'kill $DMESG_PID 2>/dev/null' EXIT

say "1. Identificação do kernel"
run "cat /proc/version"
run "cat /proc/cmdline"
run "zcat /proc/config.gz 2>/dev/null | grep -E \"CONFIG_(RT2800USB|BT_HCIVHCI|BT_HCIUART_H4|BT_RFCOMM|FEATURE_FRAME_INJECTION_SUPPORT|KSU)=\""

say "2. AWUS036NH (adaptador externo rt2800usb) - conecte-o AGORA se ainda não estiver"
sleep 3
run "dmesg | grep -iE 'rt2800|new high-speed USB device' | tail -20"
run "ls /sys/bus/usb/devices/ 2>/dev/null"
run "ip link"
run "airmon-ng"
# Só considera "externa" uma interface cujo driver NÃO seja icnss (chip interno).
# icnss = Qualcomm interno (wlan0/wlan1/p2p0); rt2800usb aparece com esse nome.
EXT_IF=$(airmon-ng 2>/dev/null | awk '$3 != "" && $3 != "icnss" && $3 != "Driver" {print $2; exit}')
echo "Interface externa detectada (driver != icnss): ${EXT_IF:-nenhuma}" | tee -a "$LOG"
if [ -n "$EXT_IF" ]; then
  run "airmon-ng start $EXT_IF"
  sleep 2
  run "iw dev"
  MON_EXT=$(iw dev | awk -v want="$EXT_IF" '/Interface/{i=$2} /type monitor/{print i}' | grep -E "^${EXT_IF}(mon)?$" | tail -1)
  echo "Interface externa em monitor: ${MON_EXT:-não confirmada}" | tee -a "$LOG"
  [ -n "$MON_EXT" ] && run "aireplay-ng --test $MON_EXT &
    sleep 8; kill %1 2>/dev/null"
else
  echo "Nenhum adaptador externo com driver próprio detectado - pulando teste do AWUS036NH." | tee -a "$LOG"
fi

say "3. Wifi interno (QCACLD) - monitor mode + injeção (patch Loukious)"
run "svc wifi disable"
sleep 1
run "ip link set wlan0 down"
run "echo 4 > /sys/module/wlan/parameters/con_mode"
sleep 2
run "ip link set wlan0 up"
sleep 1
run "iw dev"
run "airmon-ng start wlan0"
sleep 2
run "iw dev"
MON_INT=$(iw dev | awk '/Interface/{i=$2} /type monitor/{print i}' | tail -1)
[ -z "$MON_INT" ] && MON_INT=wlan0
echo "Interface interna em monitor: $MON_INT" | tee -a "$LOG"
run "aireplay-ng --test $MON_INT &
  sleep 8; kill %1 2>/dev/null"

say "4. Bluetooth interno (bluebinder / BT Arsenal)"
run "which bluebinder"
run "pkill bluebinder 2>/dev/null; sleep 1"
run "bluebinder & sleep 5"
run "hciconfig -a"
run "hciconfig hci0 up"
sleep 1
run "hcitool -i hci0 lescan --duplicates &
  sleep 8; kill %1 2>/dev/null"

say "5. Restaurando estado normal"
run "ip link set wlan0 down"
run "echo 0 > /sys/module/wlan/parameters/con_mode"
run "ip link set wlan0 up"
run "svc wifi enable"
run "pkill bluebinder 2>/dev/null"

kill $DMESG_PID 2>/dev/null
say "6. dmesg capturado durante o teste (monitor tx / inject / bluebinder / rt2800)"
cat "$DMESG_LOG" | tee -a "$LOG"

echo -e "\nPronto. Resultado completo em $LOG (e dmesg bruto em $DMESG_LOG)."
