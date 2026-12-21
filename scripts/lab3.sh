#!/usr/bin/env bash
# Lab3 AK2 - Dudus Denis, IO-44
set -euo pipefail
R=$HOME/repos; L=$R/logs; J=$(nproc); mkdir -p $R $L
T=gcc-arm-8.3-2019.03-x86_64
TL=$T-arm-linux-gnueabihf; TE=$T-arm-eabi
URL=https://developer.arm.com/-/media/Files/downloads/gnu-a/8.3-2019.03/binrel
HF="-O2 -fcommon -std=gnu11 -Wno-error=implicit-function-declaration -Wno-error=incompatible-pointer-types -Wno-error=int-conversion"
lin() { export ARCH=arm PATH=/opt/$TL/bin:$PATH CROSS_COMPILE="ccache arm-linux-gnueabihf-"; }
eab() { export ARCH=arm PATH=/opt/$TE/bin:$PATH CROSS_COMPILE="ccache arm-eabi-"; }
deps() {
  sudo apt update
  sudo apt install -y git build-essential bc bison flex libssl-dev libncurses-dev ccache curl wget xz-utils cpio gzip u-boot-tools qemu-system-arm python3
}
tc() {
  mkdir -p $R/tc; cd $R/tc
  for t in $TL $TE; do
    [ -d /opt/$t ] || { wget -c $URL/$t.tar.xz; sudo tar xJf $t.tar.xz -C /opt/; }
  done
  grep -q "$TL/bin" ~/.bashrc || echo "export PATH=/opt/$TL/bin:\$PATH" >> ~/.bashrc
}
uboot() {
  cd $R; [ -d u-boot ] || git clone https://source.denx.de/u-boot/u-boot.git
  cd u-boot; git checkout -f v2019.07
  sed -i 's/^YYLTYPE yylloc;/extern YYLTYPE yylloc;/' scripts/dtc/dtc-lexer.l
  lin; make distclean; make am335x_evm_defconfig
  make -j$J HOSTCFLAGS="$HF" 2>&1 | tee $L/uboot.log
  ls -lh MLO u-boot.img
}
kernel() {
  cd $R; [ -d linux-stable ] || git clone --depth 1 -b linux-4.19.y https://git.kernel.org/pub/scm/linux/kernel/git/stable/linux-stable.git
  cd linux-stable; eab; mkdir -p fragments
  cat > fragments/bbb.cfg <<'X'
CONFIG_USB_ANNOUNCE_NEW_DEVICES=y
CONFIG_USB_EHCI_ROOT_HUB_TT=y
CONFIG_AM335X_PHY_USB=y
CONFIG_USB_MUSB_TUSB6010=y
CONFIG_USB_MUSB_OMAP2PLUS=y
CONFIG_USB_MUSB_HDRC=y
CONFIG_USB_MUSB_DSPS=y
CONFIG_USB_MUSB_AM35X=y
CONFIG_USB_CONFIGFS=y
CONFIG_NOP_USB_XCEIV=y
CONFIG_USB_HID=y
CONFIG_USB_HIDDEV=y
CONFIG_USB_SERIAL=y
CONFIG_USB_SERIAL_PL2303=y
CONFIG_USB_SERIAL_GENERIC=y
CONFIG_USB_SERIAL_SIMPLE=y
CONFIG_USB_SERIAL_FTDI_SIO=y
CONFIG_USB_ULPI=y
CONFIG_USB_ULPI_BUS=y
CONFIG_BRIDGE=y
CONFIG_OF_OVERLAY=y
X
  export HOSTCFLAGS="$HF"
  ./scripts/kconfig/merge_config.sh arch/arm/configs/multi_v7_defconfig fragments/bbb.cfg
  make -j$J HOSTCFLAGS="$HF" zImage modules am335x-boneblack.dtb 2>&1 | tee $L/kernel.log
  ls -lh arch/arm/boot/zImage arch/arm/boot/dts/am335x-boneblack.dtb
}
bb() {
  cd $R; [ -d busybox ] || git clone https://git.busybox.net/busybox || git clone https://github.com/mirror/busybox.git
  cd busybox; git checkout 1_31_stable; lin
  make defconfig; make -j$J 2>&1 | tee $L/busybox.log; make install
  I=_install
  mkdir -p $I/{boot,dev,etc/init.d,lib,proc,root,sys/kernel/debug,tmp}
  printf '#!/bin/sh\nmount -t sysfs none /sys\nmount -t proc none /proc\nmount -t debugfs none /sys/kernel/debug\necho /sbin/mdev > /proc/sys/kernel/hotplug\nmdev -s\n' > $I/etc/init.d/rcS
  chmod +x $I/etc/init.d/rcS; ln -sfn bin/busybox $I/init
  K=$R/linux-stable
  cp $K/arch/arm/boot/zImage $K/arch/arm/boot/dts/am335x-boneblack.dtb $K/System.map $I/boot/
  cp $K/.config $I/boot/config
  (cd $K; eab; make INSTALL_MOD_PATH=$R/busybox/$I modules_install)
  cp -a $(arm-linux-gnueabihf-gcc -print-sysroot)/lib/*.so* $I/lib/
  echo '$MODALIAS=.* root:root 660 @modprobe "$MODALIAS"' > $I/etc/mdev.conf
  echo 'root:x:0:' > $I/etc/group
  echo 'root:x:0:0:root:/root:/bin/sh' > $I/etc/passwd
  echo 'root::10933:0:99999:7:::' > $I/etc/shadow
  echo 'nameserver 8.8.8.8' > $I/etc/resolv.conf
  cd $I; find . | cpio -o -H newc | gzip > ../rootfs.cpio.gz; cd ..
  ls -lh rootfs.cpio.gz $I/boot/zImage
}
qemu() {
  cd $R/busybox
  qemu-system-arm -kernel _install/boot/zImage -initrd rootfs.cpio.gz -machine virt -nographic -m 512 --append "root=/dev/ram0 rw console=ttyAMA0,115200 mem=512M"
}
case "${1:-}" in
  deps) deps;; tc) tc;; uboot) uboot;; kernel) kernel;; bb) bb;; qemu) qemu;;
  build) tc; uboot; kernel; bb;;
  *) echo "usage: deps|tc|uboot|kernel|bb|build|qemu";;
esac
