unit Unit1;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ComCtrls,
  Menus, ImgList, ExtCtrls, ColorBox, LCLType, LCLIntf,
  IconThemer;

type

  { TForm1 }

  TForm1 = class(TForm)
    MainImageList: TImageList;   // tinted, 36 px default
    MonoImageList: TImageList;   // plain black, 36 px default
    TopPanel: TPanel;
    LblColor: TLabel;
    ColorBtn: TColorButton;
    ChkTintAll: TCheckBox;
    LblHint: TLabel;
    procedure FormCreate(Sender: TObject);
    procedure ColorBtnColorChanged(Sender: TObject);
    procedure ChkTintAllChange(Sender: TObject);
  private
    FMaster: TIconSet;
    FIconColor: TColor;
    FStatus: TStatusBar;
    FList: TListView;
    FToolBar: TToolBar;
    FTabs: TPageControl;
    FMainMenu: TMainMenu;
    FPopup: TPopupMenu;
    procedure BuildUI;
    procedure BuildPresets(AParent: TWinControl);
    procedure SetIconColor(AColor: TColor);
    { The form option: point every consumer at either the tinted list or
      the plain monochrome one. }
    procedure ApplyImagesToAll(isColor:boolean);
    function IconsFolder: string;
    procedure MenuClick(Sender: TObject);
    procedure ToolClick(Sender: TObject);
    procedure RunSelfTest;
  public
  end;

var
  Form1: TForm1;

implementation

{$R *.lfm}

const
  // The two resolutions your project uses.
  cSizes: array[0..1] of Integer = (16, 36);

{ ------------------------------------------------------------------ }

function HasOption(const AName: string): Boolean;
var
  i: Integer;
begin
  Result := False;
  for i := 1 to ParamCount do
    if SameText(ParamStr(i), AName) then
      Exit(True);
end;

function TForm1.IconsFolder: string;
begin
  Result := IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) + 'icons';
  if not DirectoryExists(Result) then
    Result := 'icons'; // running from the project folder
end;

procedure TForm1.FormCreate(Sender: TObject);
var
  i: Integer;
  startMono: Boolean;
begin
  FIconColor := clRed;
  startMono := False;
  { Command line, handy for testing/screenshots:
      ./demo                 red icons, everything tinted
      ./demo clNavy          any LCL colour name or $00BBGGRR
      ./demo clNavy mono     all icons left plain black
      ./demo selftest        headless regression test, exits with a report }
  for i := 1 to ParamCount do
    if SameText(ParamStr(i), 'mono') then
      startMono := True
    else if SameText(ParamStr(i), 'selftest') then
      // handled at the end of FormCreate, not a colour
    else if ParamStr(i) <> '' then
      try
        FIconColor := StringToColor(ParamStr(i));
      except
        // ignore anything that is not a colour name
      end;

  { Render every master once, at both sizes, and cache it. }
  FMaster := IconSetFromFolder(IconsFolder, cSizes);
  if FMaster = nil then
  begin
    MessageDlg('No icons found',
      'Put the .svg (or .png) masters into the "icons" folder next to the exe.',
      mtError, [mbOK], 0);
    Exit;
  end;

  { 36 is the default resolution (toolbar / list view),
    16 is the secondary one (menus, tabs). }
  MainImageList.Width := 36;
  MainImageList.Height := 36;
  MonoImageList.Width := 36;
  MonoImageList.Height := 36;

  BuildUI;
  BuildPresets(TopPanel);

  { The monochrome list is built once and never changes. }
  ApplyTheme(MonoImageList, FMaster, clBlack);

  SetIconColor(FIconColor);
  ColorBtn.ButtonColor := FIconColor;

  { Setting Checked fires OnChange -> ApplyImagesToAll. }
  ChkTintAll.Checked := not startMono;
  ApplyImagesToAll(ChkTintAll.Checked);

  { Headless regression test:  ./demo selftest  }
  if HasOption('selftest') then
  begin
    RunSelfTest;
    Halt(0);
  end;
end;

{ Builds the demo surface: toolbar, main menu, tab control and list view. }
procedure TForm1.BuildUI;
var
  i: Integer;
  btn: TToolButton;
  mi, sub: TMenuItem;
  ts: TTabSheet;
  lbl: TLabel;
begin
  { ---- toolbar: 36 px images ---- }
  FToolBar := TToolBar.Create(Self);
  FToolBar.Parent := Self;
  FToolBar.Align := alTop;
  FToolBar.Height := 66;
  FToolBar.Images := MainImageList;
  FToolBar.ImagesWidth := 36;
  FToolBar.ShowCaptions := True;
  FToolBar.ButtonWidth := 0;
  FToolBar.ButtonHeight:=0;
  FToolBar.AutoSize := True;

  for i := 0 to 5 do
  begin
    btn := TToolButton.Create(FToolBar);
    btn.Parent := FToolBar;
    btn.ImageIndex := i;
    btn.Caption := ChangeFileExt(ExtractFileName(FMaster.Files[i]), '');
    btn.ShowCaption := True;
    btn.AutoSize := True;
    btn.OnClick := @ToolClick;
  end;

  { ---- main menu: 16 px images ---- }
  FMainMenu := TMainMenu.Create(Self);
  FMainMenu.Images := MainImageList;
  FMainMenu.ImagesWidth := 16;

  mi := TMenuItem.Create(FMainMenu);
  mi.Caption := '&File';
  FMainMenu.Items.Add(mi);
  for i := 0 to 5 do
  begin
    sub := TMenuItem.Create(FMainMenu);
    sub.Caption := ChangeFileExt(ExtractFileName(FMaster.Files[i]), '');
    sub.ImageIndex := i;
    sub.OnClick := @MenuClick;
    mi.Add(sub);
  end;

  mi := TMenuItem.Create(FMainMenu);
  mi.Caption := '&Edit';
  FMainMenu.Items.Add(mi);
  for i := 6 to 11 do
  begin
    sub := TMenuItem.Create(FMainMenu);
    sub.Caption := ChangeFileExt(ExtractFileName(FMaster.Files[i]), '');
    sub.ImageIndex := i;
    sub.OnClick := @MenuClick;
    mi.Add(sub);
  end;

  { ---- page control: 16 px tab images ---- }
  FTabs := TPageControl.Create(Self);
  FTabs.Parent := Self;
  FTabs.Align := alBottom;
  FTabs.Height := 150;
  FTabs.Images := MainImageList;
  FTabs.ImagesWidth := 16;

  ts := FTabs.AddTabSheet;
  ts.Caption := 'Small (16 px)';
  ts.ImageIndex := 0;
  lbl := TLabel.Create(ts);
  lbl.Parent := ts;
  lbl.Left := 12;
  lbl.Top := 12;
  lbl.Caption := 'The same image list serves 16 px here and 36 px above.';

  ts := FTabs.AddTabSheet;
  ts.Caption := 'Settings (16 px)';
  ts.ImageIndex := 10;

  { ---- list view: 36 px large images ---- }
  FList := TListView.Create(Self);
  FList.Parent := Self;
  FList.Align := alClient;
  FList.ViewStyle := vsIcon;
  FList.LargeImages := MainImageList;
  FList.LargeImagesWidth := 36;
  for i := 0 to FMaster.Count - 1 do
    with FList.Items.Add do
    begin
      Caption := ChangeFileExt(ExtractFileName(FMaster.Files[i]), '');
      ImageIndex := i;
    end;

  { ---- right-click menu on the list, 16 px ---- }
  FPopup := TPopupMenu.Create(Self);
  FPopup.Images := MainImageList;
  FPopup.ImagesWidth := 16;
  for i := 12 to FMaster.Count - 1 do
  begin
    sub := TMenuItem.Create(FPopup);
    sub.Caption := ChangeFileExt(ExtractFileName(FMaster.Files[i]), '');
    sub.ImageIndex := i;
    sub.OnClick := @MenuClick;
    FPopup.Items.Add(sub);
  end;
  FList.PopupMenu := FPopup;

  { ---- status bar ---- }
  FStatus := TStatusBar.Create(Self);
  FStatus.Parent := Self;
  FStatus.SimplePanel := True;
end;

{ A row of preset colour buttons, created at runtime so the .lfm stays small. }
procedure TForm1.BuildPresets(AParent: TWinControl);
const
  cPresets: array[0..7] of TColor = (
    clBlack, clMaroon, clRed, clOlive, clGreen, clTeal, clNavy, clPurple);
var
  i: Integer;
  b: TColorButton;
begin
  for i := Low(cPresets) to High(cPresets) do
  begin
    b := TColorButton.Create(Self);
    b.Parent := AParent;
    b.Left := 52 + i * 38;
    b.Top := 32;
    b.Width := 34;
    b.Height := 30;
    b.ButtonColor := cPresets[i];
    b.Hint := ColorToString(cPresets[i]);
    b.ShowHint := True;
    b.OnColorChanged := @ColorBtnColorChanged;
  end;
end;

procedure TForm1.ColorBtnColorChanged(Sender: TObject);
begin
  if Sender is TColorButton then
    SetIconColor(TColorButton(Sender).ButtonColor);
end;

procedure TForm1.ChkTintAllChange(Sender: TObject);
begin
  ApplyImagesToAll(ChkTintAll.Checked);
  if ChkTintAll.Checked then
    FStatus.SimpleText := 'All icons tinted with ' + ColorToString(FIconColor)
  else
    FStatus.SimpleText := 'All icons plain monochrome (black)';
end;

{ The option: tint every icon in every control, or leave them all black.
  Both lists hold the same 52 icons at 16 and 36 px; only the colour differs,
  so switching is just a matter of re-pointing the consumers. }
procedure TForm1.ApplyImagesToAll(isColor:boolean);
var
  il: TImageList;
begin
  if isColor then
    il := MainImageList
  else
    il := MonoImageList;


  // 36 px consumers
  FToolBar.Images := il;
  FToolBar.ImagesWidth := 36;
  FList.LargeImages := il;
  FList.LargeImagesWidth := 36;

  // 16 px consumers
  FMainMenu.Images := il;
  FMainMenu.ImagesWidth := 16;
  FPopup.Images := il;
  FPopup.ImagesWidth := 16;
  FTabs.Images := il;
  FTabs.ImagesWidth := 16;
end;

procedure TForm1.SetIconColor(AColor: TColor);
begin
  FIconColor := AColor;
  { Re-tint from the cached masters: no SVG parsing, no disk I/O. }
  ApplyTheme(MainImageList, FMaster, FIconColor);
  ColorBtn.ButtonColor := FIconColor;
  LblColor.Caption := 'Icon colour: ' + ColorToString(FIconColor);
  FStatus.SimpleText := Format('%d icons x %d resolutions  |  colour %s  |  %s',
    [FMaster.Count, FMaster.SizeCount, ColorToString(FIconColor),
     BoolToStr(ChkTintAll.Checked, 'tinted', 'monochrome')]);
  { Already visible object will not be necessary updated.
    Invalidate is not available for all controls.
    The solution:
      - assign the black images - assign to nil will not necessary work
      - then the colorised images }
  ApplyImagesToAll(false);
  ApplyImagesToAll(ChkTintAll.Checked);
end;

procedure TForm1.MenuClick(Sender: TObject);
begin
  if Sender is TMenuItem then
    FStatus.SimpleText := 'Menu: ' + TMenuItem(Sender).Caption;
end;

procedure TForm1.ToolClick(Sender: TObject);
begin
  if Sender is TToolButton then
    FStatus.SimpleText := 'Toolbar: ' + TToolButton(Sender).Caption;
end;

{ Verifies, without any user interaction, that
   * both resolutions are populated in both image lists,
   * the tinted list really contains the requested colour at 16 and 36 px,
   * the monochrome list really is black,
   * the option re-points toolbar, list, menus, popup menus and tabs. }
procedure TForm1.RunSelfTest;
var
  failures: Integer;

  procedure Check(const AName: string; AOk: Boolean);
  begin
    if AOk then
      WriteLn('PASS  ', AName)
    else
    begin
      WriteLn('FAIL  ', AName);
      Inc(failures);
    end;
  end;

  { Pulls one image out of a resolution and counts reddish / dark pixels. }
  procedure CountPixels(AImages: TImageList; AWidth, AIndex: Integer;
    out ARed, ADark: Integer);
  var
    bmp: TBitmap;
    x, y: Integer;
    p: TColor;
    r, g, b: Byte;
  begin
    ARed := 0;
    ADark := 0;
    bmp := TBitmap.Create;
    try
      AImages.Resolution[AWidth].GetBitmap(AIndex, bmp);
      for y := 0 to bmp.Height - 1 do
        for x := 0 to bmp.Width - 1 do
        begin
          p := bmp.Canvas.Pixels[x, y];
          r := Red(p); g := Green(p); b := Blue(p);
          if (r > 120) and (g < 80) and (b < 80) then Inc(ARed);
          if (r < 40) and (g < 40) and (b < 40) then Inc(ADark);
        end;
    finally
      bmp.Free;
    end;
  end;

var
  red16, dark16, red36, dark36: Integer;
  monoRed16, monoDark16: Integer;
begin
  failures := 0;
  WriteLn('--- self test ---');

  Check('icon set loaded', (FMaster <> nil) and (FMaster.Count > 0));
  Check('two resolutions registered',
    (MainImageList.ResolutionCount >= 2) and (MonoImageList.ResolutionCount >= 2));
  Check('16 px resolution populated',
    MainImageList.Resolution[16].Count = FMaster.Count);
  Check('36 px resolution populated',
    MainImageList.Resolution[36].Count = FMaster.Count);

  CountPixels(MainImageList, 16, 0, red16, dark16);
  CountPixels(MainImageList, 36, 0, red36, dark36);
  CountPixels(MonoImageList, 16, 0, monoRed16, monoDark16);

  Check('tinted list is red at 16 px', red16 > 0);
  Check('tinted list is red at 36 px', red36 > 0);
  Check('monochrome list is black at 16 px',
    (monoRed16 = 0) and (monoDark16 > 0));

  { The option itself, in both directions. }
  ChkTintAll.Checked := True;
  Check('ON -> toolbar tinted', FToolBar.Images = MainImageList);
  Check('ON -> list view tinted', FList.LargeImages = MainImageList);
  Check('ON -> main menu tinted', FMainMenu.Images = MainImageList);
  Check('ON -> popup menu tinted', FPopup.Images = MainImageList);
  Check('ON -> page control tinted', FTabs.Images = MainImageList);

  ChkTintAll.Checked := False;
  Check('OFF -> toolbar monochrome', FToolBar.Images = MonoImageList);
  Check('OFF -> list view monochrome', FList.LargeImages = MonoImageList);
  Check('OFF -> main menu monochrome', FMainMenu.Images = MonoImageList);
  Check('OFF -> popup menu monochrome', FPopup.Images = MonoImageList);
  Check('OFF -> page control monochrome', FTabs.Images = MonoImageList);

  ChkTintAll.Checked := True;
  Check('back ON -> everything tinted again', FMainMenu.Images = MainImageList);

  if failures = 0 then
    WriteLn('--- ALL PASSED ---')
  else
    WriteLn('--- ', failures, ' FAILURE(S) ---');
  Flush(Output);
end;

end.
