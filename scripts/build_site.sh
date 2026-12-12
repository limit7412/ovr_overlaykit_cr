#!/usr/bin/env bash
# 公開するサイト（ランディングページ、使い方の案内、見本の画像、API の一覧）を組み立てる。
#
# 使い方:
#   ./scripts/build_site.sh [出力先のディレクトリ]
#
# 出力先を省くと _site に書く。出力先は、先に空にする。
# 見本の画像は scripts/preview.cr が描くので、Linux では libcairo と日本語の書体が要る。
# 環境変数 PREVIEW_FONT は、そのまま scripts/preview.cr へ渡る。
set -euo pipefail

cd "$(dirname "$0")/.."

OUTPUT="${1:-_site}"

rm -rf "$OUTPUT"
mkdir -p "$OUTPUT"

crystal run scripts/build_site.cr -- "$OUTPUT"
crystal run scripts/preview.cr -- "$OUTPUT/images"
crystal docs --output "$OUTPUT/api"

# ページの og:image は、見本と一緒に描いた画像を絶対 URL で指している。無ければ、貼った先で画像が出ない。
for image in ogp.png ogp-en.png; do
  [ -f "$OUTPUT/images/$image" ] || { echo "OGP の画像が無い: images/$image" >&2; exit 1; }
done

# GitHub Pages が Jekyll で処理し直さないようにする。
touch "$OUTPUT/.nojekyll"
