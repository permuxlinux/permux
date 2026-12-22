# Traces one failing decode and lists the decoder's formats.
export LC_ALL=C DEBIAN_FRONTEND=noninteractive
apt-get -q -y --no-install-recommends install v4l-utils strace 2>&1 | tail -1
v4l2-ctl -d /dev/video2 --all 2>&1 | head -60
v4l2-ctl -d /dev/video2 --list-formats-out-ext --list-formats-ext 2>&1 | head -40
cd /tmp; ffmpeg -loglevel error -y -f lavfi -i testsrc2=size=1920x1080:rate=30,format=yuv420p -t 0.2 -c:v libx264 -preset ultrafast t.mp4
LIBVA_DRIVERS_PATH=/usr/local/lib/va LIBVA_DRIVER_NAME=v4l2_request strace -f -e trace=openat,ioctl -o t.st ffmpeg -loglevel error -init_hw_device vaapi=va:/dev/dri/renderD128 -hwaccel vaapi -hwaccel_device va -hwaccel_output_format vaapi -i t.mp4 -frames:v 1 -vf hwdownload,format=nv12 -f null - 2>&1 | head -4
grep -nE 'VIDIOC|dma_heap|DMA_HEAP|libEGL|libgbm|media1' t.st | cut -c1-330 | head -60
rm -f t.st t.mp4
