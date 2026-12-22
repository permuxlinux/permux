# Extends the root partition (last on the USB SSD) to the end of the disk, online.
export LC_ALL=C
set -euo pipefail
r=$(findmnt -no SOURCE / | sed 's/\[.*//'); d=/dev/$(lsblk -no PKNAME "$r" | head -1)
[ "$(lsblk -dno TRAN "$d")" = usb ] && [ "$r" = "${d}4" ] && [ "$(findmnt -no FSTYPE /)" = btrfs ]
[ -f /root/gpt-avant-agrandissement.bin ] || sgdisk --backup=/root/gpt-avant-agrandissement.bin "$d" | tail -1
# The table still has the size of the image: rebuild the backup copy at the real end of the disk from the main one
before=$(sfdisk -d "$d" | grep '^/dev')
sgdisk -e "$d" | tail -1
[ "$before" = "$(sfdisk -d "$d" | grep '^/dev')" ] && echo "partitions unchanged"
start=$(cgpt show -i 4 -b "$d"); end=$(( $(blockdev --getsz "$d") - 33 )); size=$(( (end - start) / 2048 * 2048 ))
[ "$size" -gt "$(cgpt show -i 4 -s "$d")" ]
cgpt add -i 4 -s "$size" "$d"; sync
partx -u -n 4 "$d"; btrfs filesystem resize max /
cgpt show "$d" | grep -vE '^ *$'; sgdisk -v "$d" | tail -3; df -h /; btrfs device stats / | grep -v ' 0$' || true
