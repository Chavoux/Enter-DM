{ CGE 3D Greeter for LightDM.

  Options:
    --mock   run in a normal window with a fake backend (password: castle)
    --lite   start in the low-cost rendering path (no animation) }
program cge_greeter;

{$mode objfpc}{$H+}

uses
  SysUtils, CastleWindow, CastleUIControls,
  GreeterBackend, GreeterView;

var
  Window: TCastleWindow;
  Backend: TGreeterBackend;
  Mock, Lite: Boolean;
  I: Integer;
begin
  Mock := False;
  Lite := False;
  for I := 1 to ParamCount do
  begin
    if ParamStr(I) = '--mock' then Mock := True;
    if ParamStr(I) = '--lite' then Lite := True;
  end;

  try
    if Mock then
      Backend := TMockBackend.Create
    else
      Backend := TLightDMBackend.Create;
  except
    on E: Exception do
    begin
      WriteLn(StdErr, 'cge-greeter: ', E.Message);
      Halt(1);
    end;
  end;

  Window := TCastleWindow.Create(Application);
  if Mock then
  begin
    Window.FullScreen := False;
    Window.Width := 1024;
    Window.Height := 640;
  end else
    Window.FullScreen := True;
  Window.Open;
  Window.Container.View := TGreeterView.Create(Application, Backend, Lite);
  Application.Run;
  Backend.Free;
end.
