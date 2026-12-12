# THIRD-PARTY NOTICES

ovr_overlaykit_cr は、次のソフトウェアの宣言を写したコード、アイコンの輪郭、設計の値を含む。
宣言を写したライブラリそのものは同梱せず、リンクもしない。どれも実行時に読む。
各ライセンスの全文は、それぞれのリポジトリに収録されているものを参照する。

このライブラリを使うアプリは、配布物の権利表記にこの内容を加える。

## OpenVR SDK

- ライセンス: BSD 3-Clause License
- https://github.com/ValveSoftware/openvr
- Copyright (c) 2015, Valve Corporation

`src/ovr_overlaykit_cr/overlay/openvr_ffi.cr` は、OpenVR のヘッダ（`openvr_capi.h`）に記述された関数テーブルの構造と定数を写している。
その部分について BSD 3-Clause License の表記を掲げる。

## Fluent UI System Icons

- ライセンス: MIT License
- https://github.com/microsoft/fluentui-system-icons
- Copyright (c) 2020 Microsoft Corporation

`src/ovr_overlaykit_cr/icons/fluent.cr` は、Fluent UI System Icons のアイコンの輪郭（SVG の path 要素の d 属性）を写している。
写したのは、その中の定数に名前のあるアイコンだけである。輪郭は変えていない。
その部分について、次の表記を掲げる。

```
MIT License

Copyright (c) 2020 Microsoft Corporation

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## Fluent UI（設計の値）

- ライセンス: MIT License
- https://github.com/microsoft/fluentui
- Copyright (c) Microsoft Corporation.

`src/ovr_overlaykit_cr/designs/fluent.cr` の `Tokens` は、Fluent UI の設計の値（packages/tokens、暗い配色）から、色、影の濃さ、角の丸みの値を写している。
写したのは、その中の定数に名前のある値だけである。部品を描くコードは写していない。
その部分について、次の表記を掲げる。

```
MIT License

Copyright (c) Microsoft Corporation.

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```

## cairo

- ライセンス: GNU Lesser General Public License 2.1 または Mozilla Public License 1.1（どちらかを選べる）
- https://www.cairographics.org/

`src/ovr_overlaykit_cr/canvas/cairo.cr` は、利用者の環境に入っている libcairo を実行時に dlopen して呼ぶ。
cairo のコードは含まない。呼ぶ関数の名前と引数の型だけを、自分で書いた宣言として持つ。

## Windows SDK（GDI+、Direct3D 11）

`src/ovr_overlaykit_cr/canvas/gdiplus.cr` と `src/ovr_overlaykit_cr/overlay/d3d11_texture.cr` は、
Windows が持つ gdiplus.dll と d3d11.dll を呼ぶ。Windows SDK のコードは含まない。
呼ぶ関数の名前、引数の型、仮想関数テーブルの番号だけを、自分で書いた宣言として持つ。
