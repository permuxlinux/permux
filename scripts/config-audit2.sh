#!/bin/bash
cd "$HOME/cm1406"; c=build/.config
for o in EXFAT_FS NTFS3_FS NTFS_FS UDF_FS ISO9660_FS SQUASHFS CIFS NFS_FS F2FS_FS XFS_FS BLK_DEV_LOOP DM_CRYPT BLK_DEV_DM WIREGUARD TUN BRIDGE VETH USB_VIDEO_CLASS MEDIA_USB_SUPPORT USB_PRINTER USB_SERIAL USB_ACM JOYSTICK_XPAD INPUT_JOYDEV HID_PLAYSTATION HID_NINTENDO HID_SONY UHID UINPUT HID_LOGITECH_HIDPP USB_GADGET TCP_CONG_BBR NET_SCH_FQ NET_SCH_FQ_CODEL NF_TABLES_INET NFT_CT NFT_MASQ NFT_NAT NFT_REJECT BINFMT_MISC BPF_SYSCALL USER_NS CGROUP_BPF SECURITY_APPARMOR DEFAULT_SECURITY LSM ANDROID_BINDER_IPC TCG_TIS_I2C_CR50 SND_ALOOP SCHED_CORE SCHED_AUTOGROUP TASKSTATS ZRAM_WRITEBACK CPU_IDLE_GOV_TEO DETECT_HUNG_TASK SOFTLOCKUP_DETECTOR HARDLOCKUP_DETECTOR AUDIT USB_DWC3 INPUT_TOUCHSCREEN I2C_HID_OF_GOODIX PCIEASPM_POWER_SUPERSAVE PCIEASPM_DEFAULT CPUSETS CFS_BANDWIDTH MODULE_SIG RFKILL BT_HCIUART RTW89 IWLWIFI ATH11K DRM_ACCEL ARM_SMMU CMA_SIZE_MBYTES SECCOMP BLK_DEV_NVME; do printf '%s ' "$(grep -E "^CONFIG_$o=" $c || echo "$o:NO")"; done; echo
echo "other vendors:"; grep -cE '^CONFIG_.*(QCOM|ROCKCHIP|TEGRA|MESON|SUNXI|EXYNOS|IMX|RENESAS|BCM2835|HISI|MVEBU|STM32|OMAP|TI_K3|XILINX|ZYNQ)' $c
grep -E '^CONFIG_.*(QCOM|ROCKCHIP|TEGRA|MESON|SUNXI|EXYNOS|IMX|RENESAS|HISI|K3)' $c | head -20 | paste -s
curl -sfL -o /dev/null -w 'linux-firmware mt8189/scp.img: %{http_code}\n' "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/mediatek/mt8189/scp.img"
curl -sfL "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/WHENCE" | grep -n 'mt8189' 
echo "$(sha256sum < scp.img)"; curl -sfL "https://gitlab.com/kernel-firmware/linux-firmware/-/raw/main/mediatek/mt8189/scp.img" | sha256sum
which dpkg-deb apt-ftparchive dpkg-scanpackages fakeroot nginx; curl -sI -m 6 http://apt.permux.qd.je | head -3; getent hosts apt.permux.qd.je permux.qd.je
tail -4 make-image.log | cut -c1-150
