S=${S:-.}; cd $(dirname $0)/../../assets/komentar
A=(mulai_2.ogg:300 gila_1.ogg:3750 tepis_2.ogg:6150 rekan/ramai_1.ogg:8150 rekan/seru_2.ogg:11600 gol_1.ogg:16050)
I=(); F=""; M=""; n=1; for a in "${A[@]}"; do I+=(-i "${a%%:*}"); d=${a##*:}; F+="[$n:a]aresample=48000,aformat=channel_layouts=stereo,adelay=$d|$d[v$n];"; M+="[v$n]"; n=$((n+1)); done
ffmpeg -v error -y -i $S/trailer-baru.mp4 "${I[@]}" -filter_complex "$F${M}amix=$((n-1)):normalize=0:duration=longest,volume=1.7,apad,asplit[s1][s2];[0:a]volume=.8[m];[m][s1]sidechaincompress=threshold=.03:ratio=8:attack=15:release=350[d];[d][s2]amix=2:normalize=0:duration=first,alimiter=limit=.93[o]" -map 0:v -map "[o]" -c:v copy -c:a aac -b:a 160k -t 25.76 -movflags +faststart $S/trailer-suara.mp4
