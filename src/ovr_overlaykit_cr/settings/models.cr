module OvrOverlaykit
  # 設定画面の 1 行を、どう見せて、どう操作させるか。
  enum SettingKind
    # チェック。行のどこを押しても入と切が替わる。
    Toggle
    # 数値。左右のボタンで減らし、増やす。値を押すとキーボードで打てる。
    Stepper
    # 選択。左右のボタンで前後の候補へ移る。
    Choice
    # 枠の見出し。押せない。
    Heading
    # 説明や状態を表す文。長ければ折り返す。押せない。
    Note
    # 文字を打つ欄。押すとキーボードが出る。
    Text
    # 「上書きするか」のチェックと、文字を打つ欄の組。
    Optional
    # ボタン。on が偽なら押せない。
    Button
    # 長い文を、枠の中で送って読む欄。枚の残りの高さを使う。
    Document
  end

  # 設定画面の 1 行。
  #
  # key は行の名前で、押されたときにそのまま action へ載る。
  # value は今の値を表す文字列で、言語を選んだあとのものである。
  # on は Toggle と Optional では入かどうか、Button では押せるかどうかを表す。
  # edit は、キーボードを出すときに最初から入れておく文字である。nil の行はキーボードを出さない。
  # multiline は、キーボードで改行を打てるようにするかを表す。
  record Setting, key : String, label : String, kind : SettingKind, value : String = "", on : Bool = false,
    edit : String? = nil, multiline : Bool = false

  # 設定画面の下に出す帯。保存などのボタンと、保存の結果や誤りの文を持つ。
  #
  # dirty は、保存していない変更があるかを表す。
  # ボタンのうち value が "primary" のものは、dirty の間だけ強調の色で塗る。
  record SettingsBar, message : String = "", dirty : Bool = false, buttons : Array(Setting) = [] of Setting

  # 設定画面のタブ 1 つ。
  record SettingsTab, key : String, label : String, settings : Array(Setting)
end
