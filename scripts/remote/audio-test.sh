# Quiet 440 Hz tone (-26 dBFS) on the speakers with ChromeOS's routing, recorded by the internal mic to measure it.
# Everything is muted again at the end. The recording is analysed, then deleted.
export LC_ALL=C
c=mt8189rt5650
s() { amixer -q -c $c cset "name=$1" "$2" || echo "FAILED: $1"; }
start=$(date +%s)
s 'DAC1 L Mux' 'IF1 DAC'; s 'DAC1 R Mux' 'IF1 DAC'
s 'DAC1 MIXL DAC1 Switch' 1; s 'DAC1 MIXR DAC1 Switch' 1
s 'A DAC1 L Mux' 'DAC1'; s 'A DAC1 R Mux' 'DAC1'
s 'Stereo DAC MIXL DAC L1 Switch' 1; s 'Stereo DAC MIXR DAC R1 Switch' 1
s 'I2SOUT0_CH1 DL0_CH1' 1; s 'I2SOUT0_CH2 DL0_CH2' 1
s 'UL0_CH1 AP_DMIC_UL_CH1' 1; s 'UL0_CH2 AP_DMIC_UL_CH2' 1
s 'Speaker Playback Volume' 17,17
spk() {
  s 'SPK MIXL DAC L1 Switch' $1; s 'SPK MIXR DAC R1 Switch' $1
  s 'SPOL MIX SPKVOL L Switch' $1; s 'SPOR MIX SPKVOL R Switch' $1
  s 'SPKVOL L Switch' $1; s 'SPKVOL R Switch' $1; s 'Speaker Channel Switch' $1,$1
}
cat > /tmp/tone.py <<'EOF'
import array, math, sys, wave
if sys.argv[1] == "make":
    n = 48000 * 3; a = array.array("h")
    for i in range(n):
        env = min(1, i / 4800, (n - i) / 4800)
        v = int(32767 * 0.05 * env * math.sin(2 * math.pi * 440 * i / 48000)); a += array.array("h", (v, v))
    w = wave.open("/tmp/tone.wav", "wb"); w.setnchannels(2); w.setsampwidth(2); w.setframerate(48000); w.writeframes(a.tobytes()); w.close()
else:
    w = wave.open(sys.argv[2]); a = array.array("h", w.readframes(w.getnframes()))[0::2][24000:]
    if not a: sys.exit("empty recording")
    m = sum(a) / len(a); rms = math.sqrt(sum((x - m) ** 2 for x in a) / len(a))
    def g(f):
        r = sum((x - m) * math.cos(2 * math.pi * f * i / 48000) for i, x in enumerate(a)); q = sum((x - m) * math.sin(2 * math.pi * f * i / 48000) for i, x in enumerate(a))
        return 2 * math.hypot(r, q) / len(a)
    print(sys.argv[2], "rms=%.1f  440Hz=%.2f  (reference 390Hz=%.2f 500Hz=%.2f)" % (rms, g(440), g(390), g(500)))
EOF
python3 /tmp/tone.py make
echo "##### silence"; arecord -q -D hw:$c,2 -f S16_LE -r 48000 -c 2 -d 3 /tmp/sil.wav; python3 /tmp/tone.py check /tmp/sil.wav
echo "##### tone"; spk 1
arecord -q -D hw:$c,2 -f S16_LE -r 48000 -c 2 -d 4 /tmp/rec.wav & sleep 0.4
aplay -D hw:$c,0 /tmp/tone.wav; echo "aplay: $?"; wait
python3 /tmp/tone.py check /tmp/rec.wav
spk 0
rm -f /tmp/tone.py /tmp/tone.wav /tmp/sil.wav /tmp/rec.wav
echo "##### kernel"; journalctl -k --since "@$start" --no-pager -o cat | cut -c1-180 | head -30
