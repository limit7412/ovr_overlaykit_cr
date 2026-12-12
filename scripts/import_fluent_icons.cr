# Fluent UI System Icons の SVG から、アイコンの定数（src/ovr_overlaykit_cr/icons/fluent.cr）を作る。
#
# ライブラリは、実行時に SVG のファイルを読まない。使うアイコンだけを、ここで Crystal の定数へ直して入れる。
# アイコンを足すときは、SVG を取得して 1 つのディレクトリに置き、このスクリプトを走らせて、できたファイルを commit する。
#
# 使い方:
#   crystal run scripts/import_fluent_icons.cr -- <SVG を置いたディレクトリ>
#
# SVG は microsoft/fluentui-system-icons の assets/<名前>/SVG/ic_fluent_<名前>_24_<regular か filled>.svg である。
# 読めるのは、viewBox が正方形で、path 要素が 1 つだけの SVG である。Fluent の 1 色のアイコンは、この形をしている。
require "../src/ovr_overlaykit_cr/outline"

directory = ARGV.first? || abort "SVG を置いたディレクトリを渡す"
output = File.join(__DIR__, "..", "src", "ovr_overlaykit_cr", "icons", "fluent.cr")

record Entry, constant : String, size : String, data : String

entries = Dir.glob(File.join(directory, "ic_fluent_*.svg")).sort!.map do |file|
  svg = File.read(file)
  name = File.basename(file, ".svg").lchop("ic_fluent_")
  match = name.match(/\A(.+)_(\d+)_(regular|filled)\z/) || abort "#{file}: 名前が ic_fluent_<名前>_<大きさ>_<種類> の形でない"
  view = svg.match(/viewBox="0 0 ([\d.]+) ([\d.]+)"/) || abort "#{file}: viewBox が無い"
  abort "#{file}: viewBox が正方形でない" unless view[1] == view[2]
  abort "#{file}: 大きさが名前と合わない" unless view[1] == match[2]
  paths = svg.scan(/<path\b[^>]*\sd="([^"]+)"/)
  abort "#{file}: path 要素が 1 つではない" unless paths.size == 1
  abort "#{file}: path 以外の形がある" if svg.matches?(/<(circle|rect|ellipse|polygon|polyline|line|g)\b/)
  abort "#{file}: fill-rule の指定がある" if svg.includes?("fill-rule")
  data = paths[0][1]
  # 読めない命令があれば、ここで止める。
  OvrOverlaykit::Outline.parse(data)
  Entry.new("#{match[1]}_#{match[3]}".upcase, match[2], data)
end
abort "#{directory} に ic_fluent_*.svg が無い" if entries.empty?

File.open(output, "w") do |io|
  io << <<-HEADER
    # このファイルは scripts/import_fluent_icons.cr が作る。手で直さない。
    #
    # 輪郭は Fluent UI System Icons（https://github.com/microsoft/fluentui-system-icons）のものである。
    # Copyright (c) 2020 Microsoft Corporation。MIT License。表記は THIRD-PARTY-NOTICES.md にある。
    require "../icon"

    module OvrOverlaykit
      # Fluent UI System Icons から取り込んだアイコン。名前は元の名前に、線の REGULAR か、塗りの FILLED を付けたものである。
      module FluentIcons

    HEADER
  entries.each do |entry|
    io << "    " << entry.constant << " = Icon.new(" << entry.size << ".0, " << entry.data.inspect << ")\n"
  end
  io << "\n    # 取り込んだアイコンを、名前から引く。\n    ALL = {\n"
  entries.each do |entry|
    io << "      " << entry.constant.downcase.inspect << " => " << entry.constant << ",\n"
  end
  io << "    }\n  end\nend\n"
end
puts "#{entries.size} 個を #{output} に書いた"
