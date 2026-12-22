#!/bin/bash
# The installation as the user does it: inside the image itself, as the live user, through the real window (off screen),
# sudo and the arm64 tools, onto a fake disk. Screenshots go to $1 when given. Run as root with WORK set.
set -euo pipefail
here=$(cd "$(dirname "$0")/.." && pwd); export WORK=${WORK:?set WORK}
. "$here/scripts/image-lib.sh"
copy=$WORK/gui-test.img disk=$WORK/gui-target.img
# sudo needs an emulator registered with the "C" flag (credentials), which is not the default
bf=/proc/sys/fs/binfmt_misc; bn=permux-test-aarch64
end() { [ ! -e $bf/$bn ] || echo -1 > $bf/$bn; close_image || true; dmsetup remove permux-test 2>/dev/null || true; [ -z "${t:-}" ] || losetup -d "$t"
  if [ -n "${KEEP:-}" ] && [ -f "$disk" ]; then mv "$disk" "$KEEP"; fi; rm -f "$copy" "$disk"; }       # KEEP: for scripts/test-boot.py
cp --sparse=always "$WORK/cm1406-permux.img" "$copy"; rm -f "$disk"; truncate -s 24G "$disk"
open_image "$copy"; trap end EXIT
if [ -e $bf/qemu-aarch64 ]; then
  hex() { sed -n "s/^$1 //p" $bf/qemu-aarch64 | sed 's/../\\x&/g'; }
  printf '%s' ":$bn:M::$(hex magic):$(hex mask):$(sed -n 's/^interpreter //p' $bf/qemu-aarch64):POCF" > $bf/register
fi
t=$(losetup -Pf --show "$disk")
# A used disk, with a volume that the system opened by itself on it
cgpt create "$t"; cgpt boot -p "$t" > /dev/null; cgpt add -i 1 -t data -b 204800 -s 2097152 -l STATE "$t"; partprobe "$t"
dmsetup create permux-test --table "0 2048 linear ${t}p1 0"
# Fake disks are loop devices, which the installer refuses outside of tests. The real disks of this PC must not even be listed:
# from inside the image, nothing shows that they are in use
sed -i 's/kinds = .*/kinds = ("loop",)/' "$m/usr/lib/permux/installer/permux-install"
grep -q 'kinds = ("loop",)$' "$m/usr/lib/permux/installer/permux-install"
# A network joined in the live session, and one whose password is not stored
nm=$m/etc/NetworkManager/system-connections; mkdir -p "$nm"
printf '[connection]\nid=Maison\ntype=wifi\npermissions=user:linux:;\n\n[wifi-security]\nkey-mgmt=wpa-psk\npsk=secret123\n' > "$nm/Maison.nmconnection"
printf '[connection]\nid=Sans\ntype=wifi\npermissions=user:linux:;\n\n[wifi-security]\nkey-mgmt=wpa-psk\npsk-flags=1\n' > "$nm/Sans.nmconnection"
chmod 600 "$nm"/*
cat > "$m/tmp/drive.py" <<'EOF'
import sys, time
source = open("/usr/lib/permux/installer/permux-installer-gui", encoding="utf-8").read().split("if __name__")[0]
exec(source)
target = sys.argv[1]
app = QApplication([]); w = Installer(); w.show(); shots = 0
B = QWizard.WizardButton


def shot():
    global shots
    app.processEvents(); w.grab().save(f"/tmp/gui-{shots}.png"); shots += 1


def press(button):
    app.processEvents()
    assert w.button(button).isEnabled(), f"button {button} is disabled on page {w.currentId()}"
    w.button(button).click(); app.processEvents()


shot(); press(B.NextButton)
rows = [w.disk.list.item(i) for i in range(w.disk.list.count())]
print("disks offered:", [r.text() for r in rows], flush=True)
assert [r.data(Qt.ItemDataRole.UserRole)["path"] for r in rows] == [target], "only the fake disk should be offered"
assert not w.button(B.NextButton).isEnabled(), "a disk is chosen before any click"
w.disk.list.setCurrentItem(rows[0]); shot(); press(B.NextButton)
w.user.fullname.setText("Élodie Test"); w.user.fullname.textEdited.emit("Élodie Test")
assert w.user.user.text() == "elodie", w.user.user.text()
w.user.password.setText("motdepasse"); w.user.again.setText("motdepasse"); shot(); press(B.NextButton)
w.options.ssh.setChecked(True); shot(); press(B.NextButton)
assert not w.button(B.CommitButton).isEnabled()
[c for c in w.currentPage().findChildren(QCheckBox)][0].setChecked(True); shot()
start = time.time(); press(B.CommitButton)
last = -1
while not w.progress.done and time.time() - start < 3000:
    app.processEvents(); time.sleep(0.05)
    if w.progress.bar.value() // 10 != last:
        last = w.progress.bar.value() // 10; print(w.progress.bar.value(), w.progress.label.text(), flush=True)
        if last == 4: shot()
shot()
print("RESULT", w.progress.bar.value(), w.progress.label.text().replace("\n", " "), flush=True)
print(w.progress.log.toPlainText(), flush=True)
sys.exit(not (w.progress.done and w.progress.bar.value() == 100 and "installé" in w.progress.label.text()))
EOF
chmod 644 "$m/tmp/drive.py"; chmod 1777 "$m/tmp"
r=0
in_root su linux -s /bin/bash -c "export LANG=fr_FR.UTF-8 QT_QPA_PLATFORM=offscreen; id -un; sudo -n -l | tail -3; python3 /tmp/drive.py $t" || r=$?
[ -z "${1:-}" ] || cp "$m"/tmp/gui-*.png "$1/"
echo "##### the installed disk"
fails=$r; ok() { if eval "$2"; then echo "PASS $1"; else echo "FAIL $1"; fails=$((fails + 1)); fi; }
d=$(mktemp -d); mount -o ro "${t}p4" "$d"; mount -o ro,noload "${t}p3" "$d/boot"; uuid=$(blkid -p -s UUID -o value "${t}p4")
for n in 1 2; do ok "slot $n is signed and boots this disk" "futility vbutil_kernel --verify ${t}p$n --verbose | grep -c root=UUID=$uuid > /dev/null"; done
ok "slots are bootable" "[ \$(cgpt show -i 1 -P $t)\$(cgpt show -i 1 -S $t)\$(cgpt show -i 2 -P $t) = 1015 ]"
ok "account" "grep -q '^elodie:x:1000:1000:Élodie Test:' $d/etc/passwd && ! grep -q '^linux:' $d/etc/passwd && [ -d $d/home/elodie ]"
ok "KDE alone, with its own login screen" "[ -e $d/usr/share/wayland-sessions/plasma.desktop ] && [ -x $d/usr/bin/kwin_wayland ] && [ ! -e $d/usr/share/xsessions/xfce.desktop ] && [ ! -e $d/usr/sbin/lightdm ] && [ \$(basename \$(readlink $d/etc/systemd/system/display-manager.service)) = sddm.service ] && grep -q plasma.desktop $d/var/lib/sddm/state.conf"
ok "no Xorg, the login screen runs on KWin" "[ ! -e $d/usr/bin/Xorg ] && [ -x $d/usr/bin/sddm ] && grep -qx DisplayServer=wayland $d/usr/lib/sddm/sddm.conf.d/permux.conf && [ ! -e $d/etc/sddm.conf.d/permux-x11.conf ] && ls $d/usr/lib/aarch64-linux-gnu/qt6/plugins/wayland-shell-integration/liblayer-shell.so > /dev/null"
ok "packages are all configured" "[ -z \"\$(chroot $d dpkg --audit)\" ] && chroot $d dpkg-query -W permux permux-kde > /dev/null && ! chroot $d dpkg-query -W permux-xfce permux-installer > /dev/null 2>&1"
ok "SSH was asked for" "[ -L $d/etc/systemd/system/multi-user.target.wants/ssh.service ]"
ok "known Wi-Fi is kept, for everyone" "grep -q psk=secret123 $d/etc/NetworkManager/system-connections/Maison.nmconnection && ! grep -q permissions $d/etc/NetworkManager/system-connections/Maison.nmconnection && [ \$(stat -c %a $d/etc/NetworkManager/system-connections/Maison.nmconnection) = 600 ]"
ok "Wi-Fi without its password is forgotten" "[ ! -e $d/etc/NetworkManager/system-connections/Sans.nmconnection ]"
ok "not a first boot for systemd" "[ -f $d/etc/machine-id ] && [ ! -s $d/etc/machine-id ]"
ok "no automatic login, no installer" "[ ! -e $d/etc/sddm.conf.d/permux-live.conf ] && [ ! -e $d/etc/sudoers.d/permux-live ] && [ ! -e $d/usr/lib/permux/installer ]"
umount -R "$d"; rmdir "$d"
echo "##### $fails failure(s)"; [ "$fails" = 0 ]
