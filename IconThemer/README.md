# Monochrome icon theming — Lazarus / Free Pascal demo

A small, complete Lazarus project showing how to take a set of **monochrome
icons** (SVG or PNG masters) and load them into a single `TImageList` at
**two resolutions (16 and 36 px)**, tinted with any colour the user picks —
and applied to **every** icon consumer on the form: toolbar, list view, main
menu, popup menus and page-control tabs.

![preview](demo/preview.png)

*Top: ** Tint all icons** on, colour `clRed`. Bottom: the same form with the
option off, every icon plain monochrome black.*

## What it demonstrates

* One `TImageList` (`Width=36`, `Height=36`) serving **five** different
  consumers at two sizes:
  * `TToolBar` — 36 px (`ImagesWidth := 36`)
  * `TListView` — 36 px (`LargeImagesWidth := 36`)
  * `TMainMenu` — 16 px (`ImagesWidth := 16`)
  * `TPopupMenu` — 16 px (`ImagesWidth := 16`)
  * `TPageControl` tabs — 16 px (`ImagesWidth := 16`)
* A single user-facing option, **`ChkTintAll`**, that switches the whole UI
  between “everything tinted” and “everything plain black”. It works by
  keeping two parallel image lists (`MainImageList` tinted, `MonoImageList`
  black) and re-pointing all consumers at the chosen one.
* Re-tinting at runtime from cached masters (no SVG re-parsing, no disk I/O).
* Anti-aliased edges preserved exactly, because the colour is applied
  **through the alpha channel** rather than via a colour key / mask.

## Files

| File | Purpose |
|------|---------|
| `IconThemer.pas` | The reusable unit: `TIconSet`, `TintBitmap`, `RenderSvg`, `BgraToPng`, `ApplyTheme`, `IconSetFromFolder`. |
| `unit1.pas` / `unit1.lfm` | Demo form; builds toolbar, menus, tabs and list view at runtime, plus the `ChkTintAll` option and colour buttons. |
| `demo.lpr` / `demo.lpi` | Project files. Requires the `BGRABitmapPack` package. |
| `icons/*.svg` | 16 sample monochrome masters (24×24 viewBox, stroke based). |

## Requirements

* Lazarus 2.0 or newer (tested with 2.2.6 / FPC 3.2.2 and 4.8 / FPC 3.2.2)
* [BGRABitmap](https://github.com/bgrabitmap/bgrabitmap) package
  (`bgrabitmappack.lpk`) installed in the IDE — it provides `BGRABitmap`,
  `BGRABitmapTypes` and `BGRASVG`.

## Build and run

From the IDE: open `demo.lpi`, press F9.

From the command line:

```sh
lazbuild demo.lpi

./demo                  # red icons, everything tinted
./demo clNavy           # any LCL colour name or $00BBGGRR value
./demo clNavy mono      # all icons left plain black (option off)
./demo selftest         # headless regression test, prints PASS/FAIL and exits
```

If `lazbuild` cannot find `BGRABitmapPack`, build/register it once:

```sh
lazbuild /path/to/bgrabitmap/bgrabitmap/bgrabitmappack.lpk
```

## The form option

`ChkTintAll` — *“Tint all icons (toolbar, list, main menu, popup menus, tabs)”*
— is the single switch requested. `ApplyImagesToAll` is the only place that
knows which list each control should use:

```pascal
procedure TForm1.ApplyImagesToAll;
var
  il: TImageList;
begin
  if ChkTintAll.Checked then il := MainImageList
  else                        il := MonoImageList;

  FToolBar.Images      := il;  FToolBar.ImagesWidth      := 36;
  FList.LargeImages    := il;  FList.LargeImagesWidth    := 36;
  FMainMenu.Images     := il;  FMainMenu.ImagesWidth     := 16;
  FPopup.Images        := il;  FPopup.ImagesWidth        := 16;
  FTabs.Images         := il;  FTabs.ImagesWidth         := 16;
end;
```

Setting `Images` on a `TMenu` (and `TMainMenu`/`TPopupMenu` are menus) calls
`UpdateImages(true)` internally and registers a change link, so the menu
redraws immediately — no manual invalidation needed.
In my experience with this, the above is not completly true. It seems there are
some known cache issue still exists.
With `TMenu` the best way is still:
```
TMenu.Images := nil;
// change ImageList...
TMenu.Images := ImageList1;
```

Changing the colour in page control and toolbar will call `SetIconColor`, which
re-tints `MainImageList` from the cached masters; because the controls hold a
reference to that list, they repaint themselves.

The colour swatch (`ColorBtn`) and the row of preset `TColorButton`s all fire
`ColorBtnColorChanged` → `SetIconColor`, so any of them re-tints the set live.

## How it works

### 1. The shape lives in the alpha channel

A monochrome icon is a shape whose anti-aliased edges are *partially
transparent* pixels, not grey pixels. So tinting is:

```pascal
dst^ := BGRA(tint.Red, tint.Green, tint.Blue, src^.Alpha);
```

The alpha (coverage) is kept, only RGB is replaced. `TintBitmap` also
detects masters that are fully opaque and falls back to using *darkness* as
coverage, so black-on-white icons work too.

### 2. Render each master once per size

`TIconSet` renders every master at every requested size and caches the
result. SVG is rendered at the exact target size with `TBGRASVG.StretchDraw`,
which is why 16 px stays crisp instead of being a downscaled 36 px bitmap.

```pascal
FMaster := IconSetFromFolder('icons', [16, 36]);
```

`IconSetFromFolder` picks up all `*.svg` in a folder (falling back to `*.png`),
sorted by name — drop your 52 icons in and it just works.

### 3. Bridge to TImageList

`TImageList` stores 32-bit RGBA and reads transparency from the alpha
channel. The most portable bridge is a PNG graphic, which is also how the
official Lazarus high-DPI example feeds PNGs into an image list:

```pascal
AImages.RegisterResolutions([16, 36]);   // ascending order!
...
AImages.AddMultipleResolutions(pngs);    // one bitmap per size, ascending
```

`AddMultipleResolutions` matches each bitmap to the resolution of the same
width, so nothing is rescaled.

### 4. Re-theming

```pascal
ApplyTheme(MainImageList, FMaster, clRed);
```

Clears the list and re-adds every icon at every resolution from the cached
masters. For 52 icons × 2 sizes this is effectively instant, so it can be
called straight from a `TColorButton.OnColorChanged` handler.

## Adapting it to your project

```pascal
uses IconThemer;

private
  FMaster: TIconSet;

procedure TForm1.FormCreate(Sender: TObject);
begin
  FMaster := IconSetFromFolder('icons', [16, 36]);  // your 52 files
  MainImageList.Width := 36;      // default resolution
  MainImageList.Height := 36;
  ApplyTheme(MainImageList, FMaster, clBlack);
end;

procedure TForm1.ColorButtonColorChanged(Sender: TObject);
begin
  ApplyTheme(MainImageList, FMaster, ColorButton.ButtonColor);
end;
```

If you only need the “all black” fallback, you can skip the second image list
and simply call `ApplyTheme(MainImageList, FMaster, clBlack)` when the option
is off.

Notes:

* The sizes array **must be ascending**. `RegisterResolutions` expects that.
* Set `MainImageList.Width`/`Height` **before** `ApplyTheme` — changing them
  clears the list.
* The *default* resolution (used by controls that don't set `ImagesWidth`)
  is `Width`/`Height`; 16 px consumers must set `ImagesWidth := 16`.
* For dark themes, remember contrast: a red icon on a red toolbar vanishes.
  Pick the tint from the theme accent colour, or enforce a minimum
  luminance difference against the background.
* For a disabled look, tint toward the background grey and/or lower the
  alpha in `TintBitmap`.
