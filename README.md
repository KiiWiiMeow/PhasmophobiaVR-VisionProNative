# Phasmophobia VR on Apple Vision Pro

This is an experimental port that runs the Windows PC version of **Phasmophobia** directly on an Apple Vision Pro. Nothing is streamed from a gaming PC, and no Mac has to stay connected while you play. A Mac does the one-time preparation and installs the app. After that, the headset runs the game by itself.

You need your own copy of Phasmophobia. This repository holds only the tools and runtime that do the conversion. It contains no game files, and it can't be used to play without owning the game.

## Does it work?

**Yes, as an experimental native port.** The main menu, height calibration, singleplayer lobby, investigation truck, ghost hunts, head tracking, sound, saves, and PlayStation VR2 Sense controllers all run directly on the headset.

- **It feels smooth.** A compositor redraws the view at the headset's refresh rate from your latest head position (`VXRT_OVERSCAN=0.08`), while the game renders at 56% scale (`VXRT_RENDER_SCALE=0.56`) and Apple's **MetalFX** upscales it. Pre-compiled Metal shader caches avoid mid-game shader-compile hitches, and capping the reported GPU memory budget (`VXRT_GPU_BUDGET_MB=3072`) keeps Unity's texture streaming within visionOS memory limits.
- **URP Forward+ lighting and tracking work.** The OpenXR guest bridge supports `XR_EXT_local_floor` and resolves out-of-frame space queries across scene loads so your floor height stays consistent from menus into the lobby and truck. Multi-component DXBC bitfield and trig aliasing fixes resolve URP Forward+ `_ZBinBuffer` lighting stripes.
- **Connect your controllers first.** Make sure both PlayStation VR2 Sense controllers are turned on and paired to the Vision Pro *before* launching **Phasmophobia**.

It's an experimental port built on a Skyrim VR / VXRuntime fork, so expect rough edges (for example, encountering new areas or graphics presets on a fresh build without a pre-populated shader cache can cause one-time shader compile pauses until cached, and singleplayer has been tested much more than online multiplayer).

## How it works

Phasmophobia is a Windows program (`Phasmophobia.exe`, Unity 6 IL2CPP). It's built for x86-64 Intel/AMD processors, draws with Microsoft's Direct3D 11, and talks to VR headsets through OpenXR. Apple Vision Pro has an Apple silicon chip, Metal graphics, and visionOS's CompositorServices / ARKit APIs. Four layers bridge the two worlds:

1. **Recompiling the game ahead of time (`vxrt-aot`).** visionOS doesn't allow apps to generate or JIT-compile machine code while running, so `Phasmophobia.exe` and its 16 companion DLLs (`UnityPlayer.dll`, `GameAssembly.dll`, `baselib.dll`, `UnityOpenXR.dll`, `lib_burst_generated.dll`, `phonon.dll`, Vivox, etc.) are translated from x86-64 to ARM64 on your Mac before installation and packaged as 27 signed Apple frameworks (`VXA_*.framework`). Pinned split/root profiles in `tools/profiles/phasmo/` tell the recompiler where unaligned 16-byte-crossing atomic memory accesses live so it emits safe barriered loads/stores instead of crashing on Apple silicon.
2. **Windows compatibility (`VXRuntime`).** Provides the Win32, WinRT/COM, threading, file overlay, networking, ETW/timezone, and offline Steamworks interfaces (`VXRT_STEAM_STUB=1`) the engine and plugins expect on Darwin.
3. **Direct3D 11 → Metal (`d3d11*.m`, `dxbc.c`, `dxgi.m`).** Replays Direct3D 11.1 drawing commands on Metal, translates DXBC shaders into Metal Shading Language (`dxbc.c`), loads pre-compiled `.metallib` caches (`shader_cache.m`), and runs **MetalFX** upscaling.
4. **OpenXR → visionOS (`openxr_guest_bridge.m` + `klepton_openxr` + `xrizer`).** Phasmophobia's `UnityOpenXR.dll` calls Windows OpenXR (`XR_KHR_D3D11_enable`, `XR_EXT_local_floor`), which `openxr_guest_bridge.m` bridges onto an OpenXR provider adapted from the open-source **Klepton** project on top of Apple CompositorServices and ARKit (`VXNativeXRTracking.swift`, `VXImmersive.swift`), alongside **xrizer** in the shared VR host layer.

## What you need

- **Your own Phasmophobia install on Steam** (verified with Windows x64 Unity `6000.0.71f1`). Nothing from the game is ever committed or shared.
- **A paid Apple Developer account** (\$99/year). The app requires the `increased-memory-limit` and `extended-virtual-addressing` entitlements, which free accounts aren't granted.
- **An Apple-silicon Mac** with Xcode 26 and the visionOS platform installed.
- **An Apple Vision Pro** in Developer Mode, paired with Xcode, and two **PlayStation VR2 Sense controllers** paired to it.

### Installing the tools

Install Xcode from the App Store and add the visionOS platform in Xcode > Settings > Components/Platforms. Then install the remaining CLI tools with [Homebrew](https://brew.sh):

```sh
brew install xcodegen python mingw-w64
```

- **xcodegen** and **python** generate the Xcode project and drive the AOT build pipeline.
- **mingw-w64** builds the Windows test binaries if you run the runtime test suite.

## Setup

See [AVP-INSTALL.md](AVP-INSTALL.md) for a condensed cheat sheet.

### 1. Tell it about your account, headset, and game

```sh
mkdir -p local && cp local.example.sh local/env.sh
```

Edit `local/env.sh` (the `local/` folder is git-ignored and must never be committed) and fill in your values:

```sh
export XROS_TEAM_ID="ABCDE12345"                    # your Apple team ID (developer.apple.com -> Membership)
export XROS_BUNDLE_PREFIX="com.yourname.phasmovr"   # any reverse-DNS prefix; app id becomes <prefix>.Phasmophobia
export VXRT_DEVICE_ID="00000000-0000-0000-0000-000000000000"   # from: xcrun devicectl list devices
export XROS_ALLOW_PROVISIONING=1
export PHASMO_ASSET_ROOT="$HOME/path/to/steamapps/common/Phasmophobia"
export SKYRIM_ASSET_ROOT="$PHASMO_ASSET_ROOT"       # used by tools/phasmo_aot.json
```

### 2. Set up the Rust toolchain and build the Mac host tools

Load `local/env.sh`, fetch the private Rust toolchain used by `xrizer`, build the static visionOS host libraries (`libxrizer.a` + `libklepton.a`), and compile `vxrt-aot`:

```sh
set -a && source local/env.sh && set +a
tools/setup_rust.sh
XROS_PROBE_SDK=xros ./VXRuntime/tests/test_xrizer_xros_static_link.sh
make -C VXRuntime build/vxrt-aot
```

### 3. Recompile Phasmophobia ahead of time

Copy your own Steam binaries into `build/private/phasmo/inputs/` (git-ignored) and compile the 27 visionOS frameworks:

```sh
set -a && source local/env.sh && set +a
mkdir -p build/private/phasmo/inputs
cp "$PHASMO_ASSET_ROOT"/{Phasmophobia.exe,UnityPlayer.dll,GameAssembly.dll,baselib.dll} \
   "$PHASMO_ASSET_ROOT"/Phasmophobia_Data/Plugins/x86_64/*.dll \
   build/private/phasmo/inputs/

python3 tools/skyrim_aot_pipeline.py \
  --config tools/phasmo_aot.json \
  --out build/private/phasmo/aot-xros \
  --target xros --build

mkdir -p VXRuntime/build/xros-xrizer-fixture
ln -sfn "$PWD/build/private/phasmo/aot-xros/game_fw" \
  VXRuntime/build/xros-xrizer-fixture/game_fw
```

> **Note:** [tools/phasmo_aot.json](tools/phasmo_aot.json) pins SHA-256 checksums for the verified Steam build and maps split/root profiles from [tools/profiles/phasmo/](tools/profiles/phasmo/). If Steam updates Phasmophobia, you'll need to update the hashes (and, if needed, refresh the split/root addresses).

### 4. Build, install, and copy game files to the Vision Pro

Build and install the signed visionOS app (on first build before you have collected shaders, pass an empty `XROS_SHADER_SET=`):

```sh
set -a && source local/env.sh && set +a
mkdir -p build/private/phasmo/shadercache-xros
make -C VXRuntime xros-app \
  XROS_SDK=xros \
  XROS_XRIZER_GAME=1 \
  XROS_START_WINDOW=0 \
  XROS_FIXTURE_BUNDLE_ID="${XROS_BUNDLE_PREFIX}.Phasmophobia" \
  XROS_DISPLAY_NAME="Phasmophobia" \
  XROS_DEFAULT_LAUNCH="-game phasmo -xrizer -immersive" \
  XROS_SHADER_SET="$PWD/build/private/phasmo/shadercache-xros"

xcrun devicectl --timeout 180 device install app \
  --device "$VXRT_DEVICE_ID" \
  VXRuntime/build/xros-xrizer-fixture/derived/Build/Products/Debug-xros/VXRuntimeHost.app
```

Then copy your `Phasmophobia` game folder into `Documents/root/Phasmophobia` inside the app's data container:

```sh
xcrun devicectl --timeout 600 device copy to \
  --device "$VXRT_DEVICE_ID" \
  --domain-type appDataContainer \
  --domain-identifier "${XROS_BUNDLE_PREFIX}.Phasmophobia" \
  --source "$PHASMO_ASSET_ROOT" \
  --destination Documents/root/Phasmophobia
```

> **Warning:** Never pass `--remove-existing-content true` to `xcrun devicectl device copy to`. It deletes the entire `Documents/` container, wiping your copied game files and saves.

Then pair and turn on both PSVR2 Sense controllers and open **Phasmophobia** from the Vision Pro Home View.

### 5. Pre-compile Metal shaders (recommended after first play)

On any uncached shader, the runtime writes `.metal` + `.flags` sources into `Documents/shadercache/pending/` inside the app container. After exploring the menus, lobby, and maps on the headset, pull and pre-compile them into `.metallib` files on your Mac, then rebuild and reinstall the app (it bundles them automatically into `bundle/shadercache/` so gameplay runs without runtime shader-compilation hitches):

```sh
set -a && source local/env.sh && set +a
APP="${XROS_BUNDLE_PREFIX}.Phasmophobia" sh VXRuntime/tools/xros_shadercache.sh device
# Or copy pending/*.metal to build/private/phasmo/pending_xros/ and run:
sh VXRuntime/tools/xros_shadercache.sh compile \
  build/private/phasmo/pending_xros \
  build/private/phasmo/shadercache-xros
```

## What's in this repository

| Folder | What's in it |
| --- | --- |
| `VXRuntime/` | The x86-64 → ARM64 recompiler, Windows/WinRT compatibility layer, Direct3D → Metal renderer, OpenXR guest bridge (`openxr_guest_bridge.m`), and the visionOS host app (`VXRuntime/xros/app/`) |
| `third_party/klepton_openxr/` | The OpenXR provider for visionOS, adapted from Klepton |
| `third_party/xrizer/` | xrizer (OpenVR → OpenXR), with Apple/Metal adaptations |
| `tools/` | `phasmo_aot.json`, AOT pipeline (`skyrim_aot_pipeline.py`), split/root profiles (`tools/profiles/phasmo/`), and shader/build helpers |
| `tests/` | Automated portability, pipeline, and runtime tests |
| `docs/`, `plans/`, `research/`, `history/` | Underlying VXRuntime / Skyrim VR architecture notes, measurements, and upstream decision logs |

### For developers

See [AGENTS.md](AGENTS.md) for architecture details and contributor rules. Run the runtime and visionOS checks:

```sh
./third_party/klepton_openxr/build-test.sh
make -C VXRuntime build/vxrt build/d3d11.exe build/draw.exe
./VXRuntime/build/vxrt ./VXRuntime/build/d3d11.exe
./VXRuntime/build/vxrt ./VXRuntime/build/draw.exe
make -C VXRuntime xros-settings-check xros-prune-check native-vr-unit-check
make -C VXRuntime xros-app XROS_CODE_SIGNING=NO
python3 tools/vxrt_agents.py check
```

## Credits and licensing

This experimental Phasmophobia port forks and builds directly on **[Skyrim-VR-Vision-Pro](https://github.com/gseddon/Skyrim-VR-Vision-Pro)** by **gseddon**, which itself grew out of **[VeRantyx](https://github.com/Ag3497120/VeRantyx)** (its original README is kept in [docs/VERANTYX_UPSTREAM_README.md](docs/VERANTYX_UPSTREAM_README.md); VeRantyx's MIT notice is kept in [LICENSE](LICENSE)).

It also uses, with their own licences:

- **[xrizer](https://github.com/Supreeeme/xrizer)** (GPL-3.0-or-later);
- **[Klepton](https://github.com/shinyquagsire23/Klepton)** OpenXR and Vision Pro controller code by Max Thomas (MIT);
- parts adapted from **Wine** and **FFmpeg** (LGPL-2.1-or-later);
- **AMD FidelityFX CAS** (MIT);
- the Khronos OpenXR and Valve OpenVR headers.

See [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md) for the complete list and each component's licence.

*Phasmophobia* is © Kinetic Games. Steam, SteamVR, and OpenVR are Valve's. OpenXR is a trademark of The Khronos Group. This project isn't affiliated with Kinetic Games, Bethesda, Valve, Khronos, or Apple. Game files, Microsoft libraries, and recompiled game code all stay on your own machine and headset. Never redistribute them.
