#!/bin/bash
# Diffs ChromeOS's own Lenovo (obiwan) and ASUS (tarkin) device trees, with phandles resolved to paths.
set -euo pipefail
cd "${WORK:-$HOME/cm1406}/recovery"
idx=$(awk -F'\t' '$3=="mt8189-skywalker-obiwan.dtb"{print $1}' images.tsv)
dumpimage -T flat_dt -p "$idx" -o dt/obiwan.lz4 kernel.itb >/dev/null
lz4 -dqf dt/obiwan.lz4 dt/obiwan.dtb
for b in obiwan mt8189-skywalker-tarkin; do
  dtc -q -s -I dtb -O dts dt/$b.dtb | python3 -c '
import re, sys
t = sys.stdin.read()
# phandle numbers differ between boards: replace them by node paths where a lone cell or list matches
stack, ph = [], {}
for l in t.splitlines():
    s = l.strip()
    if s.endswith("{"): stack.append(s[:-1].strip())
    elif s == "};": stack.pop()
    m = re.match(r"phandle = <(0x[0-9a-f]+)>;", s)
    if m: ph[m[1]] = "&" + stack[-1]
stack = []
skip = ("phandle =", "reg =", "interrupts =", "opp-", "linux,keymap", "gpio-line-names")
for l in t.splitlines():
    s = l.strip()
    if s.endswith("{"): stack.append(s[:-1].strip()); continue
    if s == "};": stack.pop(); continue
    if any("__" in x for x in stack) or not s or s.startswith("phandle"): continue
    if re.match(r"(\S*-supply|pinctrl-\d|remote-endpoint|sound-dai|power-domains|phys|backlight|gpio|\S*-gpios?|interrupts-extended|clocks) =", s):
        s = re.sub(r"0x[0-9a-f]+", lambda m: ph.get(m[0], m[0]) if int(m[0], 16) > 0 else m[0], s)
    print("/".join(stack[1:]) + " : " + s)
' > dt/$b.flat
done
diff dt/obiwan.flat dt/mt8189-skywalker-tarkin.flat | grep '^[<>]' | grep -v 'gpio-line-names' | cut -c1-260 || true
echo "##### tarkin nodes"
grep -E 'edp-tx|backlight|trackpad|usb-hub|usb@|usb_|pp3300|pp1800|regulator-pp|spi@11010800|pcie|onboard|hub' dt/mt8189-skywalker-tarkin.flat | grep -vE 'clocks =|clock-names|assigned' | cut -c1-220 | head -230
