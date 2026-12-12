require "./canvas"

module OvrOverlaykit
  # 見た目を決める値。色、文字の大きさ、余白、部品の形を 1 つにまとめる。
  #
  # 値は 3 段に分けて持つ。上の段は下の段だけを参照する。
  #
  # 1. 基本の値（Palette、Scale）: 色そのものと、寸法の段。意味は持たない。
  # 2. 役割（Roles、Type）: 地、枠、文字、強調、警告のように、どこに使う色と字かを表す。
  # 3. 部品（Components）: ボタンの角の丸みのように、部品ごとの値を表す。
  #
  # 画面を描くコードは、役割と部品の段だけを読む。
  # 別の配色を当てるときは、基本の値と、役割への割り当てを差し替える。
  #
  # 既定の値（Theme.default）は、このライブラリの元になった 2 つのアプリの画面が使ってきた値である。
  # 2 つのタブはダッシュボードで隣に並ぶので、既定を共通にして、同じ作者の道具だと分かるようにしている。
  record Theme, roles : Theme::Roles, type : Theme::Type, components : Theme::Components do
    # 基本の色。暗い地の上に、明るい字と 1 つの強調色を置く配色である。
    module Palette
      INK_900  = Color.hex(0x15171c)
      INK_800  = Color.hex(0x1f232b)
      INK_700  = Color.hex(0x2a2f39)
      INK_600  = Color.hex(0x333944)
      GRAY_400 = Color.hex(0x9aa3b2)
      GRAY_100 = Color.hex(0xe8eaee)
      BLUE     = Color.hex(0x5aa9ff)
      GREEN    = Color.hex(0x4cc38a)
      YELLOW   = Color.hex(0xe5b454)
      RED      = Color.hex(0xef6b6b)
      CRIMSON  = Color.hex(0xd9534f)
    end

    # 基本の寸法。余白と字の大きさは、この段から選ぶ。
    module Scale
      # 余白の段。
      SPACE = {4.0, 8.0, 12.0, 16.0, 24.0}
      # 字の大きさの段。小さいほうから並べる。
      FONT = {16.0, 20.0, 22.0, 26.0}
    end

    # 色の役割。
    record Roles,
      # 画面の地。
      background : Color = Palette::INK_900,
      # 情報をまとめる枠の地。
      panel : Color = Palette::INK_800,
      # 押せる部品の地。
      control : Color = Palette::INK_700,
      # 区切りの線と、押せない部品の縁。
      line : Color = Palette::INK_600,
      # 本文の字。
      text : Color = Palette::GRAY_100,
      # 補足の字と、良し悪しを付けない状態。
      muted : Color = Palette::GRAY_400,
      # 強調。選んでいるタブ、入になっている部品、押せる部品の縁に使う。
      accent : Color = Palette::BLUE,
      # 働いている。
      ok : Color = Palette::GREEN,
      # 働いているが、利用者が知っておくべきことがある。
      warn : Color = Palette::YELLOW,
      # 働いていない。
      ng : Color = Palette::RED,
      # 取り消せない操作。2 回押しの確認を待っている間の部品に使う。
      danger : Color = Palette::CRIMSON,
      # 強調して塗る部品（今押すべきボタン、選んでいるタブ）の地と、その上の字。
      # 省くと、地は accent、字は background になる。
      # 強調の色を線や記号には明るく、塗りには暗く使い分けるデザインシステムは、ここへ別の色を入れる。
      accent_ground : Color? = nil,
      accent_text : Color? = nil do
      # 強調して塗る部品の地。
      def filled_accent : Color
        accent_ground || accent
      end

      # 強調して塗る部品の上の字。
      def filled_accent_text : Color
        accent_text || background
      end
    end

    # 字の役割。値は字の大きさである。
    record Type,
      # 画面の題。
      title : Float64 = Scale::FONT[3],
      # 枠の見出し。
      heading : Float64 = Scale::FONT[2],
      # 本文。
      body : Float64 = Scale::FONT[1],
      # 補足。画面でいちばん小さい字である。
      small : Float64 = Scale::FONT[0]

    # 部品ごとの値。
    record Components,
      # 画面の端から内容までの余白。
      margin : Float64 = Scale::SPACE[4],
      # 情報をまとめる枠の角の丸み。
      panel_radius : Float64 = 14.0,
      # ボタンなど、押せる部品の角の丸みと、縁の線の太さ。
      control_radius : Float64 = 10.0,
      control_border : Float64 = 2.0,
      # タブの角の丸み。
      tab_radius : Float64 = 12.0,
      # 押せる部品の高さ。押せる範囲は、これより広く取ってよい。
      control_height : Float64 = 42.0,
      # 部品の縁から字までの余白。
      label_pad : Float64 = 8.0,
      # 値を動かすボタンの縁から記号までの余白。ボタンの幅が狭いので、文言の余白より詰める。
      arrow_pad : Float64 = 4.0,
      # 文字を打つ欄の縁の太さと、縁から字までの余白。縁は押せる部品より細くして、ボタンと見分ける。
      text_box_border : Float64 = 1.0,
      text_box_pad : Float64 = 10.0

    def self.default : Theme
      new(Roles.new, Type.new, Components.new)
    end

    # VR で守る寸法の下限。
    #
    # ダッシュボードはレーザーで押し、画面は数メートル先に浮かぶ。
    # 机の上の画面に合わせた寸法をそのまま使うと、字が読めず、部品を押しにくい。
    # 下限は、2 つのアプリの今の画面でいちばん小さい値から取った。実機で触って決め直す余地がある。
    module Limits
      # 字の最小の大きさ。
      MIN_TEXT_SIZE = 16.0
      # 押せる部品の最小の高さ。
      MIN_CONTROL_HEIGHT = 38.0
      # 字と地の明るさの比の下限。WCAG 2 の本文の基準（AA）と同じ値である。
      MIN_CONTRAST = 4.5
    end

    # 下限を下回っている点を、文の一覧で返す。空なら守れている。
    #
    # テーマを差し替えるアプリは、spec でこれが空であることを確かめる。
    def violations : Array(String)
      found = [] of String
      {"title" => type.title, "heading" => type.heading, "body" => type.body, "small" => type.small}.each do |name, size|
        found << "type.#{name} (#{size}) が #{Limits::MIN_TEXT_SIZE} より小さい" if size < Limits::MIN_TEXT_SIZE
      end
      if components.control_height < Limits::MIN_CONTROL_HEIGHT
        found << "components.control_height (#{components.control_height}) が #{Limits::MIN_CONTROL_HEIGHT} より小さい"
      end
      grounds = {"background" => roles.background, "panel" => roles.panel, "control" => roles.control}
      {"text" => roles.text, "muted" => roles.muted}.each do |name, color|
        grounds.each do |ground_name, ground|
          ratio = Theme.contrast(color, ground)
          next if ratio >= Limits::MIN_CONTRAST
          found << "roles.#{name} と roles.#{ground_name} の明るさの比 (#{ratio.round(2)}) が #{Limits::MIN_CONTRAST} より小さい"
        end
      end
      filled = Theme.contrast(roles.filled_accent_text, roles.filled_accent)
      if filled < Limits::MIN_CONTRAST
        found << "強調して塗る部品の字と地（roles.filled_accent_text と roles.filled_accent）の明るさの比 (#{filled.round(2)}) が #{Limits::MIN_CONTRAST} より小さい"
      end
      found
    end

    # 2 つの色の明るさの比（WCAG 2 のコントラスト比）。1 から 21 の値になる。透けぐあいは見ない。
    def self.contrast(a : Color, b : Color) : Float64
      lighter, darker = {luminance(a), luminance(b)}.minmax.reverse
      (lighter + 0.05) / (darker + 0.05)
    end

    # 色の相対輝度（WCAG 2）。
    def self.luminance(color : Color) : Float64
      r, g, b = {color.r, color.g, color.b}.map do |channel|
        channel <= 0.03928 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4
      end
      0.2126 * r + 0.7152 * g + 0.0722 * b
    end
  end
end
