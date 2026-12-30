<img src="https://raw.githubusercontent.com/limit7412/ovr_overlaykit_cr/master/site/assets/logo.svg" alt="ovr_overlaykit_cr logo" width="96" height="96">

# ovr_overlaykit_cr

[日本語](README.md) ・ [Website](https://limit7412.github.io/ovr_overlaykit_cr/en/)

A small UI kit for Crystal applications that show a tab in the SteamVR dashboard.

The screen is drawn on the CPU as RGBA pixels and handed to IVROverlay. No browser engine or GUI toolkit is involved.
OpenVR and libcairo are loaded at run time, so the library adds no dynamic dependencies to your executable.

It was created to hold the code that
[KxFrameControllerManager](https://github.com/limit7412/KxFrameControllerManager) and
[KxNotifyUtils](https://github.com/limit7412/KxNotifyUtils) each carried a copy of.

## Status

Early. The version is in the 0.1 series, and type and method names may change without notice.

The lower layers (drawing surfaces, the connection to SteamVR, input, theme values), widgets, tab lifecycle management, and layout are in place.
Settings screens come in two shapes: a full-screen page (tabs, paging, a footer with a save button) and a form in one column of the screen.
A guide, sample images, and the API reference are on the [website](https://limit7412.github.io/ovr_overlaykit_cr/en/).
The overall plan is tracked in [KxNotifyUtils issue 131](https://github.com/limit7412/KxNotifyUtils/issues/131) (Japanese).

## What is included

| Type | Role | OS |
|---|---|---|
| `Canvas`, `Color`, `Align` | Abstract drawing surface: fills, strokes, lines, arcs, text, and rectangular clipping. | Both |
| `CairoCanvas` | `Canvas` that loads libcairo with dlopen at run time. | Linux |
| `GdiplusCanvas` | `Canvas` backed by GDI+. Can render at a pixel scale. | Windows |
| `RecordingCanvas` | `Canvas` that only records calls, for specs of screen code. | Both |
| `OverlayRepository` | Abstract way to show a dashboard tab. | Both |
| `OpenVROverlay` | Loads libopenvr_api.so and initializes OpenVR itself. | Linux |
| `SharedOpenVROverlay` | Borrows an OpenVR connection the application already opened. | Both |
| `OverlayPointer`, `Input` | Laser pointer motion, scroll, keyboard, the close button, the tab becoming visible, and haptic feedback on the controller. | Both |
| `DashboardTab` | Tab lifecycle: reconnecting to SteamVR, cleaning up on quit, and recreating a tab that did not reach the Steam bar. | Both |
| `TextureUploader`, `D3D11Texture` | Hands the screen over as a texture, which avoids flicker on update. | Windows |
| `Hit`, `Action` | Clickable regions and the spelling of their actions. | Both |
| `Rect`, `Layout` | Splits a rectangle into rows, columns, or a grid from a list of fixed and flexible tracks. | Both |
| `Theme` | Colors, type sizes, spacing, and shapes in three tiers: base values, roles, components. | Both |
| `Text` | Fitting a string into a width, and wrapping. | Both |
| `Widgets`, `Tone` | How controls are drawn (buttons, toggles, steppers, tabs, panels) and the colors for status. Subclass to change shapes. | Both |
| `Setting`, `SettingsTab`, `SettingsBar` | Declarations of settings rows, tabs, and the footer bar. | Both |
| `SettingsPage` | A full-screen settings page: lays out tabs, splits rows into sheets, and puts buttons in the footer. Dimensions come from `Style`. | Both |
| `SettingsForm` | Holds settings values and builds rows. A subclass chooses between draft-then-save and save-on-every-press. | Both |
| `SettingsColumn` | Settings laid out in one column of the screen: equal-width tabs and rows for toggles, numbers, and choices. It returns the bottom of the last row so the app can draw its own panels below. Dimensions come from `Style`. | Both |
| `Confirm` | Two-press confirmation: lets an irreversible action through only when the same target is pressed twice within a timeout. | Both |
| `LongPress` | Long press: fires once the pointer has stayed down long enough, and cancels when the laser moves away or leaves. Reports progress too. | Both |
| `Scroller`, `Scrollable` | Scrolls an inner document with buttons, grab-and-drag, inertia, and the thumbstick. | Both |
| `IconFrame` | The frame of the tab icon. The application draws the glyph. | Both |
| `Outline` | A fillable outline made of lines and curves. Parses the `d` attribute of an SVG path; fill it with `Canvas#fill_outline`. | Both |
| `Icon`, `FluentIcons` | Single-color icons and the set imported from Fluent UI System Icons. Add more with `scripts/import_fluent_icons.cr`. | Both |
| `Fluent` | A sample of applying a design system other than the default: a theme (`Fluent.theme`) and widgets (`Fluent.widgets`) modeled on the Fluent 2 dark theme. | Both |

## Usage

Add it to `shard.yml`:

```yaml
dependencies:
  ovr_overlaykit_cr:
    github: limit7412/ovr_overlaykit_cr
    version: ~> 0.1.0
```

While the version is 0.x, breaking changes bump the second number.

See [examples/minimal.cr](examples/minimal.cr) for a tab with one button on Linux, and the [guide](https://limit7412.github.io/ovr_overlaykit_cr/en/guide.html) for a walkthrough.

If your application already initializes OpenVR (for controller input, for example), use `SharedOpenVROverlay` instead of `OpenVROverlay`.
A process can hold only one OpenVR connection.

## Requirements

- Crystal 1.19 or later. CI runs on 1.22.3.
- Linux: SteamVR (`libopenvr_api.so`), libcairo, and Noto Sans CJK for Japanese text. SteamOS on Steam Frame ships all of them.
- Windows: SteamVR. GDI+ and Direct3D 11 are part of Windows.

## Development

```sh
crystal tool format --check src spec scripts examples
crystal spec
crystal run scripts/preview.cr -- tmp/preview
```

Source comments and commit messages are written in Japanese.

`./scripts/build_site.sh _site` builds the website: the pages under `site/`, the sample images, and the API reference from `crystal docs`. Code shown on the pages is copied from `examples/` at build time. A workflow rebuilds it on every push to master and deploys it to GitHub Pages.

The version lives in `shard.yml`. When a pull request that bumps it lands on master, a workflow creates the `v<version>` tag and release. Tags are never pushed by hand.

## License

[MIT License](LICENSE). See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for the origin of transcribed declarations.
