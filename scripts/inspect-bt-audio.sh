#!/bin/bash
# Prints the Bluetooth USB port, kill pins and audio nodes of ChromeOS's CM1406 tree, and the mainline audio driver's boards.
cd "$HOME/cm1406/recovery"
dts=dt/kb.dts
node() { awk -v n="$1" 'index($0,n" {"){p=1} p{print; o=gsub(/{/,"{"); c=gsub(/}/,"}"); d+=o-c; if(d==0) exit}' "$dts" | cut -c1-300; }
for n in 'usb@11270000' 'xs-phy@11b10000' 'bt-pins' 'wifi-pins' 'audio-codec@1a' 'audio-codec-pins' 'sound'; do echo "##### $n"; node "$n"; done
grep -nE '0x9100|bt-|bluetooth|kill' "$dts" | head -20
cd ../linux-next
ls sound/soc/mediatek/mt8189/
grep -nE 'compatible|rt5650|RT5650|rt5645' sound/soc/mediatek/mt8189/mt8189-nau8825.c
grep -n 'SND_SOC_MT8189_NAU8825' -A22 sound/soc/mediatek/Kconfig
cat arch/arm64/boot/dts/mediatek/mt8189-quigon-audio.dtsi
grep -n 'xs-phy@\|xsphy' -A3 arch/arm64/boot/dts/mediatek/mt8189-quigon-usb.dtsi | head -40
