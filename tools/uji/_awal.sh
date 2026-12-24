# Dipakai semua skrip di folder ini. GODOT: berkas Godot 4.5.1 (unduh dari github.com/godotengine/godot/releases). KERJA: folder sementara.
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
GODOT=${GODOT:-godot}
KERJA=${KERJA:-/tmp/futsal27}
mkdir -p "$KERJA"
# tiap proses memakai simpanan sendiri supaya tidak saling menimpa
rumah(){ mkdir -p "$KERJA/hu-$1"; echo "$KERJA/hu-$1"; }
