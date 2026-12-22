#!/bin/bash
# Shows ChromeOS's audio profile for Tarkin and the parts of the mainline drivers that handle the RT5650.
cd "$HOME/cm1406/recovery"
for d in /usr/share/alsa/ucm /etc/cras; do debugfs -R "ls -p $d" root-a.img 2>/dev/null | awk -F/ '{print $6}' | grep -iE 'tarkin|rt5650|8189'; done
rm -rf ucm; mkdir ucm
debugfs -R "rdump /usr/share/alsa/ucm/mt8189_rt5650.tarkin ucm" root-a.img 2>/dev/null
debugfs -R "rdump /etc/cras/tarkin ucm" root-a.img 2>/dev/null
find ucm -type f | while read -r f; do echo "##### $f"; cat "$f"; done
cd ../linux-next/sound/soc
echo "##### machine driver"
grep -nE 'rt5650|RT5650|rt5645' -B1 -A14 mediatek/mt8189/mt8189-nau8825.c | sed -n 1,330p
echo "##### codec dt"
grep -nE 'device_property_read|regulator|devm_gpiod|cbj' codecs/rt5645.c
