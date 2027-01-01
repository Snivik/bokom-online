#!/bin/sh
# Gets the human body that our drivers are made from: the data of MPFB, the MakeHuman add-on for Blender, 46 MB from
# Blender's own site. Its bodies, targets and skeletons are CC0 (https://static.makehumancommunity.org/about/license.html).
# Only its data is used; the add-on itself is never run. Everything lands in reference/cars/people/, which git ignores.
cd "$(dirname "$0")/../../.." || exit 1
to=reference/cars/people/mpfb
[ -f "$to/data/3dobjs/base.obj" ] && { echo "already there: $to"; exit 0; }
sum=c075b3e9b94b8e5556a5f03f4653602d02ea306de08126e8f55ed6dee28a2dad
mkdir -p "$to"
curl -sSfL -A curl -o "$to/mpfb.zip" "https://extensions.blender.org/download/sha256:$sum/add-on-mpfb-v2.0.18.zip" || exit 1
echo "$sum  $to/mpfb.zip" | sha256sum -c - || { rm "$to/mpfb.zip"; exit 1; }
unzip -q "$to/mpfb.zip" 'data/*' -d "$to" || unzip -q "$to/mpfb.zip" '*/data/*' -d "$to"
