#!/bin/bash
cd "$HOME/cm1406/linux-next/sound/soc"
f=mediatek/mt8189/mt8189-nau8825.c
sed -n 64,130p $f
grep -nE 'static int mt8189_(rtxxxx|headset)' $f
awk '/^static int mt8189_rtxxxx_i2s_hw_params/,/^}/' $f
awk '/^static int mt8189_headset_codec_init/,/^}/' $f
grep -nE 'SND_SOC_DAPM_(OUTPUT|INPUT)\(' codecs/rt5645.c
grep -nE '"(Speaker|Headphone|DAC1|ADC).*(Volume|Switch)"' codecs/rt5645.c
grep -nE '0x01,|RT5645_SPK_VOL' codecs/rt5645.c | head
grep -nE 'supply_names' -A4 codecs/rt5645.c | head -8
grep -nE 'dmi_|rt5650|CODEC_TYPE_RT5650' codecs/rt5645.c | head -50
cd "$HOME/cm1406/recovery"; ls -R ucm/tarkin* 2>/dev/null
mkdir -p cras; for c in tarkin.18phi tarkin.s3411; do debugfs -R "rdump /etc/cras/$c cras" root-a.img 2>/dev/null; done
find cras -type f | head; find cras -name '*card*' -o -name 'mt8189*' | while read -r x; do [ -f "$x" ] && { echo "== $x"; head -60 "$x"; }; done
