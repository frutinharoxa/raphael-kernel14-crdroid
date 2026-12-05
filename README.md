# raphael-kernel14-crdroid

Kernel personalizado para o **Redmi K20 Pro / Mi 9T Pro (raphael)** rodando
**crDroid 10.11 (Android 14)**.

Nenhum destes artefatos foi validado por terceiros. Testados até agora por mim
no meu próprio aparelho, com resultado parcial — ver `STATUS.md`.

## Base

- Repositório: [`crdroidandroid/android_kernel_xiaomi_sm8150`](https://github.com/crdroidandroid/android_kernel_xiaomi_sm8150)
- Branch: `14.0-raphael`
- Commit base: `a34c6aefe5274874f913a540ac8421dd7d144b5a` (08/12/2024)
- Versão: Linux 4.14.353

## O que foi adicionado em cima do kernel oficial

1. **Driver `rt2800usb`** (adaptador Ralink/Alfa AWUS036NH) + firmware
   `rt2870.bin` embutido via `CONFIG_EXTRA_FIRMWARE`.
2. **Bluetooth interno completo**: `BT_RFCOMM`, `BT_BNEP`, `BT_HIDP`,
   `BT_HCIVHCI`, `BT_HCIUART`/`HCIUART_H4`, `BT_HCIBTUSB` — necessários para o
   BT Arsenal do Kali NetHunter e para o `bluebinder`.
3. **Patch de injeção de frames no wifi interno (QCACLD-3.0)**, de autoria de
   [Loukious](https://github.com/Loukious/android_kernel_xiaomi_sm8150/commit/8f0698bf92abef517980fe9a84615cd8bad16622) —
   ver `patches/README.md`.
4. KernelSU-Next + SUSFS já vinham no código-base do crDroid, mantidos como
   estavam.

## Estrutura

```
patches/    patch(es) aplicados sobre o código-base, com notas de aplicação
configs/    fragmentos de config usados e o .config final completo
build.sh    script que reproduz o processo do zero
```

## Como gerar o zip flashável

```bash
./build.sh
# empacote kernel/out/arch/arm64/boot/Image.gz num AnyKernel3
# (device.name1=raphael, device.name2=raphaelin, BLOCK=boot, IS_SLOT_DEVICE=0)
```

Ou pule o build e use um AnyKernel3 pronto com o `Image.gz` gerado, copiando o
`anykernel.sh` do [osm0sis/AnyKernel3](https://github.com/osm0sis/AnyKernel3).

## Como flashar

Sempre com backup do `boot.img` original antes:

```bash
adb shell su -c "dd if=/dev/block/bootdevice/by-name/boot of=/sdcard/boot-original.img"
adb pull /sdcard/boot-original.img
```

Instalação via recovery (sideload):

```bash
adb sideload nome-do-zip.zip
```

Reverter: `fastboot flash boot boot-original.img`.

## Aviso

Kernel experimental, não assinado pela crDroid, feito por modificação do
código-fonte oficial. O patch de injeção contorna uma limitação do firmware
fechado da Qualcomm; use por sua conta e risco, e só em redes próprias ou com
autorização.
