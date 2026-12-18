{ Minimal bindings for the parts of GLib / GObject / liblightdm-gobject-1
  that a greeter needs. Library names use the runtime .so.0 files, so the
  -dev packages are not required on the target machine. }
unit LightDMApi;

{$mode objfpc}{$H+}

interface

uses
  ctypes;

const
  LibGLib    = 'libglib-2.0.so.0';
  LibGObject = 'libgobject-2.0.so.0';
  LibLightDM = 'liblightdm-gobject-1.so.0';

  LIGHTDM_PROMPT_TYPE_QUESTION = 0;
  LIGHTDM_PROMPT_TYPE_SECRET   = 1;

  LIGHTDM_MESSAGE_TYPE_INFO    = 0;
  LIGHTDM_MESSAGE_TYPE_ERROR   = 1;

type
  PGError = ^TGError;
  PPGError = ^PGError;
  TGError = record
    domain: cuint32;
    code: cint;
    message: PChar;
  end;

  PGList = ^TGList;
  TGList = record
    data: Pointer;
    next: PGList;
    prev: PGList;
  end;

{ GLib / GObject }
function g_signal_connect_data(instance: Pointer; detailed_signal: PChar;
  c_handler: Pointer; data: Pointer; destroy_data: Pointer;
  connect_flags: cint): culong; cdecl; external LibGObject;
procedure g_object_unref(obj: Pointer); cdecl; external LibGObject;
procedure g_error_free(error: PGError); cdecl; external LibGLib;
function g_main_context_iteration(context: Pointer;
  may_block: cint): cint; cdecl; external LibGLib;

{ LightDM greeter }
function lightdm_greeter_new: Pointer; cdecl; external LibLightDM;
function lightdm_greeter_connect_to_daemon_sync(greeter: Pointer;
  error: PPGError): cint; cdecl; external LibLightDM;
function lightdm_greeter_authenticate(greeter: Pointer; username: PChar;
  error: PPGError): cint; cdecl; external LibLightDM;
function lightdm_greeter_respond(greeter: Pointer; response: PChar;
  error: PPGError): cint; cdecl; external LibLightDM;
function lightdm_greeter_cancel_authentication(greeter: Pointer;
  error: PPGError): cint; cdecl; external LibLightDM;
function lightdm_greeter_get_is_authenticated(greeter: Pointer): cint; cdecl;
  external LibLightDM;
function lightdm_greeter_get_default_session_hint(greeter: Pointer): PChar; cdecl;
  external LibLightDM;
function lightdm_greeter_start_session_sync(greeter: Pointer; session: PChar;
  error: PPGError): cint; cdecl; external LibLightDM;

{ Users and sessions }
function lightdm_user_list_get_instance: Pointer; cdecl; external LibLightDM;
function lightdm_user_list_get_users(list: Pointer): PGList; cdecl;
  external LibLightDM;
function lightdm_user_get_name(user: Pointer): PChar; cdecl; external LibLightDM;
function lightdm_user_get_display_name(user: Pointer): PChar; cdecl;
  external LibLightDM;
function lightdm_user_get_image(user: Pointer): PChar; cdecl; external LibLightDM;
function lightdm_get_sessions: PGList; cdecl; external LibLightDM;
function lightdm_session_get_key(session: Pointer): PChar; cdecl;
  external LibLightDM;
function lightdm_session_get_name(session: Pointer): PChar; cdecl;
  external LibLightDM;

implementation

end.
