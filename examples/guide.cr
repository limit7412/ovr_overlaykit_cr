# 使い方の案内（site/guide.html）に載せるコード。
#
#   crystal run examples/guide.cr
#
# SteamVR も libcairo も要らない。描いた内容を記録するだけの RecordingCanvas へ描く。
# 案内のページは、scripts/build_site.cr が「# --- 名前 ---」の区切りごとにここから写して作る。
# 区切りの名前を変えたら、site の HTML にある snippet の指定も同じに直す。
require "../src/ovr_overlaykit_cr"

# --- 準備 ---
alias Kit = OvrOverlaykit

theme = Kit::Theme.default
widgets = Kit::Widgets.new(theme)
canvas = Kit::RecordingCanvas.new(1024, 640)
hits = [] of Kit::Hit

# --- 描く ---
canvas.clear(theme.roles.background)
canvas.text(24.0, 44.0, "設定", theme.type.title, theme.roles.text, bold: true)
canvas.fill_rect(24.0, 80.0, 400.0, 120.0, theme.roles.panel, radius: theme.components.panel_radius)
canvas.clip(24.0, 80.0, 400.0, 120.0) do
  canvas.text(40.0, 110.0, "枠からはみ出した分は描かれない", theme.type.body, theme.roles.muted)
end

# --- 配置 ---
screen = Kit::Rect.new(0.0, 0.0, 1024.0, 640.0).inset(theme.components.margin)
body = screen.drop_top(56.0)
left, right = Kit::Layout.row(body, [Kit::Layout.fixed(380.0), Kit::Layout.flex], gap: 20.0)
widgets.panel(canvas, *left.xywh)

# --- 部品と、押せる場所 ---
rows = Kit::Layout.rows(right, 3, widgets.control_height, gap: 12.0)
save = rows[0].place(240.0, widgets.control_height, Kit::Align::Left)
widgets.button(canvas, *save.xywh, "保存", primary: true)
hits << save.hit("save")

sound = rows[1].place(104.0, widgets.control_height, Kit::Align::Right)
widgets.toggle(canvas, *sound.xywh, true, "入")
hits << sound.hit(Kit::Action.set("sound", 0))

# --- 押された場所を読む ---
if hit = Kit::Hit.find(hits, save.center_x, save.center_y)
  if set = Kit::Action.parse_set(hit.action)
    key, direction = set
    puts "#{key} を #{direction} だけ動かす"
  else
    puts hit.action
  end
end

# --- 片側の列に置く設定 ---
column = Kit::SettingsColumn.new(widgets, theme, toggle_label: ->(on : Bool) { on ? "入" : "切" })
tabs = [
  Kit::SettingsTab.new("general", "全般", [
    Kit::Setting.new("relay", "通知を中継する", Kit::SettingKind::Toggle, on: true),
    Kit::Setting.new("seconds", "表示する秒数", Kit::SettingKind::Stepper, value: "5 秒"),
    Kit::Setting.new("language", "言語", Kit::SettingKind::Choice, value: "日本語"),
  ]),
  Kit::SettingsTab.new("update", "更新", [] of Kit::Setting),
]
bottom = column.render(canvas, hits, tabs, "general")
# 行の下端（bottom）から下は、アプリが自分の枠を描く。
widgets.panel(canvas, column.style.area.x, bottom + 12.0, column.style.area.w, 120.0)

# --- 2 回押しの確認 ---
confirm = Kit::Confirm.new(4.seconds)
now = Time.instant
confirm.press("quit", now) # => false。確認待ちになる
widgets.danger_button(canvas, 24.0, 560.0, 380.0, 52.0, "もう一度押すと終了する", armed: confirm.armed?("quit"))
confirm.press("quit", now + 1.second) # => true。ここで終了する
confirm.expire(now + 10.seconds)      # 主ループの拍ごとに呼ぶ

# --- 長押し ---
long_press = Kit::LongPress.new(600.milliseconds)
long_press.press("reset", 100.0, 100.0, now) # レーザーの Press で呼ぶ
long_press.move(104.0, 102.0)                # Move で呼ぶ。大きく動くと取り消す
if target = long_press.tick(now + 1.second)  # 拍ごとに呼ぶ。通った拍に 1 回だけ返る
  puts "#{target} を長押しした"
end
long_press.release # => true なら、この離した動きは普通の押下として扱わない

# --- アイコン ---
Kit::FluentIcons::ALERT_FILLED.draw(canvas, 24.0, 24.0, 32.0, theme.roles.accent)
check = Kit::Icon.new(24.0, "M4 12L10 18L20 6L18 4L10 14L6 10Z")
check.draw_centered(canvas, 512.0, 320.0, 48.0, theme.roles.ok)

# --- 見た目を変える ---
roles = Kit::Theme::Roles.new(accent: Kit::Color.hex(0xff8a3d))
orange = theme.copy_with(roles: roles)
puts orange.violations.empty? ? "VR で守る寸法の下限を守れている" : orange.violations.join("\n")

# --- 別のデザインシステムを当てる ---
fluent = Kit::Fluent.widgets
canvas.clear(fluent.theme.roles.background)
fluent.button(canvas, 24.0, 96.0, 240.0, 42.0, "保存", primary: true)
# 設定画面は、渡した部品と、その部品のテーマで描く。
Kit::SettingsPage.new(fluent).render(canvas, [] of Kit::Hit, tabs)

# --- 自分のデザインシステムを作る ---
# 形の違う部品だけを書き換える。ここでは、枠を塗らずに線で囲む。
class OutlineWidgets < Kit::Widgets
  def panel(canvas : Kit::Canvas, x : Float64, y : Float64, width : Float64, height : Float64) : Nil
    canvas.stroke_rect(x, y, width, height, @theme.roles.line, radius: @theme.components.panel_radius)
  end
end

# 値はテーマへ入れる。ここでは、角を丸めない。
square = theme.copy_with(components: Kit::Theme::Components.new(panel_radius: 0.0, control_radius: 0.0, tab_radius: 0.0))
own = OutlineWidgets.new(square)
own.panel(canvas, 24.0, 160.0, 400.0, 120.0)
Kit::SettingsColumn.new(own).render(canvas, [] of Kit::Hit, tabs, "general")

# --- spec で確かめる ---
puts canvas.texts.includes?("保存")
puts hits.map(&.action).join(" ")
