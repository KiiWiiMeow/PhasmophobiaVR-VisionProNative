# PhasmophobiaVR-VisionProNative — Developer & AI Agent Guide

## Start here

This repository is an experimental port that runs the Windows x64 version of **Phasmophobia** (`Phasmophobia.exe`, Unity 6 `6000.0.71f1` URP IL2CPP, D3D11 + OpenXR) natively and standalone on Apple Vision Pro (`xros`, bundle `<XROS_BUNDLE_PREFIX>.Phasmophobia`, display name `Phasmophobia`), built on the **VXRuntime** / **Skyrim-VR-Vision-Pro** platform. See [README.md](README.md) and [AVP-INSTALL.md](AVP-INSTALL.md) for setup and deployment steps.

Background reference docs from the underlying VXRuntime / Skyrim VR architecture live in [plans/2026-11-08-skyrim-vr-native-darwin-aot.md](plans/2026-11-08-skyrim-vr-native-darwin-aot.md), [research/2026-11-08-avp-play-xrizer.md](research/2026-11-08-avp-play-xrizer.md), `third_party/xrizer/README.md`, and `SOURCE.md`. Always verify actual source files, [tools/phasmo_aot.json](tools/phasmo_aot.json), and runtime behavior directly before relying on legacy docs.

> **CRITICAL CONTAINER RULE:**
> **NEVER pass `--remove-existing-content true` to `xcrun devicectl device copy to`.** It wipes the entire `Documents/` / `Documents/root/` app container (including the installed `Documents/root/Phasmophobia` game files, saves, and shader cache). Always copy individual files or subdirectories without `--remove-existing-content true`.

## Architecture and key files

- **Final target:** Standalone Apple Vision Pro execution configured via git-ignored `local/env.sh` (`XROS_TEAM_ID`, `XROS_BUNDLE_PREFIX`, `VXRT_DEVICE_ID`, `PHASMO_ASSET_ROOT`, `SKYRIM_ASSET_ROOT="$PHASMO_ASSET_ROOT"`). A Mac builds the AOT frameworks (`build/private/phasmo/aot-xros/game_fw`), compiles visionOS `.metallib` shaders (`build/private/phasmo/shadercache-xros/`), and installs `VXRuntimeHost.app` (`<XROS_BUNDLE_PREFIX>.Phasmophobia`).
- **CPU Recompilation & Split/Root Profiles:** Use `tools/skyrim_aot_pipeline.py --config tools/phasmo_aot.json --out <new-dir> --target xros --build`. [tools/phasmo_aot.json](tools/phasmo_aot.json) compiles `Phasmophobia.exe` plus 16 DLLs (`UnityPlayer.dll`, `GameAssembly.dll`, `baselib.dll`, `UnityOpenXR.dll`, `lib_burst_generated.dll`, `phonon.dll`, `audioplugin_phonon.dll`, `AudioIn.dll`, `VivoxNative.dll`, `vivoxsdk.dll`, `opus_egpv.dll`, `sqlite3.dll`, `libRecognissimo.dll`, `HandheldHelper.dll`, `LIV_Bridge.dll`, `viveport_api64.dll`) into 27 `VXA_*.framework` bundles. Keep `VXRuntime/build/xros-xrizer-fixture/game_fw` symlinked to the active `aot-xros*/game_fw` directory. `VXRuntime/tools/vxrt_aot.c` performs post-descent RVA/reloc root discovery (`M_RELOC`) and bidirectional jump-table recovery; pinned split/root address lists live in `tools/profiles/phasmo/`.
- **OpenXR Guest Bridge & Height / Reference Spaces (`VXRuntime/src/openxr_guest_bridge.m`, `third_party/klepton_openxr/src/core.c`, `VXRuntime/src/xrizer_xros_fixture.{h,m}`):**
  - Advertises `XR_KHR_D3D11_enable` (v11) and `XR_EXT_local_floor` (v1) and returns `2.0 × 2.0` from `GetReferenceSpaceBoundsRect(STAGE)`.
  - `xrizer_xros_fixture.m` calibrates the stage floor from the first tracked head (`VXRT_STAGE_EYE_HEIGHT`, `1.55 m`), recalibrates once if ARKit's floor origin settles from `< 0.35 m` to `> 0.65 m`, and exposes `vx_xros_fixture_head_origin()` and `vx_xros_fixture_latest_poses()`.
  - `openxr_guest_bridge.m` anchors `LOCAL` to the calibrated initial head pose (`eye.y ≈ 0`, matching OpenXR spec and preventing `XROrigin.m_CameraYOffset` double-counting), aligns `LOCAL_FLOOR` horizontally with `LOCAL`/`STAGE`, and resolves out-of-frame `oxr_LocateSpace` calls (when Klepton has no active frame ticket during scene loads) from the fixture's latest valid poses so `UnityOpenXR` `SetAppSpace` never rejects `LOCAL_FLOOR`.
  - Keep Klepton's own extension list and unit tests passing (`./third_party/klepton_openxr/build-test.sh`).
- **PSVR2 Sense Controllers (`VXRuntime/xros/app/Sources/VXNativeXRTracking.swift`, `VXRuntime/src/xrizer_xros_controllers.{h,c}`, `third_party/klepton_openxr/src/core.c`):**
  - `VXNativeXRTracking.swift` retains last known controller poses (`lastPoses`) across transient tracking dropouts.
  - `core.c` binds both `input/thumbstick/x|y` and `input/trackpad/x|y` so continuous smooth turning works cleanly; `oxr_SyncActions` deduplicates active action sets.
- **D3D11.1 → Metal Renderer & DXBC Translator (`VXRuntime/src/d3d11*.m`, `VXRuntime/src/dxbc.c`, `VXRuntime/src/dxgi.m`, `VXRuntime/src/shader_cache.m`):**
  - `dxbc.c` checks source/destination register-component aliasing (`operand_reads_mask`) for multi-write instructions (`bitfield` `ibfe`/`ubfe`/`bfi`, `OP_SINCOS`, `OP_IMUL`/`OP_UMUL`, `OP_UDIV`) and snapshots into temporaries before writing back. This is required for Unity URP Forward+ `_ZBinBuffer` bitfield extraction (`ibfe rN.xz, ..., rN.xxxx`).
  - `d3d11_draw.m` converts D3D11 integer `DepthBias` as `(float)(int32_t)r[3]`.
  - Shader cache keys (`shader_cache.m`) hash the translated MSL text plus compile flags with FNV-1a; any change to `dxbc.c` MSL output requires rebuilding/re-collecting the affected `.metallib` entries in `XROS_SHADER_SET` to avoid runtime compile stutters.
- **Launch Configuration & Branding (`VXRuntime/xros/app/Sources/main.m`, `VXLoading.swift`, `AppIcon.solidimagestack`):**
  - `phasmo_start()` launches `Phasmophobia.exe` with `-force-d3d11 --enable-vr -logFile <Documents>/Player.log`, `VXRT_OPENXR=1`, `VXRT_STEAM_STUB=1`, `VXRT_NO_WINE=1`, `VXRT_OVERSCAN=0.08`, `VXRT_RENDER_SCALE=0.56`, `VXRT_SHARPEN=0.25`, `VXRT_REPROJ_FILTER=bilinear`, `VXRT_MSAA_MAX=1`, `VXRT_MAX_ANISOTROPY=4`, `VXRT_GPU_BUDGET_MB=3072`, and `VXRT_STAGE_EYE_HEIGHT=1.55`.
  - `VXLoading.swift` reads `CFBundleDisplayName` dynamically; `VXRuntime/xros/app/Icon/Assets.xcassets/AppIcon.solidimagestack` holds the 3-layer visionOS icon.
- **Provenance & Licensing:** Built on [gseddon/Skyrim-VR-Vision-Pro](https://github.com/gseddon/Skyrim-VR-Vision-Pro) and [Ag3497120/VeRantyx](https://github.com/Ag3497120/VeRantyx). GPL/LGPL reuse (including `xrizer` and Klepton/AVP Play adaptations) is authorized while preserving source/license notices and `THIRD_PARTY_NOTICES.md`. Keep Wine (`LGPL-2.1-or-later`) and FFmpeg (`LGPL-2.1-or-later`, no GPL parts) strictly scoped to their existing files and documented notices. Never copy ReactOS code, never fake ownership, and never commit personal Apple IDs/UDIDs/paths or `build/private/` game/AOT/shader artifacts.

## How to work

- Keep `VXRuntime/` changes clean, bounded, and tested. No JIT, debugger-assisted execution, or runtime CPU code generation on visionOS.
- Native C/Objective-C callbacks exposed to Windows x86-64 guest code must use `WINAPI` (`__attribute__((ms_abi))`) and verified ABI/vtable layouts (`openxr_guest_bridge.m`, `ID3D11DeviceContext1`, WinRT/COM and Steamworks stubs).
- After building `VXRuntimeHost.app`, always verify `Info.plist` (`CFBundleIdentifier`, `CFBundleDisplayName`, `VXDefaultLaunch`, `VXStartWindow`), confirm `Frameworks/` contains all `27` `VXA_*.framework` directories, and confirm `bundle/shadercache/` contains the expected `.metallib` set.
- Never commit `local/`, `build/`, `VXRuntime/build/`, `*.p[0-9]*.s`, or personal identifiers/paths.

## Verification and reporting

Run the non-interactive runtime, OpenXR, and agent-sync checks relevant to your changes:

```sh
./third_party/klepton_openxr/build-test.sh
XROS_PROBE_SDK=xros ./VXRuntime/tests/test_xrizer_xros_static_link.sh
make -C VXRuntime build/vxrt build/d3d11.exe build/draw.exe
./VXRuntime/build/vxrt ./VXRuntime/build/d3d11.exe
./VXRuntime/build/vxrt ./VXRuntime/build/draw.exe
make -C VXRuntime xros-settings-check xros-prune-check native-vr-unit-check
make -C VXRuntime xros-app XROS_CODE_SIGNING=NO
python3 tools/vxrt_agents.py check
```

For signed device builds (`VXRuntimeHost.app` for `<XROS_BUNDLE_PREFIX>.Phasmophobia`), source `local/env.sh` and run:

```sh
make -C VXRuntime xros-app \
  XROS_SDK=xros \
  XROS_XRIZER_GAME=1 \
  XROS_START_WINDOW=0 \
  XROS_FIXTURE_BUNDLE_ID="${XROS_BUNDLE_PREFIX}.Phasmophobia" \
  XROS_DISPLAY_NAME="Phasmophobia" \
  XROS_DEFAULT_LAUNCH="-game phasmo -xrizer -immersive" \
  XROS_SHADER_SET="$PWD/build/private/phasmo/shadercache-xros"
```

Always distinguish static checks, unit tests, simulator probes, and physical headset verification in your reporting, and report only directly observed commands, file paths, symbols, and outputs.

`AGENTS.md` is the instruction source. After editing it, run `python3 tools/vxrt_agents.py sync` and `python3 tools/vxrt_agents.py check`; do not hand-edit generated agent rules.
