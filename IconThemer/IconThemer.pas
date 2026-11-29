unit IconThemer;

{ Colourises a set of monochrome icons and loads them into a TImageList at
  several resolutions (e.g. 16 and 36 px).

  Masters may be SVG (rendered at the exact target size -> crisp) or PNG
  (loaded and resampled if needed).  Requires BGRABitmap and BGRASVG.

  The trick: a monochrome icon carries its shape in the ALPHA channel.
  To recolour it we keep the alpha (the anti-aliased coverage) and only
  replace the RGB with the requested colour.  No colour-key / masking is
  used, so smooth edges stay smooth. }

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Graphics, Controls, ImgList,
  BGRABitmap, BGRABitmapTypes, BGRASVG;

type
  { Pre-rendered monochrome masters: one bitmap per icon per size.
    Rendering the masters once and caching them keeps re-theming cheap. }
  TIconSet = class
  private
    FFiles: array of string;
    FSizes: array of Integer;
    FMasters: array of array of TBGRABitmap;
    function GetCount: Integer;
    function GetSizeCount: Integer;
    function GetSize(AIndex: Integer): Integer;
    function GetFile(AIndex: Integer): string;
  public
    { AFiles  : full paths to the master files (.svg or .png)
      ASizes  : target sizes, MUST be in ascending order (e.g. [16, 36]) }
    constructor Create(const AFiles: array of string; const ASizes: array of Integer);
    destructor Destroy; override;
    property Count: Integer read GetCount;
    property SizeCount: Integer read GetSizeCount;
    property Sizes[AIndex: Integer]: Integer read GetSize;
    property Files[AIndex: Integer]: string read GetFile;
    function Master(AIcon, ASizeIndex: Integer): TBGRABitmap;
  end;

{ Builds an icon set from every *.svg (preferred) or *.png file in AFolder,
  sorted by file name.  Returns nil if the folder holds no usable file. }
function IconSetFromFolder(const AFolder: string;
  const ASizes: array of Integer): TIconSet;

{ Repaints a monochrome master in AColor, preserving anti-aliased edges.
  Uses the alpha channel as coverage for transparent masters, or the
  darkness of the pixels for opaque (black-on-white) masters. }
function TintBitmap(ASource: TBGRABitmap; AColor: TColor): TBGRABitmap;

{ Renders an SVG file into a square transparent bitmap of ASize pixels. }
function RenderSvg(const AFile: string; ASize: Integer): TBGRABitmap;

{ Converts a BGRA bitmap to a PNG graphic.  TImageList reads the alpha
  channel from TPortableNetworkGraphic, so this is the clean bridge. }
function BgraToPng(ABitmap: TBGRABitmap): TPortableNetworkGraphic;

{ Clears AImages and reloads every icon of AIcons, tinted with AColor,
  at every resolution stored in AIcons. }
procedure ApplyTheme(AImages: TImageList; AIcons: TIconSet; AColor: TColor);

implementation

{ ---------- core colourising ---------- }

function TintBitmap(ASource: TBGRABitmap; AColor: TColor): TBGRABitmap;
var
  x, y, cov: Integer;
  src, dst: PBGRAPixel;
  tint: TBGRAPixel;
  hasAlpha: Boolean;
begin
  { Does the master actually use transparency?  Normal PNG/SVG UI icons do. }
  hasAlpha := False;
  for y := 0 to ASource.Height - 1 do
  begin
    src := ASource.ScanLine[y];
    for x := 0 to ASource.Width - 1 do
    begin
      if src^.Alpha < 250 then
      begin
        hasAlpha := True;
        Break;
      end;
      Inc(src);
    end;
    if hasAlpha then Break;
  end;

  tint := ColorToBGRA(ColorToRGB(AColor)); // opaque target colour (alpha = 255)

  Result := TBGRABitmap.Create(ASource.Width, ASource.Height);
  for y := 0 to ASource.Height - 1 do
  begin
    src := ASource.ScanLine[y];
    dst := Result.ScanLine[y];
    for x := 0 to ASource.Width - 1 do
    begin
      if hasAlpha then
        cov := src^.Alpha                       // coverage = transparency
      else
        { opaque master: treat darkness as coverage (black shape on white) }
        cov := 255 - ((src^.Red * 77 + src^.Green * 151 + src^.Blue * 28) shr 8);

      dst^ := BGRA(tint.Red, tint.Green, tint.Blue, cov);
      Inc(src);
      Inc(dst);
    end;
  end;
  Result.InvalidateBitmap;
end;

{ ---------- master loading ---------- }

function RenderSvg(const AFile: string; ASize: Integer): TBGRABitmap;
var
  svg: TBGRASVG;
begin
  svg := TBGRASVG.Create;
  try
    svg.LoadFromFile(AFile);
    Result := TBGRABitmap.Create(ASize, ASize); // transparent
    svg.StretchDraw(Result.Canvas2D, 0, 0, ASize, ASize);
  finally
    svg.Free;
  end;
end;

function LoadMaster(const AFile: string; ASize: Integer): TBGRABitmap;
var
  src: TBGRABitmap;
begin
  if SameText(ExtractFileExt(AFile), '.svg') then
    Exit(RenderSvg(AFile, ASize));

  { PNG master: load, resample only if the size differs. }
  src := TBGRABitmap.Create(AFile);
  try
    if (src.Width = ASize) and (src.Height = ASize) then
      Result := src
    else
      Result := src.Resample(ASize, ASize, rmFineResample) as TBGRABitmap;
  finally
    if Result <> src then
      src.Free;
  end;
end;

{ ---------- TImageList bridge ---------- }

function BgraToPng(ABitmap: TBGRABitmap): TPortableNetworkGraphic;
var
  ms: TMemoryStream;
begin
  Result := TPortableNetworkGraphic.Create;
  ms := TMemoryStream.Create;
  try
    ABitmap.SaveToStreamAsPng(ms);
    ms.Position := 0;
    Result.LoadFromStream(ms);
  finally
    ms.Free;
  end;
end;

{ ---------- TIconSet ---------- }

function TIconSet.GetCount: Integer;
begin
  Result := Length(FFiles);
end;

function TIconSet.GetSizeCount: Integer;
begin
  Result := Length(FSizes);
end;

function TIconSet.GetSize(AIndex: Integer): Integer;
begin
  Result := FSizes[AIndex];
end;

function TIconSet.GetFile(AIndex: Integer): string;
begin
  Result := FFiles[AIndex];
end;

constructor TIconSet.Create(const AFiles: array of string;
  const ASizes: array of Integer);
var
  i, s: Integer;
begin
  inherited Create;

  SetLength(FFiles, Length(AFiles));
  for i := 0 to High(AFiles) do
    FFiles[i] := AFiles[i];

  SetLength(FSizes, Length(ASizes));
  for s := 0 to High(ASizes) do
    FSizes[s] := ASizes[s];

  SetLength(FMasters, Length(FFiles), Length(FSizes));
  for i := 0 to High(FFiles) do
    for s := 0 to High(FSizes) do
      FMasters[i, s] := LoadMaster(FFiles[i], FSizes[s]);
end;

destructor TIconSet.Destroy;
var
  i, s: Integer;
begin
  for i := 0 to High(FMasters) do
    for s := 0 to High(FMasters[i]) do
      FMasters[i, s].Free;
  inherited Destroy;
end;

function TIconSet.Master(AIcon, ASizeIndex: Integer): TBGRABitmap;
begin
  Result := FMasters[AIcon, ASizeIndex];
end;

function IconSetFromFolder(const AFolder: string;
  const ASizes: array of Integer): TIconSet;
var
  sr: TSearchRec;
  list: TStringList;
  svgList, pngList: TStringList;
  i: Integer;
  names: array of string;
begin
  Result := nil;
  list := TStringList.Create;
  svgList := TStringList.Create;
  pngList := TStringList.Create;
  try
    if FindFirst(IncludeTrailingPathDelimiter(AFolder) + '*', faAnyFile, sr) = 0 then
    try
      repeat
        if (sr.Attr and faDirectory) = 0 then
        begin
          if SameText(ExtractFileExt(sr.Name), '.svg') then
            svgList.Add(sr.Name)
          else if SameText(ExtractFileExt(sr.Name), '.png') then
            pngList.Add(sr.Name);
        end;
      until FindNext(sr) <> 0;
    finally
      FindClose(sr);
    end;

    svgList.Sort;
    pngList.Sort;
    { Prefer SVG: it renders crisply at every size. }
    if svgList.Count > 0 then
      list.Assign(svgList)
    else
      list.Assign(pngList);

    if list.Count = 0 then Exit;

    SetLength(names, list.Count);
    for i := 0 to list.Count - 1 do
      names[i] := IncludeTrailingPathDelimiter(AFolder) + list[i];
    Result := TIconSet.Create(names, ASizes);
  finally
    pngList.Free;
    svgList.Free;
    list.Free;
  end;
end;

{ ---------- apply ---------- }

procedure ApplyTheme(AImages: TImageList; AIcons: TIconSet; AColor: TColor);
var
  i, s: Integer;
  sizes: array of Integer;
  pngs: array of TCustomBitmap;
  tinted: TBGRABitmap;
begin
  if (AImages = nil) or (AIcons = nil) then Exit;

  SetLength(sizes, AIcons.SizeCount);
  for s := 0 to AIcons.SizeCount - 1 do
    sizes[s] := AIcons.Sizes[s];

  AImages.BeginUpdate;
  try
    AImages.Clear;
    { sizes must be ascending; the default resolution is governed by
      AImages.Width / AImages.Height (set them beforehand if needed). }
    AImages.RegisterResolutions(sizes);

    for i := 0 to AIcons.Count - 1 do
    begin
      SetLength(pngs, AIcons.SizeCount);
      try
        for s := 0 to AIcons.SizeCount - 1 do
        begin
          tinted := TintBitmap(AIcons.Master(i, s), AColor);
          try
            pngs[s] := BgraToPng(tinted);
          finally
            tinted.Free;
          end;
        end;
        { pngs is sorted by ascending width, matching the resolutions }
        AImages.AddMultipleResolutions(pngs);
      finally
        for s := 0 to High(pngs) do
          pngs[s].Free;
      end;
    end;
  finally
    AImages.EndUpdate;
  end;
end;

end.
