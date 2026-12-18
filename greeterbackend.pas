{ Backend abstraction: the 3D view talks only to TGreeterBackend.
  TLightDMBackend uses the real daemon; TMockBackend lets you develop the
  3D UI in a normal window without touching your login setup.
  (Mock password is "castle".) }
unit GreeterBackend;

{$mode objfpc}{$H+}

interface

uses
  SysUtils, LightDMApi;

type
  TUserInfo = record
    Name, DisplayName, ImagePath: string;
  end;

  TSessionInfo = record
    Key, Name: string;
  end;

  TPromptKind = (pkVisible, pkSecret);

  TPromptEvent = procedure(const Text: string; Kind: TPromptKind) of object;
  TMessageEvent = procedure(const Text: string; IsError: Boolean) of object;
  TAuthDoneEvent = procedure(Success: Boolean) of object;

  TGreeterBackend = class
  public
    Users: array of TUserInfo;
    Sessions: array of TSessionInfo;
    DefaultSessionKey: string;
    OnPrompt: TPromptEvent;
    OnMessage: TMessageEvent;
    OnAuthDone: TAuthDoneEvent;
    procedure BeginAuth(const UserName: string); virtual; abstract;
    procedure Respond(const Answer: string); virtual; abstract;
    procedure Cancel; virtual; abstract;
    function StartSession(const SessionKey: string): Boolean; virtual; abstract;
    { Call every frame; delivers pending events. }
    procedure Pump; virtual;
  end;

  TMockBackend = class(TGreeterBackend)
  private
    FPending, FOk: Boolean;
  public
    constructor Create;
    procedure BeginAuth(const UserName: string); override;
    procedure Respond(const Answer: string); override;
    procedure Cancel; override;
    function StartSession(const SessionKey: string): Boolean; override;
    procedure Pump; override;
  end;

  TLightDMBackend = class(TGreeterBackend)
  private
    FGreeter: Pointer;
    procedure LoadUsers;
    procedure LoadSessions;
  public
    constructor Create;
    destructor Destroy; override;
    procedure BeginAuth(const UserName: string); override;
    procedure Respond(const Answer: string); override;
    procedure Cancel; override;
    function StartSession(const SessionKey: string): Boolean; override;
    procedure Pump; override;
  end;

implementation

function S(P: PChar): string;
begin
  if P = nil then Result := '' else Result := string(P);
end;

function TakeError(var Err: PGError): string;
begin
  if Err = nil then
    Result := 'unknown error'
  else
  begin
    Result := S(Err^.message);
    g_error_free(Err);
    Err := nil;
  end;
end;

{ TGreeterBackend }

procedure TGreeterBackend.Pump;
begin
end;

{ TMockBackend }

constructor TMockBackend.Create;
const
  Names: array[0..3] of string = ('alice', 'bob', 'carol', 'dave');
var
  I: Integer;
begin
  inherited Create;
  SetLength(Users, Length(Names));
  for I := 0 to High(Names) do
  begin
    Users[I].Name := Names[I];
    Users[I].DisplayName := UpCase(Names[I][1]) + Copy(Names[I], 2, MaxInt);
    Users[I].ImagePath := '';
  end;
  SetLength(Sessions, 3);
  Sessions[0].Key := 'castle-3d'; Sessions[0].Name := 'Castle 3D Desktop';
  Sessions[1].Key := 'fluxbox';   Sessions[1].Name := 'Fluxbox';
  Sessions[2].Key := 'plasma';    Sessions[2].Name := 'KDE Plasma (X11)';
  DefaultSessionKey := 'castle-3d';
end;

procedure TMockBackend.BeginAuth(const UserName: string);
begin
  FPending := False;
  if Assigned(OnPrompt) then OnPrompt('Password:', pkSecret);
end;

procedure TMockBackend.Respond(const Answer: string);
begin
  FOk := Answer = 'castle';
  FPending := True; { reported from Pump, like the real async daemon }
end;

procedure TMockBackend.Cancel;
begin
  FPending := False;
end;

function TMockBackend.StartSession(const SessionKey: string): Boolean;
begin
  WriteLn(StdErr, 'MOCK: would start session ', SessionKey);
  Result := True;
end;

procedure TMockBackend.Pump;
begin
  if FPending then
  begin
    FPending := False;
    if Assigned(OnAuthDone) then OnAuthDone(FOk);
  end;
end;

{ LightDM signal callbacks (cdecl, called from the GLib main context) }

procedure CbShowPrompt(greeter: Pointer; text: PChar; kind: Integer;
  data: Pointer); cdecl;
var
  B: TLightDMBackend;
  K: TPromptKind;
begin
  B := TLightDMBackend(data);
  if kind = LIGHTDM_PROMPT_TYPE_SECRET then K := pkSecret else K := pkVisible;
  if Assigned(B.OnPrompt) then B.OnPrompt(S(text), K);
end;

procedure CbShowMessage(greeter: Pointer; text: PChar; kind: Integer;
  data: Pointer); cdecl;
var
  B: TLightDMBackend;
begin
  B := TLightDMBackend(data);
  if Assigned(B.OnMessage) then
    B.OnMessage(S(text), kind = LIGHTDM_MESSAGE_TYPE_ERROR);
end;

procedure CbAuthComplete(greeter: Pointer; data: Pointer); cdecl;
var
  B: TLightDMBackend;
begin
  B := TLightDMBackend(data);
  if Assigned(B.OnAuthDone) then
    B.OnAuthDone(lightdm_greeter_get_is_authenticated(greeter) <> 0);
end;

{ TLightDMBackend }

constructor TLightDMBackend.Create;
var
  Err: PGError;
begin
  inherited Create;
  FGreeter := lightdm_greeter_new;
  if FGreeter = nil then
    raise Exception.Create('lightdm_greeter_new failed');

  g_signal_connect_data(FGreeter, 'show-prompt', @CbShowPrompt, Self, nil, 0);
  g_signal_connect_data(FGreeter, 'show-message', @CbShowMessage, Self, nil, 0);
  g_signal_connect_data(FGreeter, 'authentication-complete',
    @CbAuthComplete, Self, nil, 0);

  Err := nil;
  if lightdm_greeter_connect_to_daemon_sync(FGreeter, @Err) = 0 then
    raise Exception.Create('Cannot connect to LightDM: ' + TakeError(Err));

  LoadUsers;
  LoadSessions;
  DefaultSessionKey := S(lightdm_greeter_get_default_session_hint(FGreeter));
end;

destructor TLightDMBackend.Destroy;
begin
  if FGreeter <> nil then g_object_unref(FGreeter);
  inherited;
end;

procedure TLightDMBackend.LoadUsers;
var
  L: PGList;
  N: Integer;
begin
  L := lightdm_user_list_get_users(lightdm_user_list_get_instance);
  N := 0;
  while L <> nil do
  begin
    SetLength(Users, N + 1);
    Users[N].Name := S(lightdm_user_get_name(L^.data));
    Users[N].DisplayName := S(lightdm_user_get_display_name(L^.data));
    Users[N].ImagePath := S(lightdm_user_get_image(L^.data));
    Inc(N);
    L := L^.next;
  end;
end;

procedure TLightDMBackend.LoadSessions;
var
  L: PGList;
  N: Integer;
begin
  L := lightdm_get_sessions;
  N := 0;
  while L <> nil do
  begin
    SetLength(Sessions, N + 1);
    Sessions[N].Key := S(lightdm_session_get_key(L^.data));
    Sessions[N].Name := S(lightdm_session_get_name(L^.data));
    Inc(N);
    L := L^.next;
  end;
end;

procedure TLightDMBackend.BeginAuth(const UserName: string);
var
  Err: PGError;
begin
  Err := nil;
  if lightdm_greeter_authenticate(FGreeter, PChar(UserName), @Err) = 0 then
    if Assigned(OnMessage) then OnMessage(TakeError(Err), True);
end;

procedure TLightDMBackend.Respond(const Answer: string);
var
  Err: PGError;
begin
  Err := nil;
  if lightdm_greeter_respond(FGreeter, PChar(Answer), @Err) = 0 then
    if Assigned(OnMessage) then OnMessage(TakeError(Err), True);
end;

procedure TLightDMBackend.Cancel;
var
  Err: PGError;
begin
  Err := nil;
  if lightdm_greeter_cancel_authentication(FGreeter, @Err) = 0 then
    TakeError(Err);
end;

function TLightDMBackend.StartSession(const SessionKey: string): Boolean;
var
  Err: PGError;
begin
  Err := nil;
  Result := lightdm_greeter_start_session_sync(FGreeter, PChar(SessionKey), @Err) <> 0;
  if not Result then
    if Assigned(OnMessage) then OnMessage(TakeError(Err), True);
end;

procedure TLightDMBackend.Pump;
begin
  { Signals only fire when the GLib main context runs; drain it each frame
    instead of running a separate GLib main loop. }
  while g_main_context_iteration(nil, 0) <> 0 do ;
end;

end.
