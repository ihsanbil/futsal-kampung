#!/bin/bash
# Bangun 5 varian pemain: wajah, rambut, warna kulit berbeda
Q=/mnt/project-files/futsal-kampung/quaternius/ubc-standard
B=/home/user/bvenv/bin/python
S=/home/user/scripts
O=/home/user/proto/var
mkdir -p $O
JG=(0 0 0.32 0.28 0)
build() { # idx kulit ras targets hair muscle weight height
  local i=$1
  ( JANGGUT="${JG[$i]:-0}" KULIT="$2" RAS="$3" TARGETS="$4" TINGGI=1.82 $B $S/mh_build.py -- $O/mh$i.gltf $6 $7 $8 $i > $O/b$i.log 2>&1 &&
    HAIR="$5" $B $S/kit_mh.py -- $O/mh$i.gltf $O/v$i export > $O/k$i.log 2>&1 && echo "OK $i" ) || echo "FAIL $i"
}
#build 0 "#b07650" "asian:0.6,caucasian:0.25,african:0.15" "" "$Q/Hair_SimpleParted.gltf" 0.68 0.45 0.58 &
#build 1 "#83543a" "african:0.5,asian:0.4,caucasian:0.1" "head/head-square.target:0.5,nose/nose-scale-horiz-incr.target:0.4,chin/chin-width-incr.target:0.4,mouth/mouth-lowerlip-height-incr.target:0.4" "$Q/Hair_Buzzed.gltf" 0.72 0.5 0.55 &
build 2 "#c4906a" "asian:0.85,caucasian:0.15" "head/head-oval.target:0.6,nose/nose-scale-vert-incr.target:0.3,cheek/l-cheek-bones-incr.target:0.4,cheek/r-cheek-bones-incr.target:0.4" "$Q/Hair_Buzzed.gltf" 0.62 0.42 0.62 &
build 3 "#9a6544" "asian:0.6,african:0.3,caucasian:0.1" "head/head-round.target:0.5,cheek/l-cheek-volume-incr.target:0.3,cheek/r-cheek-volume-incr.target:0.3,chin/chin-jaw-drop-incr.target:0.3,eyebrows/eyebrows-angle-down.target:0.4" "" 0.6 0.55 0.5 &
#build 4 "#b8805c" "asian:0.5,caucasian:0.4,african:0.1" "head/head-triangular.target:0.5,nose/nose-trans-forward.target:0.3,chin/chin-prominent-incr.target:0.4,forehead/forehead-scale-vert-incr.target:0.3" "$Q/Hair_SimpleParted.gltf" 0.75 0.4 0.72 &
wait
