# Loads the audio driver by hand (it stays blacklisted at boot) and lists the card. Plays nothing.
export LC_ALL=C
uname -r; bluetoothctl list; journalctl -k -b --no-pager -o cat | grep -iE 'btmtk|hci0' | head -5
journalctl --sync; sync
start=$(date +%s)
timeout 40 modprobe -v mt8189-nau8825; echo "modprobe: $?"
sleep 4
journalctl -k --since "@$start" --no-pager -o short-monotonic | cut -c1-190 | head -60
echo "##### cards"
cat /proc/asound/cards; aplay -l; arecord -l
cat /sys/kernel/debug/devices_deferred
if [ -d /proc/asound/mt8189rt5650 ]; then
  c=mt8189rt5650
  for s in 'Speaker Channel Switch' 'Headphone Channel Switch'; do amixer -q -c $c cset "name=$s" off,off; done
  amixer -c $c controls | wc -l
  for n in 'Speaker Playback Volume' 'Speaker ClassD Playback Volume' 'Headphone Playback Volume' 'DAC1 Playback Volume' \
    'Speaker Channel Switch' 'Headphone Channel Switch' 'SPKVOL L Switch' 'SPKVOL R Switch' 'DAC1 L Mux' 'DAC1 R Mux' \
    'A DAC1 L Mux' 'DAC1 MIXL DAC1 Switch' 'Stereo DAC MIXL DAC L1 Switch' 'SPK MIXL DAC L1 Switch' 'SPOL MIX SPKVOL L Switch' \
    'I2SOUT0_CH1 DL0_CH1' 'I2SOUT0_CH2 DL0_CH2' 'I2SOUT0_CH1 DL1_CH1' 'UL0_CH1 AP_DMIC_UL_CH1' 'UL1_CH1 I2SIN0_CH1' \
    'HPOVOL MIXL DAC1 Switch' 'HPO MIX HPVOL Switch' 'HPOVOL L Switch' 'RT5650 IF1 ADC1 Swap Mux' 'IN1 Boost' 'ADC Capture Volume'; do
    amixer -c $c cget "name=$n" 2>&1 | tr '\n' ' ' | tr -s ' ' | cut -c1-230; echo
  done
fi
echo "##### pipewire"
sudo -u linux XDG_RUNTIME_DIR=/run/user/1000 wpctl status 2>&1 | sed -n '/Audio/,/Video/p' | head -40
