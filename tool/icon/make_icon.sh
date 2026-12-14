#!/usr/bin/env bash
# Cut the wheel out of the source painting and write the Android launcher icons.
# The painting (1024x1792) is not committed; pass its path. Needs ImageMagick 7.
#
#     tool/icon/make_icon.sh path/to/painting.png
#
# Adaptive icon: the layer is 108dp and launchers mask it to at most 72dp. The wheel
# is 70dp wide, so a circular mask leaves its rim whole; other mask shapes show
# @color/ic_launcher_background in the corners.
set -euo pipefail

src=${1:?usage: make_icon.sh path/to/painting.png}
res="$(cd "$(dirname "$0")/../.." && pwd)/android/app/src/main/res"
work=$(mktemp -d)

# The painted wheel is slightly wider than tall; squash it to a true circle.
magick "$src" -crop 992x974+20+13 +repage -resize '1024x1024!' \
  \( -size 1024x1024 xc:black -fill white -draw 'circle 511.5,511.5 511.5,1' \) \
  -alpha off -compose CopyOpacity -composite "$work/wheel.png"

# density, px per dp (x2, to keep hdpi's 1.5 an integer)
while read -r density scale; do
  dir="$res/mipmap-$density"
  canvas=$((108 * scale / 2)) wheel=$((70 * scale / 2)) legacy=$((48 * scale / 2))
  magick "$work/wheel.png" -resize "${wheel}x${wheel}" -background none \
    -gravity center -extent "${canvas}x${canvas}" \
    -quality 92 "$dir/ic_launcher_foreground.webp"
  magick "$work/wheel.png" -resize "${legacy}x${legacy}" -strip "$dir/ic_launcher.png"
done <<'DENSITIES'
mdpi 2
hdpi 3
xhdpi 4
xxhdpi 6
xxxhdpi 8
DENSITIES
