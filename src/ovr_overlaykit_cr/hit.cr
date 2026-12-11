module OvrOverlaykit
  # 押せる場所。action は押されたときに行うことの名前である。
  #
  # 画面を描く側は、描くのと同時にこの一覧を作る。
  # 画面を進める側は、レーザーで押された位置をこの一覧と突き合わせ、action を読み分ける。
  # 押せる範囲は、見た目の部品より広く取ってよい。レーザーは手ぶれで狙いが外れやすい。
  record Hit, x : Float64, y : Float64, w : Float64, h : Float64, action : String do
    def contains?(px : Float64, py : Float64) : Bool
      px >= x && px < x + w && py >= y && py < y + h
    end

    # 位置を含む最初の場所を返す。重なっているときは、先に並べたほうを押したことになる。
    def self.find(hits : Enumerable(Hit), px : Float64, py : Float64) : Hit?
      hits.find(&.contains?(px, py))
    end
  end

  # action の綴りのうち、2 つのアプリが同じ形で使ってきたもの。
  #
  # 項目の名前に区切りの字（:）が入っていても読めるよう、向きは必ず末尾に置く。
  module Action
    # 設定の項目を変える。"set:<項目の名前>:<向き>" と綴り、向きは -1、0、1 のどれかである。
    SET_PREFIX = "set:"
    # タブを切り替える。"tab:<タブの名前>" と綴る。
    TAB_PREFIX = "tab:"

    def self.set(key : String, direction : Int32) : String
      "#{SET_PREFIX}#{key}:#{direction}"
    end

    def self.tab(name : String) : String
      "#{TAB_PREFIX}#{name}"
    end

    # "set:<項目の名前>:<向き>" を、項目の名前と向きに分ける。その形でなければ nil を返す。
    # 向きは -1 から 1 に丸める。
    def self.parse_set(action : String) : {String, Int32}?
      return nil unless action.starts_with?(SET_PREFIX)

      key, _, direction = action.lchop(SET_PREFIX).rpartition(':')
      value = direction.to_i?
      return nil if key.empty? || value.nil?

      {key, value.clamp(-1, 1)}
    end

    # "tab:<タブの名前>" からタブの名前を取り出す。その形でなければ nil を返す。
    def self.parse_tab(action : String) : String?
      return nil unless action.starts_with?(TAB_PREFIX)

      name = action.lchop(TAB_PREFIX)
      name.empty? ? nil : name
    end
  end
end
