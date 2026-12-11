require "./canvas"
require "./theme"

module OvrOverlaykit
  # ダッシュボードのタブに付けるアイコンの枠。
  #
  # SteamVR は、タブの一覧に各アプリの小さな画像を並べる。渡さなければ、タブは空の枠で出る。
  # 画像のファイルを配布物へ足さずに済むよう、画面と同じ Canvas で描く。
  #
  # ここが描くのは、角を透かした地だけである。中の印は、アプリがブロックの中で描く。
  # 地の色、余白、丸み、線の太さを揃えておくと、絵柄だけが違うアイコンが並び、同じ作者の道具だと分かる。
  #
  # プレリリースの版では、地と印の色を入れ替えられる。
  # 安定版と並べて入れているときに、どちらが動いているかをタブの一覧で見分けられる。
  module IconFrame
    # アイコンの一辺の画素の数。
    SIZE = 128

    # 以下は一辺に対する比である。
    #
    # 地の外側の余白と、角の丸み。
    INSET  = 0.06
    CORNER =  0.2
    # 印の線の太さ。
    STROKE = 0.08

    TRANSPARENT = Color.new(0.0, 0.0, 0.0, 0.0)

    # プレリリースの版の名前に付く印。X.Y.Z-testN のような版を見分ける。
    TEST_MARK = "-test"

    # その版のアイコンで、地と印の色を入れ替えるか。
    def self.inverted?(version : String, mark : String = TEST_MARK) : Bool
      version.includes?(mark)
    end

    # canvas の全体へ地を描き、印を描くブロックを呼ぶ。正方形の描画先を渡す。
    #
    # ブロックには、印の色、一辺の長さ、線の太さを渡す。
    # inverted なら、地と印の色を入れ替える。
    def self.render(canvas : Canvas, theme : Theme = Theme.default, inverted : Bool = false, & : Color, Float64, Float64 ->) : Nil
      panel = theme.roles.panel
      accent = theme.roles.accent
      background, glyph = inverted ? {accent, panel} : {panel, accent}
      size = canvas.width.to_f
      canvas.clear(TRANSPARENT)
      canvas.fill_rect(size * INSET, size * INSET, size * (1 - INSET * 2), size * (1 - INSET * 2), background, radius: size * CORNER)
      yield glyph, size, size * STROKE
    end
  end
end
