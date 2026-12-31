#!/bin/bash
# kirim.sh <map foto>: menaruh foto sebagai objek git lepas (tidak masuk cabang mana pun) supaya bisa dibaca lewat API GitHub.
D=""
for f in "$1"/*.png; do
  [ -f "$f" ] || continue
  sips -s format jpeg -s formatOptions 75 -Z 1400 "$f" --out k.jpg > /dev/null
  python3 -c "import base64,json; json.dump({'encoding':'base64','content':base64.b64encode(open('k.jpg','rb').read()).decode()}, open('k.json','w'))"
  D="$D $(basename "$f" .png)=$(gh api "repos/$GITHUB_REPOSITORY/git/blobs" --input k.json --jq .sha)"
done
echo "::notice title=foto::$D"
