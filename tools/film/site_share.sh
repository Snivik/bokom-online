#!/usr/bin/env bash
# The picture for shared links: the word, and behind it nothing but the night.  tools/film/site_share.sh word.png out.jpg
W=$1; O=$2; T=$(mktemp -d)
magick -size 1800x1260 radial-gradient:'#3a1e0c-#000000' -gravity center -crop 1200x630+0-60 +repage $T/glow.png
magick -size 1200x630 gradient:'#0a0d17-#08070a' $T/glow.png -compose screen -composite $T/n.png
flakes() { magick -size 1200x630 -seed $1 xc:gray +noise Random -channel G -separate +channel -threshold $2% -morphology Dilate Disk:$3 -blur 0x$4 -evaluate multiply $5 $T/$1.png; }
flakes 7 99.975 0.5 0.7 0.5; flakes 9 99.99 1.5 1.3 0.45; flakes 12 99.998 3.5 3.2 0.35
magick $T/n.png $T/7.png -compose screen -composite $T/9.png -compose screen -composite $T/12.png -compose screen -composite \( $W -resize 1160x \) -gravity center -compose over -composite -quality 88 $O; rm -r $T
