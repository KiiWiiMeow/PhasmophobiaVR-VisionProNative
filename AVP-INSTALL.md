# Installing Phasmophobia on Apple Vision Pro

This project runs the Windows PC version of **Phasmophobia** natively on Apple Vision Pro: your Mac ahead-of-time recompiles your own copy of the game for Apple silicon once, builds the visionOS app, and installs it, and the headset then plays it standalone with no PC or streaming.

See [README.md](README.md) for architecture details and [AGENTS.md](AGENTS.md) for developer notes.

## Requirements

- An Apple-silicon Mac with Xcode 26 and the visionOS SDK installed
- Apple Vision Pro in Developer Mode, paired with Xcode
- A **paid** Apple Developer account (required for Increased Memory Limit and Extended Virtual Addressing entitlements)
- Two PlayStation VR2 Sense controllers, paired and switched on before launching
- Your own Windows copy of Phasmophobia from Steam (Unity `6000.0.71f1` x64)
- `brew install xcodegen python mingw-w64` (`mingw-w64` is only needed for the Windows test binaries)

## Game files

You must supply your own Phasmophobia install; this repository contains no game files. Point `PHASMO_ASSET_ROOT` (and `SKYRIM_ASSET_ROOT="$PHASMO_ASSET_ROOT"`) in `local/env.sh` at your Steam install folder (`Phasmophobia/` containing `Phasmophobia.exe` and `Phasmophobia_Data/`).

## Build and install

From a checkout of this repository:

```sh
# 1. Create your private local/env.sh (fill in XROS_TEAM_ID, XROS_BUNDLE_PREFIX, VXRT_DEVICE_ID, PHASMO_ASSET_ROOT)
mkdir -p local && cp local.example.sh local/env.sh
set -a && source local/env.sh && set +a

# 2. Prepare the private Rust toolchain, static OpenXR/xrizer host libs, and AOT compiler
tools/setup_rust.sh
XROS_PROBE_SDK=xros ./VXRuntime/tests/test_xrizer_xros_static_link.sh
make -C VXRuntime build/vxrt-aot

# 3. Copy your Phasmophobia binaries to the private input directory and AOT-compile them (27 frameworks)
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

# 4. Build the signed visionOS app (pass an empty shadercache dir on first build, then populate it via xros_shadercache.sh)
mkdir -p build/private/phasmo/shadercache-xros
make -C VXRuntime xros-app \
  XROS_SDK=xros \
  XROS_XRIZER_GAME=1 \
  XROS_START_WINDOW=0 \
  XROS_FIXTURE_BUNDLE_ID="${XROS_BUNDLE_PREFIX}.Phasmophobia" \
  XROS_DISPLAY_NAME="Phasmophobia" \
  XROS_DEFAULT_LAUNCH="-game phasmo -xrizer -immersive" \
  XROS_SHADER_SET="$PWD/build/private/phasmo/shadercache-xros"

# 5. Install onto Apple Vision Pro
xcrun devicectl --timeout 180 device install app \
  --device "$VXRT_DEVICE_ID" \
  VXRuntime/build/xros-xrizer-fixture/derived/Build/Products/Debug-xros/VXRuntimeHost.app
```

## Copy game data to Vision Pro

Copy your `Phasmophobia/` install folder into `Documents/root/Phasmophobia` inside the `${XROS_BUNDLE_PREFIX}.Phasmophobia` app data container:

```sh
xcrun devicectl --timeout 600 device copy to \
  --device "$VXRT_DEVICE_ID" \
  --domain-type appDataContainer \
  --domain-identifier "${XROS_BUNDLE_PREFIX}.Phasmophobia" \
  --source "$PHASMO_ASSET_ROOT" \
  --destination Documents/root/Phasmophobia
```

> **Important:** Never pass `--remove-existing-content true` to `xcrun devicectl device copy to`, as it deletes the entire `Documents/` container including previously copied game files and saves.

Once installed and copied, turn on your PSVR2 Sense controllers and open **Phasmophobia** from the Vision Pro Home View. After your first run, pre-compile any pending shaders captured in `Documents/shadercache/pending/` using `APP="${XROS_BUNDLE_PREFIX}.Phasmophobia" sh VXRuntime/tools/xros_shadercache.sh device` (or `compile`) and rebuild `xros-app` to eliminate shader-compilation stutters.
