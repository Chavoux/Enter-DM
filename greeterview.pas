{ 3D greeter view: users are cards on a rotating ring; the selected user
  rotates to the front. Keys: Left/Right = user, Tab = session,
  Enter = log in, Esc = clear password.

  The password is kept in a plain string only until it is sent, then wiped.
  It is not stored in any UI widget; the screen shows asterisks only. }
unit GreeterView;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, Classes, Math,
  CastleWindow, CastleVectors, CastleColors, CastleKeysMouse,
  CastleUIControls, CastleControls, CastleViewport, CastleScene,
  CastleTransform, CastleRectangles,
  GreeterBackend;

type
  TGreeterView = class(TCastleView)
  private
    FBackend: TGreeterBackend;
    FLite: Boolean;
    FViewport: TCastleViewport;
    FRing: TCastleTransform;
    FCards: array of TCastleBox;
    FNameLabel, FPromptLabel, FDotsLabel, FStatusLabel,
      FSessionLabel, FHintLabel: TCastleLabel;
    FUserIdx, FSessionIdx: Integer;
    FAngle, FTargetAngle: Single;
    FPassword: string;
    FAwaitingInput, FBusy: Boolean;
    FElapsed: Single;
    FLiteChecked: Boolean;
    function MakeLabel(const Hpos: THorizontalPosition;
      const Vpos: TVerticalPosition; const Y: Single): TCastleLabel;
    procedure WipePassword;
    procedure SelectUser(NewIdx: Integer);
    procedure SelectSession(NewIdx: Integer);
    procedure RefreshLabels;
    procedure Submit;
    procedure HandlePrompt(const Text: string; Kind: TPromptKind);
    procedure HandleMessage(const Text: string; IsError: Boolean);
    procedure HandleAuthDone(Success: Boolean);
  public
    constructor Create(AOwner: TComponent; ABackend: TGreeterBackend;
      ALite: Boolean); reintroduce;
    procedure Start; override;
    procedure Stop; override;
    procedure Update(const SecondsPassed: Single;
      var HandleInput: Boolean); override;
    function Press(const Event: TInputPressRelease): Boolean; override;
  end;

implementation

const
  Palette: array[0..5] of TVector4 = (
    (X: 0.35; Y: 0.45; Z: 0.75; W: 1),
    (X: 0.75; Y: 0.40; Z: 0.40; W: 1),
    (X: 0.40; Y: 0.70; Z: 0.50; W: 1),
    (X: 0.80; Y: 0.65; Z: 0.30; W: 1),
    (X: 0.60; Y: 0.45; Z: 0.75; W: 1),
    (X: 0.35; Y: 0.65; Z: 0.70; W: 1));

constructor TGreeterView.Create(AOwner: TComponent; ABackend: TGreeterBackend;
  ALite: Boolean);
begin
  inherited Create(AOwner);
  FBackend := ABackend;
  FLite := ALite;
end;

function TGreeterView.MakeLabel(const Hpos: THorizontalPosition;
  const Vpos: TVerticalPosition; const Y: Single): TCastleLabel;
begin
  Result := TCastleLabel.Create(FreeAtStop);
  Result.Color := White;
  Result.Anchor(Hpos);
  Result.Anchor(Vpos, Y);
  InsertFront(Result);
end;

procedure TGreeterView.Start;
var
  I, N: Integer;
  R, A: Single;
  Card: TCastleBox;
  Light: TCastleDirectionalLight;
  Img: string;
begin
  inherited;
  N := Length(FBackend.Users);
  if N = 0 then
    raise Exception.Create('No users to show');

  FViewport := TCastleViewport.Create(FreeAtStop);
  FViewport.FullSize := True;
  FViewport.BackgroundColor := Vector4(0.05, 0.06, 0.10, 1);
  InsertFront(FViewport);

  { Ring radius grows with the number of users so cards never overlap. }
  R := Max(2.2, N * 1.6 / (2 * Pi));
  FViewport.Camera.SetView(
    Vector3(0, 0.4, R + 3.5), Vector3(0, -0.08, -1), Vector3(0, 1, 0));

  Light := TCastleDirectionalLight.Create(FreeAtStop);
  Light.Direction := Vector3(-0.3, -0.4, -1);
  FViewport.Items.Add(Light);

  FRing := TCastleTransform.Create(FreeAtStop);
  FViewport.Items.Add(FRing);

  SetLength(FCards, N);
  for I := 0 to N - 1 do
  begin
    A := 2 * Pi * I / N;
    Card := TCastleBox.Create(FreeAtStop);
    Card.Size := Vector3(1.2, 1.6, 0.06);
    Card.Translation := Vector3(R * Sin(A), 0, R * Cos(A));
    Card.Rotation := Vector4(0, 1, 0, A); { face outward }
    Card.Color := Palette[I mod Length(Palette)];
    Img := FBackend.Users[I].ImagePath;
    if (Img <> '') and FileExists(Img) then
      try
        Card.Texture := 'file://' + Img;
        Card.Color := White;
      except
        { unreadable avatar: keep the colored card }
      end;
    FRing.Add(Card);
    FCards[I] := Card;
  end;

  FNameLabel    := MakeLabel(hpMiddle, vpTop, -40);
  FNameLabel.FontSize := 36;
  FPromptLabel  := MakeLabel(hpMiddle, vpBottom, 150);
  FDotsLabel    := MakeLabel(hpMiddle, vpBottom, 110);
  FStatusLabel  := MakeLabel(hpMiddle, vpBottom, 70);
  FSessionLabel := MakeLabel(hpLeft, vpBottom, 40);
  FHintLabel    := MakeLabel(hpMiddle, vpBottom, 12);
  FHintLabel.Color := Vector4(0.6, 0.6, 0.7, 1);
  FHintLabel.Caption := 'Left/Right: user    Tab: session    Enter: log in';

  FBackend.OnPrompt := @HandlePrompt;
  FBackend.OnMessage := @HandleMessage;
  FBackend.OnAuthDone := @HandleAuthDone;

  FSessionIdx := 0;
  for I := 0 to High(FBackend.Sessions) do
    if FBackend.Sessions[I].Key = FBackend.DefaultSessionKey then
      FSessionIdx := I;

  FUserIdx := 0;
  SelectUser(0);
  FBackend.BeginAuth(FBackend.Users[0].Name);
end;

procedure TGreeterView.Stop;
begin
  WipePassword;
  inherited;
end;

procedure TGreeterView.WipePassword;
begin
  if FPassword <> '' then
  begin
    UniqueString(FPassword);
    FillChar(FPassword[1], Length(FPassword), 0);
  end;
  FPassword := '';
end;

procedure TGreeterView.SelectUser(NewIdx: Integer);
var
  N, Diff, I: Integer;
begin
  N := Length(FBackend.Users);
  NewIdx := ((NewIdx mod N) + N) mod N;
  Diff := ((NewIdx - FUserIdx) mod N + N) mod N;
  if Diff > N div 2 then Diff := Diff - N;
  FTargetAngle := FTargetAngle - Diff * 2 * Pi / N;
  FUserIdx := NewIdx;
  for I := 0 to N - 1 do
    if I = FUserIdx then
      FCards[I].Scale := Vector3(1.12, 1.12, 1.12)
    else
      FCards[I].Scale := Vector3(1, 1, 1);
  RefreshLabels;
end;

procedure TGreeterView.SelectSession(NewIdx: Integer);
var
  N: Integer;
begin
  N := Length(FBackend.Sessions);
  if N = 0 then Exit;
  FSessionIdx := ((NewIdx mod N) + N) mod N;
  RefreshLabels;
end;

procedure TGreeterView.RefreshLabels;
begin
  FNameLabel.Caption := FBackend.Users[FUserIdx].DisplayName;
  if Length(FBackend.Sessions) > 0 then
    FSessionLabel.Caption := 'Session: ' + FBackend.Sessions[FSessionIdx].Name
  else
    FSessionLabel.Caption := 'Session: (none found)';
  FDotsLabel.Caption := StringOfChar('*', Length(FPassword));
end;

procedure TGreeterView.Submit;
begin
  if not FAwaitingInput then Exit;
  FAwaitingInput := False;
  FBusy := True;
  FStatusLabel.Caption := '';
  FBackend.Respond(FPassword);
  WipePassword;
  RefreshLabels;
end;

procedure TGreeterView.HandlePrompt(const Text: string; Kind: TPromptKind);
begin
  FAwaitingInput := True;
  FBusy := False;
  FPromptLabel.Caption := Trim(Text);
end;

procedure TGreeterView.HandleMessage(const Text: string; IsError: Boolean);
begin
  FStatusLabel.Caption := Text;
  if IsError then
    FStatusLabel.Color := Vector4(1, 0.45, 0.45, 1)
  else
    FStatusLabel.Color := White;
end;

procedure TGreeterView.HandleAuthDone(Success: Boolean);
begin
  if Success then
  begin
    if Length(FBackend.Sessions) = 0 then
    begin
      HandleMessage('No session available', True);
      Exit;
    end;
    if FBackend.StartSession(FBackend.Sessions[FSessionIdx].Key) then
      Application.Terminate; { LightDM takes over from here }
  end
  else
  begin
    HandleMessage('Login failed. Try again.', True);
    WipePassword;
    RefreshLabels;
    FBusy := False;
    FBackend.BeginAuth(FBackend.Users[FUserIdx].Name);
  end;
end;

procedure TGreeterView.Update(const SecondsPassed: Single;
  var HandleInput: Boolean);
begin
  inherited;
  FBackend.Pump;

  { Fallback path: on weak GPUs (e.g. software Mesa) drop animation. }
  FElapsed := FElapsed + SecondsPassed;
  if (not FLiteChecked) and (FElapsed > 3) then
  begin
    FLiteChecked := True;
    if Container.Fps.RealFps < 20 then FLite := True;
  end;

  if FLite then
    FAngle := FTargetAngle
  else
    FAngle := FAngle + (FTargetAngle - FAngle) * Min(1, 8 * SecondsPassed);
  FRing.Rotation := Vector4(0, 1, 0, FAngle);
end;

function TGreeterView.Press(const Event: TInputPressRelease): Boolean;
var
  Ch: string;
begin
  Result := inherited;
  if Result or FBusy then Exit;

  if Event.IsKey(keyRight) then
  begin
    FBackend.Cancel; WipePassword; FAwaitingInput := False;
    SelectUser(FUserIdx + 1);
    FBackend.BeginAuth(FBackend.Users[FUserIdx].Name);
    Exit(True);
  end;
  if Event.IsKey(keyLeft) then
  begin
    FBackend.Cancel; WipePassword; FAwaitingInput := False;
    SelectUser(FUserIdx - 1);
    FBackend.BeginAuth(FBackend.Users[FUserIdx].Name);
    Exit(True);
  end;
  if Event.IsKey(keyTab) then
  begin
    SelectSession(FSessionIdx + 1);
    Exit(True);
  end;
  if Event.IsKey(keyEscape) then
  begin
    WipePassword; RefreshLabels;
    Exit(True);
  end;
  if Event.IsKey(keyEnter) then
  begin
    Submit;
    Exit(True);
  end;
  if Event.IsKey(keyBackSpace) then
  begin
    if FPassword <> '' then
    begin
      SetLength(FPassword, Length(FPassword) - 1);
      RefreshLabels;
    end;
    Exit(True);
  end;

  if (Event.EventType = itKey) and FAwaitingInput then
  begin
    Ch := Event.KeyString;
    if (Ch <> '') and (Ch[1] >= ' ') and (Ch[1] <> #127) then
    begin
      FPassword := FPassword + Ch;
      RefreshLabels;
      Exit(True);
    end;
  end;
end;

end.
