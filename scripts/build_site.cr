# site/ のページを出力先へ写し、ページの中の snippet の指定を、リポジトリにあるコードで置き換える。
#
# ページに載せるコードを HTML へ手で写すと、ライブラリを変えたときに古いまま残る。
# CI が型検査する examples/ のファイルから写すことで、載っているコードが動くことを保つ。
#
# 使い方:
#   crystal run scripts/build_site.cr -- <出力先のディレクトリ>
#
# 見本の画像と API の一覧まで含めて組み立てるときは、scripts/build_site.sh を使う。
#
# ページには、次の形のコメントを 1 行で書く。
#
#   <!-- snippet: examples/minimal.cr -->
#   <!-- snippet: examples/guide.cr#描く -->
#
# 「#」の後ろを付けると、そのファイルの「# --- 名前 ---」の行から次の区切りの行までを写す。
# 付けなければ、先頭のコメントを除いた全体を写す。
# 指定したファイルや区切りが無ければ、失敗して終わる。
require "file_utils"
require "html"

SOURCE  = File.join(__DIR__, "..", "site")
ROOT    = File.join(__DIR__, "..")
MARKER  = /^[ \t]*<!-- snippet: (\S+?)(?:#(.+?))? -->[ \t]*$/m
DIVIDER = /^# --- (.+) ---$/

# 区切りの名前から、その区間の行を引けるようにする。
def sections(lines : Array(String)) : Hash(String, Array(String))
  result = {} of String => Array(String)
  current = nil
  lines.each do |line|
    if match = DIVIDER.match(line)
      current = result[match[1]] = [] of String
    else
      current.try(&.<<(line))
    end
  end
  result
end

# 先頭に続くコメントの行と、その後の空行を除く。
def without_header(lines : Array(String)) : Array(String)
  lines.skip_while(&.starts_with?("#")).skip_while(&.blank?)
end

def snippet(path : String, name : String?) : String
  file = File.join(ROOT, path)
  abort "snippet の指すファイルが無い: #{path}" unless File.file?(file)

  lines = File.read_lines(file)
  body =
    if name
      sections(lines)[name]? || abort "snippet の指す区切りが無い: #{path}##{name}"
    else
      without_header(lines)
    end
  text = body.join("\n").strip
  # リポジトリの中の例は src を相対パスで読む。使う側は shard の名前で読む。
  text = text.gsub(%(require "../src/ovr_overlaykit_cr"), %(require "ovr_overlaykit_cr"))
  %(<pre><code>#{HTML.escape(text)}</code></pre>)
end

output = ARGV.first? || abort "出力先のディレクトリを渡す"
FileUtils.mkdir_p(output)
FileUtils.cp_r(File.join(SOURCE, "."), output)

count = 0
Dir.glob(File.join(output, "**", "*.html")).each do |page|
  html = File.read(page).gsub(MARKER) do |_, match|
    count += 1
    snippet(match[1], match[2]?)
  end
  abort "置き換えられていない snippet の指定がある: #{page}" if html.includes?("<!-- snippet:")
  File.write(page, html)
end
puts "#{output} に書き出した（写したコードは #{count} か所）"
