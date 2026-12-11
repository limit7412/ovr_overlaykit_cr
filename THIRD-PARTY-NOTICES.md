# THIRD-PARTY NOTICES

ovr_overlaykit_cr は、次のソフトウェアの宣言を写したコードを含む。
ライブラリそのものは同梱せず、リンクもしない。どれも実行時に読む。
各ライセンスの全文は、それぞれのリポジトリに収録されているものを参照する。

このライブラリを使うアプリは、配布物の権利表記にこの内容を加える。

## OpenVR SDK

- ライセンス: BSD 3-Clause License
- https://github.com/ValveSoftware/openvr
- Copyright (c) 2015, Valve Corporation

`src/ovr_overlaykit_cr/overlay/openvr_ffi.cr` は、OpenVR のヘッダ（`openvr_capi.h`）に記述された関数テーブルの構造と定数を写している。
その部分について BSD 3-Clause License の表記を掲げる。

## cairo

- ライセンス: GNU Lesser General Public License 2.1 または Mozilla Public License 1.1（どちらかを選べる）
- https://www.cairographics.org/

`src/ovr_overlaykit_cr/canvas/cairo.cr` は、利用者の環境に入っている libcairo を実行時に dlopen して呼ぶ。
cairo のコードは含まない。呼ぶ関数の名前と引数の型だけを、自分で書いた宣言として持つ。

## Windows SDK（GDI+、Direct3D 11）

`src/ovr_overlaykit_cr/canvas/gdiplus.cr` と `src/ovr_overlaykit_cr/overlay/d3d11_texture.cr` は、
Windows が持つ gdiplus.dll と d3d11.dll を呼ぶ。Windows SDK のコードは含まない。
呼ぶ関数の名前、引数の型、仮想関数テーブルの番号だけを、自分で書いた宣言として持つ。
