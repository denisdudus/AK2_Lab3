# Лабораторна робота 3

**Дисципліна:** Архітектура комп'ютерів 2. Процесори
**Тема:** Розвертання Linux Kernel в середовищі програмного емулятора QEMU для архітектури процесорів ARM
**Виконав:** Дудус Деніс Андрійович, група ІО-44

Робота виконана за інструкцією «BeagleBone Black: Platform Bring Up with Upstream Components»:
Part 1 (Preparing the Tools), Part 2 (Obtaining and Building the Software), Part 3.1 (QEMU Boot).

## Компоненти

| Компонент | Версія | Тулчейн | Результат |
|---|---|---|---|
| U-Boot | v2019.07, `am335x_evm_defconfig` | `arm-linux-gnueabihf-` 8.3 | `MLO`, `u-boot.img` |
| Linux kernel | 4.19.y, `multi_v7_defconfig` + `configs/bbb.cfg` | `arm-eabi-` 8.3 | `zImage`, `am335x-boneblack.dtb`, модулі |
| BusyBox | `1_31_stable`, `defconfig`, динамічна лінковка | `arm-linux-gnueabihf-` 8.3 | rootfs у `_install/`, `rootfs.cpio.gz` |
| QEMU | `qemu-system-arm`, машина `virt` | — | завантаження ядра + rootfs як initramfs |

## Структура репозиторію

```
Lab3/
├── README.md
├── scripts/lab3.sh          # усі кроки збірки та запуску
├── configs/bbb.cfg          # фрагмент конфігурації ядра для BBB (скрипт створює його сам)
├── rootfs/etc/              # init-скрипт rcS, mdev.conf, passwd, group, shadow, resolv.conf
└── screenshots/             # скриншоти з віртуалки (01–09)
```

## Як відтворити

Перевірено на Ubuntu 25.04 (VirtualBox, 8 vCPU, хостовий gcc 15).

```bash
./scripts/lab3.sh deps     # пакети хоста (потрібен sudo)
./scripts/lab3.sh tc       # ARM GCC 8.3 (Linux + Bare Metal) у /opt
./scripts/lab3.sh uboot    # U-Boot v2019.07 -> MLO, u-boot.img
./scripts/lab3.sh kernel   # Linux 4.19.y -> zImage, am335x-boneblack.dtb, модулі
./scripts/lab3.sh bb       # BusyBox 1_31_stable -> rootfs у _install/ + rootfs.cpio.gz
./scripts/lab3.sh qemu     # запуск у QEMU
```

Запуск у QEMU:

```bash
cd ~/repos/busybox
qemu-system-arm -kernel _install/boot/zImage -initrd rootfs.cpio.gz \
  -machine virt -nographic -m 512 \
  --append "root=/dev/ram0 rw console=ttyAMA0,115200 mem=512M"
```

Команди всередині емульованої системи:

```
/ # uname -a
/ # ls -l
/ # dmesg | grep init
/ # busybox --help | head -15
/ # cat /proc/cpuinfo
/ # free -m
/ # mount
/ # ps
/ # poweroff
```

Вийти з QEMU, якщо він завис після `poweroff`: `Ctrl-A`, потім `X`.

## Примітки

- У U-Boot v2019.07 файлу `am335x_boneblack_defconfig` вже немає: BeagleBone Black підтримується загальною конфігурацією `am335x_evm_defconfig`.
- Для сучасного хостового gcc (14–15) скрипт передає `HOSTCFLAGS="-fcommon -std=gnu11 ..."`, інакше старі host-утиліти U-Boot і ядра не компілюються.
- U-Boot v2019.07 не збирається сучасним хостовим gcc (≥10) через `multiple definition of yylloc` у `scripts/dtc/dtc-lexer.l`. Скрипт виправляє це так само, як в upstream (`YYLTYPE yylloc;` → `extern YYLTYPE yylloc;`).
- Машина `virt` у QEMU не потребує `.dtb` і завантажувача: ядро `multi_v7` запускається на будь-якій ARMv7-машині, а rootfs монтується як RAM-диск. Тому зміни всередині QEMU не зберігаються між запусками.
