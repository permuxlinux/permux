#!/bin/bash
# The power chip must forget an alarm of the clock that has fired: while it remembers one, the Chromebook starts again as soon as it is
# turned off (kernel patch 0008). Sets an alarm 3 seconds ahead, without suspend, then reads the chip.
export LC_ALL=C
reg() { dd if=/sys/kernel/debug/regmap/1cc04000.pwrap/registers bs=11 skip=$(($1 / 2)) count=1 2>/dev/null | cut -d' ' -f2; }
remembered() { [ $((0x$(reg 0x588) & 0x80)) != 0 ]; }       # RTC_BBPU
case $(reg 0x0c) in                                         # PONSTS
  0001) why="the power button or the lid" ;;
  0002) why="the alarm of the clock" ;;
  *) why="reason $(reg 0x0c)" ;;
esac
echo "$(uname -r), last start of the power chip: $why"
! remembered || echo "an older alarm is still remembered"
echo 0 > /sys/class/rtc/rtc0/wakealarm; echo +3 > /sys/class/rtc/rtc0/wakealarm; sleep 5
if remembered; then echo "BAD: the alarm is remembered, turning off would be a restart"; exit 1; fi
echo "ok: the alarm fired and is forgotten"
