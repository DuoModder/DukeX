# Copilot instructions: DukeX + 2026 Steam Controller

Goal: add support for the 2026 Steam Controller (Bluetooth LE, Triton, PID 0x1303) to this fork using the MIT-licensed **SteamControllerKit** vendored at `SteamControllerKit/` (copied unchanged from DuoModder/NX2Apple, branch `steam-controller`, commit 5eaec55).

## Rules
- Do **not** modify anything inside `SteamControllerKit/`. Keep `SteamControllerKit/LICENSE` and `SteamControllerKit/CREDITS.md` intact.
- Keep `publishExtendedGamepad = false`. Do not use the kit's virtual extended gamepad: it folds the D-pad into the left stick and cannot carry Menu, View, stick clicks or the Steam button. Use the `SteamGamepadBridge` / `addBridge` path and keep the default `inputOptions`.
- Mapping (positional, same as iCube / ARMSX2):
  - Face buttons by position: south (bottom) = A, east (right) = B, west (left) = X, north (top) = Y.
  - LB = White, RB = Black; LT/RT = analog triggers.
  - Left/right stick click = left/right thumb.
  - D-pad = D-pad, kept **separate** from the left stick.
  - Menu = Start; View = Back (Select).
  - Steam button (guide) opens the exit/pause overlay. QAM, rear grips, trackpads and gyro stay unmapped.
- Do not change existing controller paths for other pads (SDL gamepads, touch skin, GameController UI code) or the `desktop/` macOS app. Do not touch CI or release workflows.
- Credit the original authors (DukeX / MaftyManicEMU, xemu, SteamControllerKit, SDL and EmuPC as listed in CREDITS.md).
- Work stays in the DuoModder fork. Never push, open PRs or open issues on upstream repos.
