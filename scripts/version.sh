#!/usr/bin/env bash
# shard.yml の version を取り出して書く。X.Y.Z の形でなければ失敗する。
#
# リリースのワークフローと CI が使う。版の形を 1 か所で確かめるために、スクリプトにしてある。
# プレリリースの版（X.Y.Z-testN など）は使わない。マージ前の変更は、アプリがコミットを指して試す。
set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
version="$(sed -n 's/^version:[[:space:]]*//p' "$root/shard.yml" | head -n 1 | tr -d "\"'[:space:]")"

if [[ ! "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
  echo "shard.yml の version が X.Y.Z の形でない: '$version'" >&2
  exit 1
fi

echo "$version"
