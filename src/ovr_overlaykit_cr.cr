# SteamVR のダッシュボードにタブを出すアプリのための、画面の部品集。
#
# 画面は CPU で描いた RGBA を IVROverlay へ渡す。ブラウザエンジンも GUI ツールキットも使わない。
# OpenVR と libcairo は実行時に読むので、使う側の実行ファイルに動的な依存は増えない。
#
# ここで読み込むのは、どの OS でも型検査が通るものと、その OS の描画先である。
# Linux では CairoCanvas と OpenVROverlay、Windows では GdiplusCanvas と D3D11Texture が加わる。
require "./ovr_overlaykit_cr/version"
require "./ovr_overlaykit_cr/outline"
require "./ovr_overlaykit_cr/canvas"
require "./ovr_overlaykit_cr/canvas/recording"
require "./ovr_overlaykit_cr/hit"
require "./ovr_overlaykit_cr/confirm"
require "./ovr_overlaykit_cr/long_press"
require "./ovr_overlaykit_cr/layout"
require "./ovr_overlaykit_cr/theme"
require "./ovr_overlaykit_cr/text"
require "./ovr_overlaykit_cr/widgets"
require "./ovr_overlaykit_cr/icon_frame"
require "./ovr_overlaykit_cr/icon"
require "./ovr_overlaykit_cr/icons/fluent"
require "./ovr_overlaykit_cr/designs/fluent"
require "./ovr_overlaykit_cr/settings/models"
require "./ovr_overlaykit_cr/settings/form"
require "./ovr_overlaykit_cr/overlay/openvr_ffi"
require "./ovr_overlaykit_cr/overlay/repository"
require "./ovr_overlaykit_cr/overlay/pointer"
require "./ovr_overlaykit_cr/overlay/dashboard_tab"
require "./ovr_overlaykit_cr/settings/scroll"
require "./ovr_overlaykit_cr/settings/page"
require "./ovr_overlaykit_cr/settings/column"
require "./ovr_overlaykit_cr/overlay/texture_uploader"
require "./ovr_overlaykit_cr/overlay/shared_openvr_overlay"
{% if flag?(:windows) %}
  require "./ovr_overlaykit_cr/canvas/gdiplus"
  require "./ovr_overlaykit_cr/overlay/d3d11_texture"
{% else %}
  require "./ovr_overlaykit_cr/canvas/cairo"
  require "./ovr_overlaykit_cr/overlay/openvr_overlay"
{% end %}
