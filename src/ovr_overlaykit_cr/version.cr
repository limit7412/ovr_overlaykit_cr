module OvrOverlaykit
  # ライブラリの版。shard.yml の version をコンパイルのときに読む。
  #
  # 版を書く場所を shard.yml の 1 つにするためである。タグも shard.yml から作る（.github/workflows/release.yml）。
  VERSION = {{ read_file("#{__DIR__}/../../shard.yml").lines.find(&.starts_with?("version:")).gsub(/\Aversion:\s*/, "").strip }}
end
