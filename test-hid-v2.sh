#!/usr/bin/env bash
# Teste incremental do gadget HID: liga 1 função por vez (teclado -> +mouse ->
# +consumer control -> +system control) e PARA pra você confirmar no PC antes
# de ir pra próxima. Isso isola se o problema do teste anterior foi só tempo
# de enumeração (mais provável) ou algo específico de ter várias interfaces
# HID juntas.
#
# Rode como root, direto no terminal do telefone (não via adb shell).
# Conecte no PC com um editor de texto focado ANTES de começar.
#
# Resultado em /root/test-hid-v2-results.txt

LOG=/root/test-hid-v2-results.txt
: > "$LOG"
say() { echo -e "\n===== $1 =====" | tee -a "$LOG"; }
run() { echo "+ $*" | tee -a "$LOG"; eval "$@" >>"$LOG" 2>&1; }
note() { echo ">>> $1" | tee -a "$LOG"; }
pause() {
  echo ">>> $1" | tee -a "$LOG"
  read -r -p ">>> Pressione ENTER quando confirmar (ou escrever) o resultado: " ans
  echo ">>> Resposta: $ans" | tee -a "$LOG"
}

ROOT=/sys/kernel/config/usb_gadget
TESTG="$ROOT/g_hidtest"

cleanup() {
  say "Restaurando gadget original"
  [ -e "$TESTG/UDC" ] && run "echo '' > '$TESTG/UDC'"
  for cfg in "$TESTG"/configs/c.1/hid.usb*; do rm -f "$cfg" 2>/dev/null; done
  for f in hid.usb0 hid.usb1 hid.usb2 hid.usb3; do
    rmdir "$TESTG/functions/$f" 2>/dev/null
  done
  rmdir "$TESTG/configs/c.1/strings/0x409" 2>/dev/null
  rmdir "$TESTG/configs/c.1" 2>/dev/null
  rmdir "$TESTG/strings/0x409" 2>/dev/null
  rmdir "$TESTG" 2>/dev/null
  if [ -n "$ORIG_GADGET" ] && [ -n "$UDC" ]; then
    run "echo '$UDC' > '$ORIG_GADGET/UDC'"
  fi
  say "Fim. Resultado completo em $LOG"
}
trap cleanup EXIT

UDC=$(ls /sys/class/udc 2>/dev/null | head -1)
echo "UDC detectado: ${UDC:-NENHUM}" | tee -a "$LOG"
[ -z "$UDC" ] && { note "Sem UDC - parando."; exit 1; }

ORIG_GADGET=""
for g in "$ROOT"/*/; do
  [ -f "${g}UDC" ] || continue
  [ "$(cat "${g}UDC" 2>/dev/null)" = "$UDC" ] && ORIG_GADGET="${g%/}"
done
echo "Gadget original ativo: ${ORIG_GADGET:-nenhum}" | tee -a "$LOG"
[ -n "$ORIG_GADGET" ] && run "echo '' > '$ORIG_GADGET/UDC'"
sleep 1

mountpoint -q /sys/kernel/config 2>/dev/null || run "mount -t configfs none /sys/kernel/config"
run "mkdir -p '$TESTG'"
cd "$TESTG" || exit 1
run "echo 0x1d6b > idVendor"
run "echo 0x0104 > idProduct"
run "echo 0x0200 > bcdUSB"
run "mkdir -p strings/0x409"
run "echo 'CLAUDEHIDTEST02' > strings/0x409/serialnumber"
run "echo 'Loukious-Lab' > strings/0x409/manufacturer"
run "echo 'HID Verdict Gadget v2' > strings/0x409/product"
run "mkdir -p configs/c.1/strings/0x409"
run "echo 'HID test config' > configs/c.1/strings/0x409/configuration"
run "echo 120 > configs/c.1/MaxPower"

mk_kbd() {
  run "mkdir -p functions/hid.usb0"
  run "echo 1 > functions/hid.usb0/protocol"
  run "echo 1 > functions/hid.usb0/subclass"
  run "echo 8 > functions/hid.usb0/report_length"
  printf '\x05\x01\x09\x06\xA1\x01\x05\x07\x19\xE0\x29\xE7\x15\x00\x25\x01\x75\x01\x95\x08\x81\x02\x95\x01\x75\x08\x81\x03\x95\x05\x75\x01\x05\x08\x19\x01\x29\x05\x91\x02\x95\x01\x75\x03\x91\x03\x95\x06\x75\x08\x15\x00\x25\x65\x05\x07\x19\x00\x29\x65\x81\x00\xC0' > functions/hid.usb0/report_desc
}
mk_mouse() {
  run "mkdir -p functions/hid.usb1"
  run "echo 2 > functions/hid.usb1/protocol"
  run "echo 1 > functions/hid.usb1/subclass"
  run "echo 3 > functions/hid.usb1/report_length"
  printf '\x05\x01\x09\x02\xA1\x01\x09\x01\xA1\x00\x05\x09\x19\x01\x29\x03\x15\x00\x25\x01\x95\x03\x75\x01\x81\x02\x95\x01\x75\x05\x81\x03\x05\x01\x09\x30\x09\x31\x15\x81\x25\x7F\x75\x08\x95\x02\x81\x06\xC0\xC0' > functions/hid.usb1/report_desc
}
mk_consumer() {
  run "mkdir -p functions/hid.usb2"
  run "echo 0 > functions/hid.usb2/protocol"
  run "echo 0 > functions/hid.usb2/subclass"
  run "echo 2 > functions/hid.usb2/report_length"
  printf '\x05\x0C\x09\x01\xA1\x01\x15\x00\x26\xFF\x03\x19\x00\x2A\xFF\x03\x75\x10\x95\x01\x81\x00\xC0' > functions/hid.usb2/report_desc
}
mk_syscontrol() {
  run "mkdir -p functions/hid.usb3"
  run "echo 0 > functions/hid.usb3/protocol"
  run "echo 0 > functions/hid.usb3/subclass"
  run "echo 1 > functions/hid.usb3/report_length"
  printf '\x05\x01\x09\x80\xA1\x01\x15\x00\x25\x01\x19\x81\x29\x83\x95\x03\x75\x01\x81\x02\x95\x01\x75\x05\x81\x03\xC0' > functions/hid.usb3/report_desc
}

bind_and_test() {
  local fase="$1"; shift
  say "Fase $fase: ligando ${*}"
  for f in "$@"; do
    run "ln -s functions/$f configs/c.1/$f 2>/dev/null || true"
  done
  run "echo '$UDC' > UDC"
  pause "Fase $fase subiu (${*}). Espere o Windows terminar de instalar/reconhecer ANTES de continuar."

  for f in "$@"; do
    case "$f" in
      hid.usb0) run "printf '\\x00\\x00\\x04\\x00\\x00\\x00\\x00\\x00' > /dev/hidg0"; sleep 0.3; run "printf '\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00' > /dev/hidg0" ;;
      hid.usb1) run "printf '\\x00\\x14\\x14' > /dev/hidg1"; sleep 0.3; run "printf '\\x00\\x00\\x00' > /dev/hidg1" ;;
      hid.usb2) run "printf '\\xE9\\x00' > /dev/hidg2"; sleep 0.3; run "printf '\\x00\\x00' > /dev/hidg2" ;;
      hid.usb3) run "printf '\\x00' > /dev/hidg3" ;;
    esac
  done
  pause "Fase $fase: o que aconteceu de visível/audível no PC agora?"

  # desliga pra reconfigurar a próxima fase sem acumular estado estranho
  run "echo '' > UDC"
  sleep 1
}

mk_kbd
bind_and_test "A (só teclado)" hid.usb0

mk_mouse
bind_and_test "B (teclado + mouse)" hid.usb0 hid.usb1

mk_consumer
bind_and_test "C (teclado + mouse + consumer control)" hid.usb0 hid.usb1 hid.usb2

mk_syscontrol
bind_and_test "D (as 4 funções juntas)" hid.usb0 hid.usb1 hid.usb2 hid.usb3

say "Resumo"
echo "Veja as respostas de cada fase acima no $LOG pra saber exatamente onde (se foi o caso) parou de funcionar." | tee -a "$LOG"
# cleanup roda via trap EXIT
