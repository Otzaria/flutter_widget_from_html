# Native video fixture

`aspect_ratio_16_9.mp4` is a synthetic test pattern with silent audio. It was
generated for the resizing integration test; it contains no third-party media.
The iOS simulator loads a temporary file copied from this asset through the
existing `fwfh_chewie.VideoPlayer` widget. Android and signed iOS device runs
continue to use the network video.

The clip is 320 × 180 (16:9), lasts two seconds, and uses H.264 Constrained
Baseline with yuv420p pixels and AAC-LC audio. The MP4 metadata precedes the media
payload (`faststart`).

Generate it with FFmpeg 7.1.5:

```sh
ffmpeg -hide_banner -loglevel error -y \
  -f lavfi -i 'testsrc2=size=320x180:rate=15:duration=2' \
  -f lavfi -i 'anullsrc=channel_layout=stereo:sample_rate=44100' \
  -t 2 -map 0:v:0 -map 1:a:0 \
  -c:v libx264 -profile:v baseline -level:v 3.0 -pix_fmt yuv420p \
  -crf 28 -preset medium -threads:v 1 \
  -c:a aac -b:a 32k -threads:a 1 \
  -map_metadata -1 -fflags +bitexact -flags:v +bitexact -flags:a +bitexact \
  -movflags +faststart aspect_ratio_16_9.mp4
```

SHA-256: `27ad5b549edcbd9c12c64181ebd32fa0b97e3da373570ab4b2eeebdf90ee6b94`
