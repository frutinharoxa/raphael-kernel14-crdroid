#!/usr/bin/env bash
# Teste abrangente do gadget USB HID via configfs: cria um gadget composto
# com 4 funções HID simultâneas (teclado, mouse, teclas de mídia/consumer
# control e um 4o genérico) e testa escrita em cada /dev/hidgX.
#
# IMPORTANTE:
#  - Rode como root, DIRETO no terminal do telefone (app NetHunter/Termux),
#    não via "adb shell" - o teste derruba e reconstrói o gadget USB, o que
#    inclui a própria conexão adb se ela depender dessa porta.
#  - Conecte o telefone num PC por cabo ANTES de rodar, com um editor de
#    texto focado nele (pra ver o teclado) - é um teste de duas pontas: o
#    kernel aceitar a escrita não prova que o PC do outro lado recebeu nada.
#  - O script restaura o gadget original no final (ou no Ctrl+C), sem tocar
#    na composição original do Android - só desliga/religa ela do UDC.
#
# Resultado em /root/test-hid-results.txt

LOG=/root/test-hid-results.txt
: > "$LOG"
say() { echo -e "\n===== $1 =====" | tee -a "$LOG"; }
run() { echo "+ $*" | tee -a "$LOG"; eval "$@" >>"$LOG" 2>&1; }
note() { echo ">>> $1" | tee -a "$LOG"; }

ROOT=/sys/kernel/config/usb_gadget
TESTG="$ROOT/g_hidtest"

cleanup() {
  say "Restaurando gadget original"
  [ -e "$TESTG/UDC" ] && run "echo '' > '$TESTG/UDC'"
  rm -f "$TESTG"/configs/c.1/hid.usb* 2>/dev/null
  rmdir "$TESTG"/functions/hid.usb0/* 2>/dev/null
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

say "0. Pré-condições"
run "mount | grep configfs"
mountpoint -q /sys/kernel/config 2>/dev/null || run "mount -t configfs none /sys/kernel/config"
run "ls $ROOT"

UDC=$(ls /sys/class/udc 2>/dev/null | head -1)
echo "UDC detectado: ${UDC:-NENHUM}" | tee -a "$LOG"
if [ -z "$UDC" ]; then
  note "Sem UDC - esse controlador USB não suporta modo gadget, ou o nó não existe neste kernel. Parando."
  exit 1
fi

ORIG_GADGET=""
for g in "$ROOT"/*/; do
  [ -f "${g}UDC" ] || continue
  if [ "$(cat "${g}UDC" 2>/dev/null)" = "$UDC" ]; then
    ORIG_GADGET="${g%/}"
  fi
done
echo "Gadget original ativo no UDC: ${ORIG_GADGET:-nenhum}" | tee -a "$LOG"

say "1. Desligando gadget original do UDC (temporário)"
[ -n "$ORIG_GADGET" ] && run "echo '' > '$ORIG_GADGET/UDC'"
sleep 1

say "2. Montando gadget de teste com 4 funções HID"
run "mkdir -p '$TESTG'"
cd "$TESTG" || exit 1
run "echo 0x1d6b > idVendor"   # Linux Foundation
run "echo 0x0104 > idProduct"  # Multifunction Composite Gadget
run "echo 0x0200 > bcdUSB"
run "mkdir -p strings/0x409"
run "echo 'CLAUDEHIDTEST01' > strings/0x409/serialnumber"
run "echo 'Loukious-Lab' > strings/0x409/manufacturer"
run "echo 'HID Verdict Gadget' > strings/0x409/product"
run "mkdir -p configs/c.1/strings/0x409"
run "echo 'HID test config' > configs/c.1/strings/0x409/configuration"
run "echo 120 > configs/c.1/MaxPower"

# --- função 0: teclado (boot keyboard, report de 8 bytes) ---
run "mkdir -p functions/hid.usb0"
run "echo 1 > functions/hid.usb0/protocol"
run "echo 1 > functions/hid.usb0/subclass"
run "echo 8 > functions/hid.usb0/report_length"
printf '\x05\x01\x09\x06\xA1\x01\x05\x07\x19\xE0\x29\xE7\x15\x00\x25\x01\x75\x01\x95\x08\x81\x02\x95\x01\x75\x08\x81\x03\x95\x05\x75\x01\x05\x08\x19\x01\x29\x05\x91\x02\x95\x01\x75\x03\x91\x03\x95\x06\x75\x08\x15\x00\x25\x65\x05\x07\x19\x00\x29\x65\x81\x00\xC0' > functions/hid.usb0/report_desc
echo "report_desc do teclado gravado ($(wc -c < functions/hid.usb0/report_desc) bytes)" | tee -a "$LOG"

# --- função 1: mouse (boot mouse, report de 3 bytes: botões/X/Y) ---
run "mkdir -p functions/hid.usb1"
run "echo 2 > functions/hid.usb1/protocol"
run "echo 1 > functions/hid.usb1/subclass"
run "echo 3 > functions/hid.usb1/report_length"
printf '\x05\x01\x09\x02\xA1\x01\x09\x01\xA1\x00\x05\x09\x19\x01\x29\x03\x15\x00\x25\x01\x95\x03\x75\x01\x81\x02\x95\x01\x75\x05\x81\x03\x05\x01\x09\x30\x09\x31\x15\x81\x25\x7F\x75\x08\x95\x02\x81\x06\xC0\xC0' > functions/hid.usb1/report_desc
echo "report_desc do mouse gravado ($(wc -c < functions/hid.usb1/report_desc) bytes)" | tee -a "$LOG"

# --- função 2: consumer control (teclas de mídia, report de 2 bytes) ---
run "mkdir -p functions/hid.usb2"
run "echo 0 > functions/hid.usb2/protocol"
run "echo 0 > functions/hid.usb2/subclass"
run "echo 2 > functions/hid.usb2/report_length"
printf '\x05\x0C\x09\x01\xA1\x01\x15\x00\x26\xFF\x03\x19\x00\x2A\xFF\x03\x75\x10\x95\x01\x81\x00\xC0' > functions/hid.usb2/report_desc
echo "report_desc de consumer control gravado ($(wc -c < functions/hid.usb2/report_desc) bytes)" | tee -a "$LOG"

# --- função 3: system control (power/sleep/wake, report de 1 byte) - o "4o" HID ---
run "mkdir -p functions/hid.usb3"
run "echo 0 > functions/hid.usb3/protocol"
run "echo 0 > functions/hid.usb3/subclass"
run "echo 1 > functions/hid.usb3/report_length"
printf '\x05\x01\x09\x80\xA1\x01\x15\x00\x25\x01\x19\x81\x29\x83\x95\x03\x75\x01\x81\x02\x95\x01\x75\x05\x81\x03\xC0' > functions/hid.usb3/report_desc
echo "report_desc de system control gravado ($(wc -c < functions/hid.usb3/report_desc) bytes)" | tee -a "$LOG"

say "3. Linkando as 4 funções na config e subindo o gadget"
for f in hid.usb0 hid.usb1 hid.usb2 hid.usb3; do
  run "ln -s functions/$f configs/c.1/$f"
done
run "echo '$UDC' > UDC"
sleep 2
run "ls -la /dev/hidg* 2>&1"

say "4. Testando escrita em cada /dev/hidgX (confira no PC conectado)"

note "hidg0 = teclado - deveria aparecer a letra 'a'"
run "printf '\\x00\\x00\\x04\\x00\\x00\\x00\\x00\\x00' > /dev/hidg0"
sleep 1
run "printf '\\x00\\x00\\x00\\x00\\x00\\x00\\x00\\x00' > /dev/hidg0"  # solta a tecla
echo "hidg0 write status: $?" | tee -a "$LOG"

note "hidg1 = mouse - o cursor deveria se mover na diagonal"
run "printf '\\x00\\x14\\x14' > /dev/hidg1"
sleep 1
run "printf '\\x00\\x00\\x00' > /dev/hidg1"
echo "hidg1 write status: $?" | tee -a "$LOG"

note "hidg2 = consumer control - deveria subir/mexer no volume (0xE9 0x00 = volume up)"
run "printf '\\xE9\\x00' > /dev/hidg2"
sleep 1
run "printf '\\x00\\x00' > /dev/hidg2"
echo "hidg2 write status: $?" | tee -a "$LOG"

note "hidg3 = system control - não deveria fazer nada visível (reservado), só confirma que a interface aceitou o write"
run "printf '\\x00' > /dev/hidg3"
echo "hidg3 write status: $?" | tee -a "$LOG"

say "5. Resumo"
echo "Se todos os 4 'write status' acima vieram 0, o kernel aceitou escrita nas 4 interfaces HID simultâneas." | tee -a "$LOG"
echo "O veredito de funcionamento de verdade (teclado digitou, mouse moveu, volume mudou) só vem da sua observação no PC conectado - preencha isso ao me mandar o log." | tee -a "$LOG"

# cleanup roda automaticamente via trap EXIT
