# Enter-DM
3D Login and Desktop Manager for Linux, written in Lazarus (Free Pascal)
<<<<<<< HEAD

# Enter-DM (LightDM + Castle Game Engine + Free Pascal)

Status: **compiled, but not tested yet** (written by Claude without a Pascal compiler
available). Expect small API-name fixes against your Castle Game Engine
version.

## Layout

```
enter_dm.lpr            program entry (--mock, --lite)
CastleEngineManifest.xml   build manifest
code/lightdmapi.pas        GLib/GObject/liblightdm-gobject bindings
code/greeterbackend.pas    backend interface + LightDM + Mock implementations
code/greeterview.pas       3D ring-of-users UI (Castle TCastleView)
install/enter-dm.desktop
install/50-enter-dm.conf
```

## 1. Develop with the mock backend (no LightDM needed)

```
castle-engine compile
./enter_dm --mock          # password: castle
```

Check first: unit/class names in `greeterview.pas` that may differ by CGE
version are `TCastleBox` (and its `Texture`/`Color`), `TCastleDirectionalLight`,
`Camera.SetView`, `BackgroundColor`, `Container.Fps.RealFps`, `FontSize`,
and `Event.KeyString`.

## 2. Runtime requirements on the target machine

```
liblightdm-gobject-1-0   (Debian/Ubuntu runtime package)
libgobject-2.0, libglib-2.0, OpenGL (Mesa llvmpipe works as the weak-hardware path)
```

## 3. Install

```
sudo cp enter_dm /usr/local/bin/enter-dm
sudo cp install/enter-dm.desktop /usr/share/xgreeters/
sudo cp install/50-enter-dm.conf /etc/lightdm/lightdm.conf.d/
```

## 4. Test before rebooting

```
sudo lightdm --test-mode --debug     # runs in a nested X server (needs Xephyr)
```

## 5. Rollback (do this plan BEFORE installing)

- Make sure you can reach a text console (Ctrl+Alt+F3) and log in there.
- To revert: `sudo rm /etc/lightdm/lightdm.conf.d/50-enter-dm.conf`
  and restart lightdm (`sudo systemctl restart lightdm` from the console).
- Keep your current greeter package installed.

## How login works

1. Greeter connects to the daemon, lists users and sessions.
2. Selecting a user calls `lightdm_greeter_authenticate(user)`.
3. The daemon answers with a `show-prompt` signal (password prompt).
4. Enter sends the typed password with `lightdm_greeter_respond`, then wipes it.
5. `authentication-complete` fires; on success the greeter calls
   `lightdm_greeter_start_session_sync(session_key)` and exits.
   Session keys come from `/usr/share/xsessions/*.desktop`, so your 3D
   desktop's session file appears automatically.

## Next steps (not done yet)

- Per-user avatar loading robustness (home dir permissions for the `lightdm` user)
- Guest and "other user" entry, shutdown/reboot via `lightdm_get_can_*`
- Background scene, keyboard layout switcher, on-screen clock
=======
>>>>>>> e5ffce9715b3e3343d6e9e3b62fb724a8e37dcb0
