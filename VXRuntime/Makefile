# vxrt: the Windows runtime. An x86-64 macOS binary; Rosetta 2 runs it and the Windows program together.
CC      = clang
CFLAGS  = -arch x86_64 -O1 -g -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=14.0
SRC     = src/loader.c src/codehooks.c src/pe.c src/dotnet_metadata.c src/dotnet_resources.c src/dotnet_baml.c src/dotnet_il.c src/dotnet_exec.c src/dotnet_runtime.c src/dotnet_host.c src/kernel32.c src/kernelx.c src/jobs.c src/ntstatus.c src/system.c src/desktop.c src/winsta.c src/scm.c src/services.c src/security.c src/client.c src/steambridge.c src/calltrace.c src/pipes.c src/ucrt.c src/sync.c src/seh.c src/profile.c src/opengl.c src/wininet.m src/winhttp.m src/winhttp_proxy.m src/iphlp.c src/winsock_nsp.c src/midi.c src/directinput.m src/msxml.c src/extras.c src/context.S src/text.c src/files.c src/registry.c \
          src/user32.c src/gdi.c src/control.c src/net.c src/mm.c src/vcruntime.c src/com.c src/cocoa.m src/d3d11.m src/d3d11_draw.m src/d3d11_shared.m src/d3d11_capture.m src/d3d11on12.m src/dxgi.m src/d3d9.m src/dxbc.c src/d3d_format.c src/d3d12.m src/gpu_ir.c src/gpu_ir_msl.c src/gpu_ir_metal.m src/dxil.c src/dxil_msl.c src/dxil_ir.c src/spirv.c src/spirv_ir.c src/vk_msl.c src/vk_format.m src/vk_device.m src/vk_descriptor.m src/vk_pipeline.m src/vk_command.m src/vk_internal.m src/vk_queue.m src/vk_wsi.m src/vk_dispatch.m src/directinput_buffer.c src/directinput_format.c src/input.m src/audio.m src/xaudio2.m src/sysdlls.c src/dbghelp.c src/aes_gcm.c src/dpapi.c src/crypt32.c src/dwrite.m src/osinfo.c src/pointer.c src/regnotify.c src/section.c src/shlpath.c src/wevtapi.c src/ktime.c src/power.c src/sysparams.c src/dwmapi.c src/winmisc.c src/region.c
SRC    += src/shader_cache.m
SRC    += src/launchargs.c
SRC    += src/handlexfer.c
SRC    += src/version.c
SRC    += src/filestate.c
SRC    += src/inherit.c
SRC    += src/icons.c src/menus.m src/tray.m
SRC    += src/present.c
SRC    += src/stereo.m
SRC    += src/shlock.c
SRC    += src/tcptable.c
SRC    += src/winprops.c
SRC    += src/a11y.c
SRC    += src/mfplat.c
SRC    += src/imagehlp.c src/spellcheck.c src/ime.c src/clipboard.m
SRC    += src/npu_interp.m src/warp_core.m
SRC    += src/upscale_core.m
SRC    += src/native_vr.c src/native_openvr.m src/native_vr_present.m src/dither_source.m
# xWMA (WMA v2) decoding for XAudio2: derived from FFmpeg, LGPL-2.1-or-later (src/wmadec/SOURCE.md)
SRC    += src/wmadec/wmadec.c
WMADEC_HDR = src/wmadec/wmadec.h src/wmadec/wmadec_internal.h src/wmadec/wmadata.h src/wmadec/aac_scalefactor.h
MINGW   = x86_64-w64-mingw32-gcc
MINGWXX = x86_64-w64-mingw32-g++

VXRT_ROSETTA_TARGET ?= build/vxrt

all: $(VXRT_ROSETTA_TARGET) build/vxrt-npu tests

$(VXRT_ROSETTA_TARGET): src/native_vr.h src/native_openvr.h $(SRC) src/vx.h src/npu_interp.h src/warp_core.h src/npu_proto.h src/pe.h src/dotnet_metadata.h src/dotnet_resources.h src/dotnet_baml.h src/dotnet_il.h src/dotnet_exec.h src/dotnet_host.h src/ui.h src/d3d_common.h src/d3d_format.h src/d3d12_view.h src/stereo.h src/upscale_core.h src/d3d_tables.h src/d3d12_tables.h src/dxil.h src/dxil_msl.h src/dxil_ir.h src/gpu_ir.h src/gpu_ir_msl.h src/gpu_ir_metal.h src/spirv.h src/spirv_ir.h src/vx_vulkan.h src/vk_impl.h src/vk_encode.h src/vk_msl.h src/vk_win32.h src/vk_dispatch_table.h src/directinput_buffer.h src/directinput_format.h src/audio_tables.h src/xaudio2_tables.h src/xaudio2_reverb.h $(WMADEC_HDR) src/dwrite_tables.h src/dxbc.h src/aes_gcm.h
	@mkdir -p build
	$(CC) $(CFLAGS) -Ithird_party/vulkan -fobjc-arc -o $@.tmp $(SRC) -framework Cocoa -framework CoreFoundation -framework CoreServices -framework CoreText -framework Metal -framework MetalFX -framework QuartzCore -framework GameController -framework CoreGraphics -framework IOSurface -framework AudioToolbox -framework CoreAudio -framework ImageIO -framework OpenGL -framework IOKit -framework SystemConfiguration -framework CFNetwork -framework Security -Wl,-pagezero_size,0x10000 -licucore -lz && mv -f $@.tmp $@

# NPU mode's frame interpolator (src/npu_interp.m, VXRT_NPU_INTERP=1): a native arm64 process, since VideoToolbox's
# frame interpolation is unsupported under Rosetta.
build/vxrt-npu: tools/vxrt_npu.m src/npu_proto.h
	@mkdir -p build
	$(CC) -arch arm64 -O1 -g -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=14.0 -fobjc-arc -o $@ tools/vxrt_npu.m -framework Foundation -framework VideoToolbox -framework CoreVideo -framework CoreMedia -framework IOSurface

# The ARM64 build (phase 4, TRANSLATOR.md): the same runtime as ARM64 code, the program run by the translator's
# engine in the process. Thunks for every ms_abi function come from the sources' C signatures (tools/vx_thunks.py).
ARM64_SRC = $(filter-out src/context.S,$(SRC)) src/arm64.c src/context_arm64.S translator/xlat.c translator/x87.c translator/x86dec.c translator/engine.c translator/vcpu.c translator/aot.c $(VXRT_ARM64_EXTRA_SRC)
# Keep a measured runner intact while building a candidate for the next probe.
VXRT_ARM64_TARGET ?= build/vxrt-arm64
VXRT_ARM64_THUNKS_ROOT ?= build
VXRT_ARM64_EXTRA_CFLAGS ?=
VXRT_ARM64_EXTRA_OBJS ?=
VXRT_ARM64_EXTRA_LDFLAGS ?=
XROS_SDK ?= xros
# XROS_XRIZER_GAME=1 (simulator only): the fixture's build (the same link of libxrizer.a and libklepton.a, the same host
# and compositor path, build/xrsimulator-xrizer-fixture) but with no fixture guest: the game (-game skyrimvr -xrizer,
# xros/app/Sources/main.m) is the guest, its modules the frameworks of $(XROS_DIR)/game_fw. Default 0: nothing changes.
# Everything derived from the player's game lives under one private root (docs/SETUP_SKYRIM.md): git-ignored, never committed.
VXRT_PRIVATE_ROOT ?= $(abspath ../build/private)
# XROS_GAME_FW: the pipeline's game_fw (tools/vxrt_build.py aot); embedded by the Skyrim app. Default: the aot stage's output.
XROS_GAME_FW ?= $(wildcard $(VXRT_PRIVATE_ROOT)/game_fw-xros)
XROS_XRIZER_GAME ?= 0
ifeq ($(XROS_XRIZER_GAME),1)
XROS_XRIZER_FIXTURE := 1
endif
# The headset shader set of Skyrim VR: <key>.metallib files built offline from the user's own install and a manifest of DXBC
# hashes (tools/shader_manifest_build; "Shaders from a manifest" in VISIONOS_PORT.md), embedded by xros-app as
# bundle/shadercache. Default for the Skyrim app (XROS_XRIZER_GAME=1): `make xros-shader-set` builds it (once per manifest).
# XROS_SHADER_SET=<dir> on the command line overrides it with a set you built another way (e.g. from a Mac game boot's
# pending/ with tools/shadercache_fill.sh <dir> xros); XROS_SHADER_SET= (empty) embeds nothing.
# The manifest: the committed tools/shader_manifests/skyrimvr-611670.tsv.gz (hashes and parameters only), unless a private
# $(VXRT_PRIVATE_ROOT)/skyrim-shader-manifest.tsv exists (a newer or larger one, for example one extended by a later game run).
XROS_SHADER_MANIFEST ?= $(firstword $(wildcard $(VXRT_PRIVATE_ROOT)/skyrim-shader-manifest.tsv) $(abspath ../tools/shader_manifests/skyrimvr-611670.tsv.gz))
# The player's own Skyrim VR install (SKYRIM_ASSET_ROOT), read only; there is no default location.
XROS_SHADER_GAME ?= $(SKYRIM_ASSET_ROOT)
XROS_SHADER_DIR ?= $(VXRT_PRIVATE_ROOT)/shadercache-$(XROS_SDK)-manifest
ifeq ($(origin XROS_SHADER_SET),undefined)
ifeq ($(XROS_XRIZER_GAME),1)
XROS_SHADER_SET := $(XROS_SHADER_DIR)
XROS_SHADER_SET_PREREQ := xros-shader-set
endif
endif
# Explicit simulator-only experimental fixture; normal builds retain their defaults.
XROS_XRIZER_FIXTURE ?= 0
XROS_DIR = build/$(XROS_SDK)$(if $(filter 1,$(XROS_XRIZER_FIXTURE)),-xrizer-fixture)
ifeq ($(XROS_XRIZER_FIXTURE),1)
# The simulator (build/xros-host-static) or the device (XROS_SDK=xros: build/xros-host-static-device): the static libraries of
# tests/test_xrizer_xros_static_link.sh for that SDK. The device app is built, never run, without approval (VISIONOS_PORT.md).
ifeq ($(filter $(XROS_SDK),xrsimulator xros),)
$(error XROS_XRIZER_FIXTURE requires XROS_SDK=xrsimulator or xros)
endif
XROS_XRIZER_STATIC = $(CURDIR)/../build/xros-host-static$(if $(filter xros,$(XROS_SDK)),-device)/latest
VXRT_ARM64_EXTRA_SRC += src/xrizer_guest_bridge.c src/xrizer_openvr_exports.c src/xrizer_guest_d3d.m src/xrizer_xros_host.m src/xrizer_xros_mailbox.c src/xrizer_xros_optics.m src/xrizer_xros_sense.c src/xrizer_xros_fixture.m src/openxr_guest_bridge.m
VXRT_ARM64_EXTRA_SRC += src/xrizer_xros_controllers.c
VXRT_ARM64_THUNKS_ROOT = $(XROS_DIR)/thunkroot
VXRT_ARM64_EXTRA_CFLAGS += -DVXRT_XRIZER_XROS_FIXTURE -I../third_party/xrizer/include -I../third_party/klepton_openxr/include -I../third_party/klepton_openxr/src
endif
$(VXRT_ARM64_THUNKS_ROOT)/thunks/stamp: $(filter %.c %.m,$(SRC) $(VXRT_ARM64_EXTRA_SRC)) src/vx.h tools/vx_thunks.py tools/vx_abi_scan.py
	@mkdir -p $(VXRT_ARM64_THUNKS_ROOT)/thunks
	VXRT_ABI_SCAN_EXTRA_CFLAGS="$(VXRT_ARM64_EXTRA_CFLAGS) $(if $(filter 1,$(XROS_XRIZER_FIXTURE)),-DVX_XROS_FIXTURE_SCAN)" python3 tools/vx_thunks.py $(VXRT_ARM64_THUNKS_ROOT)/thunks $(filter %.c %.m,$(SRC) $(VXRT_ARM64_EXTRA_SRC))
	@touch $@
# The static recompiler's tool (RECOMP.md, tools/vxrt_aot.c): native ARM64, built from the translator's sources.
AOT_TOOL_SRC = tools/vxrt_aot.c translator/xlat.c translator/x87.c translator/x86dec.c
build/vxrt-aot: $(AOT_TOOL_SRC) translator/xlat.h translator/xlat_sse.inc translator/a64.h translator/x87.h translator/x86dec.h translator/aot.h translator/cpuid_table.h
	@mkdir -p build
	$(CC) -arch arm64 -O2 -g -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=14.0 -Itranslator -o $@ $(AOT_TOOL_SRC)
# Stage 1 (RECOMP.md): tests/recomp/suite.cpp for the MSVC ABI (clang, MinGW's ld, no C runtime), recompiled by route B
# into build/aot and run with no fallback to the translator, its output compared with Rosetta's: `make aot-suite`.
build/recomp/suite.exe: tests/recomp/suite.cpp tests/recomp/suite_d3d.c tests/recomp/vcruntime140.def tests/msvc/start.c
	@mkdir -p build/recomp
	x86_64-w64-mingw32-dlltool -d tests/recomp/vcruntime140.def -l build/recomp/libvcruntime140.a -m i386:x86-64
	clang -target x86_64-pc-windows-msvc -O2 -fexceptions -fcxx-exceptions -fms-extensions -c tests/recomp/suite.cpp -o build/recomp/suite.obj
	clang --target=x86_64-w64-mingw32 -O2 -isystem $(shell $(MINGW) -print-sysroot)/x86_64-w64-mingw32/include -c tests/recomp/suite_d3d.c -o build/recomp/suite_d3d.o
	clang -target x86_64-pc-windows-msvc -O1 -c tests/msvc/start.c -o build/recomp/start.obj
	$(MINGW) -nostdlib -e mainCRTStartup -o $@ build/recomp/suite.obj build/recomp/suite_d3d.o build/recomp/start.obj -Lbuild/recomp -lvcruntime140 -lkernel32 -lucrtbase -ld3d11
aot-suite aot-text-callback-check: export AOT_COMPARE_ROSETTA = $(abspath $(VXRT_ROSETTA_TARGET))
aot-suite aot-text-callback-check: export AOT_COMPARE_ARM64 = $(abspath $(VXRT_ARM64_TARGET))
aot-suite: $(VXRT_ROSETTA_TARGET) $(VXRT_ARM64_TARGET) build/vxrt-aot build/recomp/suite.exe aot-text-callback-check aot-missing-import-check aot-jump-bound-check aot-fpcr-check
	@mkdir -p build/aot
	build/vxrt-aot gen build/recomp/suite.exe build/recomp/suite_b.s
	clang -arch arm64 -dynamiclib -o build/aot/$$(build/vxrt-aot name build/recomp/suite.exe) build/recomp/suite_b.s
	AOT_EXPECTED_VERDICT='suite: 0 failures' tools/aot_compare.sh build/recomp/suite.exe
	@# the same split into parts of 20 KB (a large image's dylibs, branching to each other through veneers)
	VXRT_AOT_PART_MB=0.02 tools/aot_build.sh build/recomp/suite.exe build/aotp > /dev/null
	AOT_DIR=build/aotp AOT_EXPECTED_VERDICT='suite: 0 failures' tools/aot_compare.sh build/recomp/suite.exe

# A module's FPCR/FPSR handling at native calls (RECOMP.md "FPCR"): guest MXCSR modes and flags around an import, lazy and
# with VXRT_AOT_FPCR_ALWAYS=1.
build/recomp/aot_fpcr.exe: tests/aot_fpcr.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32 -lucrtbase
aot-fpcr-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/recomp/aot_fpcr.exe
	tools/aot_build.sh build/recomp/aot_fpcr.exe build/aot-fpcr
	python3 tests/aot_fpcr_check.py --runtime $(VXRT_ARM64_TARGET) --exe build/recomp/aot_fpcr.exe --aot-dir build/aot-fpcr
.PHONY: aot-fpcr-check

build/aot_text_callbacks.exe: tests/aot_text_callbacks.c tests/aot_text_callbacks.S
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $^

# vxrt-aot's jump table bound: a table indexed by a copy of the compared register (analysis only, no run)
build/aot_jump_bound.exe: tests/aot_jump_bound.c tests/aot_jump_bound.S
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $^
aot-jump-bound-check: build/vxrt-aot build/aot_jump_bound.exe
	python3 tests/aot_jump_bound_check.py build/vxrt-aot build/aot_jump_bound.exe
.PHONY: aot-jump-bound-check

aot-text-callback-check: $(VXRT_ROSETTA_TARGET) $(VXRT_ARM64_TARGET) build/vxrt-aot build/aot_text_callbacks.exe
	tools/aot_build.sh build/aot_text_callbacks.exe build/aot-text-callbacks
	AOT_DIR=build/aot-text-callbacks AOT_EXPECTED_VERDICT='aot_text_callbacks: ok' tools/aot_compare.sh build/aot_text_callbacks.exe

.PHONY: aot-text-callback-check

build/recomp/libaot_missing_import.a: tests/aot_missing_import.def
	@mkdir -p build/recomp
	x86_64-w64-mingw32-dlltool -d $< -l $@ -m i386:x86-64

build/recomp/aot_missing_import.exe: tests/aot_missing_import.c build/recomp/libaot_missing_import.a
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -Lbuild/recomp -laot_missing_import

aot-missing-import-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/recomp/aot_missing_import.exe
	tools/aot_build.sh build/recomp/aot_missing_import.exe build/aot-missing-import
	python3 tests/aot_missing_import_check.py --runtime $(VXRT_ARM64_TARGET) --exe build/recomp/aot_missing_import.exe --aot-dir build/aot-missing-import

build/recomp/aot_telemetry.exe: tests/aot_telemetry.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

build/recomp/aot_xinput_ordinal.exe: tests/aot_xinput_ordinal.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

build/recomp/aot_xinput_ordinal3.exe: tests/aot_xinput_ordinal3.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

build/recomp/aot_callback_depth.exe: tests/aot_callback_depth.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

aot-callback-depth-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/recomp/aot_callback_depth.exe
	tools/aot_build.sh build/recomp/aot_callback_depth.exe build/aot-callback-depth
	python3 tests/aot_callback_depth_check.py --runtime $(VXRT_ARM64_TARGET) --exe build/recomp/aot_callback_depth.exe --aot-dir build/aot-callback-depth

.PHONY: aot-callback-depth-check

build/recomp/aot_uuid_sequential.exe: tests/aot_uuid_sequential.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32 -lrpcrt4

aot-uuid-sequential-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/recomp/aot_uuid_sequential.exe
	tools/aot_build.sh build/recomp/aot_uuid_sequential.exe build/aot-uuid-sequential
	python3 tests/aot_uuid_sequential_check.py --runtime $(VXRT_ARM64_TARGET) --exe build/recomp/aot_uuid_sequential.exe --aot-dir build/aot-uuid-sequential

.PHONY: aot-uuid-sequential-check

build/recomp/aot_loaded_imports.exe: tests/aot_loaded_imports.c
	@mkdir -p build/recomp
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

build/skse/skse_fixture_host.exe: tests/skse/skse_fixture_host.c
	@mkdir -p build/skse
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -Wl,--image-base=0x308000000 -o $@ $< -lkernel32

build/skse/skse_fixture_ext.dll: tests/skse/skse_fixture_ext.c
	@mkdir -p build/skse
	$(MINGW) -O1 -shared -nostdlib -e DllMain -Wl,--image-base=0x306000000 -o $@ $< -lkernel32

build/crt_text_mode.exe: tests/crt_text_mode.c
	$(MINGW) -O1 -o $@ $<

crt-text-mode-check: $(VXRT_ARM64_TARGET) build/crt_text_mode.exe
	$(VXRT_ARM64_TARGET) build/crt_text_mode.exe | tee build/crt_text_mode.out; grep -q 'crt_text_mode: all ok' build/crt_text_mode.out

.PHONY: crt-text-mode-check

build/lstrcat/lstrcat_a.exe: tests/lstrcat_a.c
	@mkdir -p build/lstrcat
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

lstrcat-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/lstrcat/lstrcat_a.exe
	python3 tests/lstrcat_check.py

.PHONY: lstrcat-check

build/dynamic_code/dynamic_code_a.exe: tests/dynamic_code_a.c
	@mkdir -p build/dynamic_code
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

dynamic-code-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/dynamic_code/dynamic_code_a.exe
	python3 tests/dynamic_code_check.py

.PHONY: dynamic-code-check

# LuaJIT's code-area search (SkyUI VR) at the Mac's old module layout and at the device layout: prints how often each finds room (a probe, not a pass/fail check).
build/dynamic_code/mcode_window_a.exe: tests/mcode_window_a.c
	@mkdir -p build/dynamic_code
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -lkernel32

mcode-window-probe: $(VXRT_ARM64_TARGET) build/vxrt-aot build/dynamic_code/mcode_window_a.exe
	@mkdir -p build/dynamic_code/mcode_aot build/dynamic_code/probe-root
	tools/aot_build.sh build/dynamic_code/mcode_window_a.exe build/dynamic_code/mcode_aot > /dev/null
	@for cfg in "30f024729 300000000 512" "7004294729 7000000000 1024"; do set -- $$cfg; \
	  env -i HOME=$$HOME PATH=$$PATH VXRT_ROOT=build/dynamic_code/probe-root VXRT_NO_WINE=1 VXRT_STEAM_BRIDGE=0 VXRT_NO_ACTIVATE=1 VXRT_MUTE=1 \
	    VXRT_AOT_DIR=build/dynamic_code/mcode_aot VXRT_AOT_ARENA=$$2 VXRT_AOT_ARENA_MB=$$3 MCODE_TARGET=$$1 \
	    /usr/bin/arch -arm64 $(VXRT_ARM64_TARGET) build/dynamic_code/mcode_window_a.exe 2>&1 | grep 'mcode window'; done

.PHONY: mcode-window-probe

# The static script-extender scheme on an owned fixture (research/2026-11-11-skse-vr-on-aot.md): arena bases 0x306/307/308000000.
skse-fixture-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/skse/skse_fixture_host.exe build/skse/skse_fixture_ext.dll
	python3 tests/skse_fixture_check.py

.PHONY: skse-fixture-check

aot-loaded-imports-check: $(VXRT_ARM64_TARGET) build/vxrt-aot build/recomp/aot_loaded_imports.exe
	tools/aot_build.sh build/recomp/aot_loaded_imports.exe build/aot-loaded-imports
	python3 tests/aot_loaded_imports_check.py --runtime $(VXRT_ARM64_TARGET) --exe build/recomp/aot_loaded_imports.exe --aot-dir build/aot-loaded-imports

.PHONY: aot-loaded-imports-check

build/recomp/openvr-init-check-fixture/openvr_api.dll: tests/aot_openvr_init_dll.c
	@mkdir -p build/recomp/openvr-init-check-fixture
	$(MINGW) -O1 -nostdlib -shared -e fixtureDllMain -Wl,--image-base,0xf06000000,--out-implib,build/recomp/openvr-init-check-fixture/libopenvr_owned.a -o $@ $< -lkernel32

build/recomp/openvr-init-check-fixture/aot_openvr_init.exe: tests/aot_openvr_init.c build/recomp/openvr-init-check-fixture/openvr_api.dll
	$(MINGW) -O1 -nostdlib -e mainCRTStartup -o $@ $< -Lbuild/recomp/openvr-init-check-fixture -lopenvr_owned -lkernel32

.PHONY: aot-missing-import-check

build/native_vr_test: tests/native_vr.c src/native_vr.c src/native_vr.h
	@mkdir -p build
	clang -std=c11 -O2 -Wall -Wextra -Werror -Isrc -pthread -o $@ tests/native_vr.c src/native_vr.c

build/native_vr_d3d11.exe: tests/native_vr_d3d11.cpp tests/openvr/openvr.h
	@mkdir -p build
	$(MINGWXX) -std=c++17 -O1 -static -static-libgcc -static-libstdc++ -o $@ $< -ld3d11

build/native_fpcr_test: tests/native_fpcr.c translator/engine.c translator/xlat.c translator/x87.c translator/x86dec.c translator/vcpu.c translator/guest.c build/guest.o
	@mkdir -p build
	clang -arch arm64 -O1 -Wall -Wextra -Wno-unused-parameter -Itranslator -Isrc -o $@ tests/native_fpcr.c translator/engine.c translator/xlat.c translator/x87.c translator/x86dec.c translator/vcpu.c build/guest.o -framework Hypervisor

native-vr-unit-check: build/native_vr_test build/native_fpcr_test
	build/native_vr_test
	build/native_fpcr_test
	XE_AFP=0 build/native_fpcr_test
	python3 tests/aot_compare_test.py
	python3 tests/test_xros_device_run.py
	python3 -I tests/test_mods_pack.py
	python3 -I tests/xrizer_overlay_slots_check.py
	python3 tests/native_vr_run_test.py

build/native_vr_present_test: tests/native_vr_present.m src/native_vr_present.m src/native_vr.c src/native_vr.h src/native_openvr.h src/xros_vr.h
	@mkdir -p build
	clang -arch arm64 -O1 -Wall -Wextra -Werror -Isrc -fobjc-arc -o $@ tests/native_vr_present.m src/native_vr_present.m src/native_vr.c -framework Foundation -framework Metal -pthread

native-vr-gpu-check: build/native_vr_present_test build/dither_source_test
	build/native_vr_present_test
	VXRT_REPROJ_FILTER=bilinear build/native_vr_present_test
	build/dither_source_test

build/dither_source_test: tests/dither_source.m src/dither_source.m
	@mkdir -p build
	clang -arch arm64 -O1 -Wall -Wextra -Isrc -fobjc-arc -o $@ tests/dither_source.m src/dither_source.m -framework Foundation -framework Metal

# The app's settings store (xros/app/Sources/VXSettings.swift): persistence, precedence, the VXRT_* mapping, the launch gate.
xros-settings-check: tests/xros_settings_test.swift xros/app/Sources/VXSettings.swift
	@mkdir -p build
	swiftc -parse-as-library -o build/xros_settings_test xros/app/Sources/VXSettings.swift tests/xros_settings_test.swift
	build/xros_settings_test

check: native-vr-unit-check xros-settings-check xros-mods-check xros-prune-check
xros-prune-check: tests/xros_prune_test.c xros/app/Sources/vx_prune.h
	@mkdir -p build
	clang -Wall -Wextra -Ixros/app/Sources -o build/xros_prune_test tests/xros_prune_test.c
	build/xros_prune_test
xros-mods-check: tests/xros_mods_test.swift xros/app/Sources/VXMods.swift
	@mkdir -p build
	swiftc -parse-as-library -o build/xros_mods_test xros/app/Sources/VXMods.swift tests/xros_mods_test.swift
	build/xros_mods_test tests/fixtures/mods_pack_skyland.json
.PHONY: xros-settings-check xros-mods-check xros-prune-check

native-vr-check: build/vxrt build/vxrt-arm64 build/vxrt-aot build/native_vr_d3d11.exe build/native_vr_test
	build/native_vr_test
	tools/aot_build.sh build/native_vr_d3d11.exe build/native-vr-aot
	VXRT_NATIVE_VR=1 VXRT_NATIVE_VR_SIMULATE=1 VXRT_NO_WINE=1 AOT_DIR=build/native-vr-aot AOT_EXPECTED_VERDICT='native_vr: ok' tools/aot_compare.sh build/native_vr_d3d11.exe

.PHONY: native-vr-unit-check native-vr-check native-vr-gpu-check
# The visionOS build (VISIONOS_PORT.md): the ARM64 runtime as a static library for the VX Runtime app (xros/app),
# compiled for the device with xros/vx_xros.h included first and xros/include ahead of the SDK. AppKit's parts
# (windows, menus, tray, clipboard), OpenGL, IOKit's DirectInput and the vCPU are left out; src/xros_ui.m stands in
# for the windows, translator/engine_nojit.c for the engine (no JIT there: AOT modules only).
# (XROS_SDK=xrsimulator: the same for the visionOS simulator, into build/xrsimulator)
XROS_SDK ?= xros
XROS_CODE_SIGNING ?= YES
# The Apple identity is not in the repository (docs/SETUP_SKYRIM.md; local.example.sh). XROS_TEAM_ID (the 10-character
# Developer Team ID of a paid account) is required for a signed device build and is passed to xcodebuild as DEVELOPMENT_TEAM.
# XROS_BUNDLE_PREFIX is the reverse-DNS prefix of the app's bundle ids (the Skyrim app is <prefix>.SkyrimVR); the default
# is a placeholder that no account can sign, so a signed build with it fails at provisioning, not silently.
XROS_TEAM_ID ?=
XROS_BUNDLE_PREFIX ?= dev.example.vxrt
XROS_ALLOW_PROVISIONING ?= 0
XROS_TARGET = arm64-apple-xros26.0$(if $(filter xrsimulator,$(XROS_SDK)),-simulator)
XROS_CC = xcrun -sdk $(XROS_SDK) clang -target $(XROS_TARGET)
# Debug info of the visionOS objects: line tables only (file:line for crash symbolication, a fraction of the size of full
# DWARF). `make XROS_DEBUG_FLAG=-g ...` restores full debug info for an lldb session.
XROS_DEBUG_FLAG ?= -gline-tables-only
XROS_CFLAGS = $(if $(filter 1,$(XROS_XRIZER_FIXTURE)),$(VXRT_ARM64_EXTRA_CFLAGS) -I$(VXRT_ARM64_THUNKS_ROOT)) -O1 $(XROS_DEBUG_FLAG) -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -include xros/vx_xros.h -Ixros/include -Isrc -Ibuild -Ithird_party/vulkan -fobjc-arc
XROS_OUT = src/cocoa.m src/menus.m src/tray.m src/clipboard.m src/opengl.c translator/engine.c translator/vcpu.c
XROS_OUT += $(if $(filter xrsimulator,$(XROS_SDK)),src/upscale_core.m)
XROS_SRC = $(filter-out $(XROS_OUT),$(ARM64_SRC)) src/xros_ui.m src/xros_vr.m src/xros_stubs.c translator/engine_nojit.c
XROS_OBJ = $(patsubst %,$(XROS_DIR)/obj/%.o,$(XROS_SRC))
# (the sources whose calls through ms_abi pointers are wrapped for visionOS: copies in $(XROS_DIR)/src, VISIONOS_PORT.md)
XROS_SCAN = $(filter %.c %.m,$(filter $(SRC) $(VXRT_ARM64_EXTRA_SRC),$(XROS_SRC)))
$(XROS_DIR)/src/stamp: $(XROS_SCAN) tools/xros_x86calls.py tools/vx_abi_scan.py
	@mkdir -p $(dir $@)
	VXRT_ABI_SCAN_EXTRA_CFLAGS="$(VXRT_ARM64_EXTRA_CFLAGS) $(if $(filter 1,$(XROS_XRIZER_FIXTURE)),-DVX_XROS_FIXTURE_SCAN)" python3 tools/xros_x86calls.py $(XROS_DIR)/src $(XROS_SCAN) > $(XROS_DIR)/src/list
	@touch $@
$(XROS_DIR)/obj/%.o: % xros/vx_xros.h src/xros_vr.h src/native_openvr.h src/native_vr.h src/npu_interp.h $(VXRT_ARM64_THUNKS_ROOT)/thunks/stamp $(XROS_DIR)/src/stamp
	@mkdir -p $(dir $@)
	@f=$(XROS_DIR)/src/$<; [ -f $$f ] || f=$<; echo "$(XROS_CC) ... -c -o $@ $$f"; $(XROS_CC) $(XROS_CFLAGS) -c -o $@ $$f
# (the app has its own main: the loader's is called from it, xros/app)
$(XROS_DIR)/obj/src/loader.c.o: XROS_CFLAGS += -Dmain=vx_loader_main
$(XROS_DIR)/libvxrt.a: $(XROS_OBJ)
	@rm -f $@
	xcrun -sdk $(XROS_SDK) libtool -static -o $@ $(XROS_OBJ)
xros-lib: $(XROS_DIR)/libvxrt.a
ifeq ($(XROS_XRIZER_FIXTURE),1)
xros-lib: xros-xrizer-static-probe
endif
# Optional build-only proof; never changes the default app or launches a simulator.
xros-xrizer-static-probe:
	XROS_PROBE_SDK=$(XROS_SDK) ./tests/test_xrizer_xros_static_link.sh
.PHONY: xros-xrizer-static-probe
# Our own test programs for the app, their modules linked into it (tools/xros_aot.sh), the files they read beside them.
XROS_TESTS = build/xros_clear.exe build/d3d12.exe build/recomp/suite.exe build/hello_crt.exe build/seh_try.exe build/unwind.exe build/cxx_exceptions.exe build/xros_child.exe build/xros_input.exe build/xros_vr_depth.exe
XROS_TESTS += build/native_vr_d3d11.exe
ifeq ($(XROS_XRIZER_FIXTURE),1)
ifneq ($(XROS_XRIZER_GAME),1)
XROS_TESTS += $(XROS_DIR)/guest/xrizer_xros_guest.exe
endif
$(XROS_DIR)/guest/xrizer_xros_guest.exe: tests/xrizer_xros_guest.cpp ../third_party/xrizer/upstream/openvr/headers/openvr-1.0.17.h
	@mkdir -p $(XROS_DIR)/guest
	git show 8e24024:VXRuntime/tests/xrizer_guest_abi_header.py > $(XROS_DIR)/guest/header.py
	python3 $(XROS_DIR)/guest/header.py ../third_party/xrizer/upstream/openvr/headers/openvr-1.0.17.h $(XROS_DIR)/guest/openvr-guest-abi.h
	xcrun clang++ -target x86_64-pc-windows-msvc -std=c++17 -fno-exceptions -fno-rtti -ffreestanding -O1 -I$(XROS_DIR)/guest -c $< -o $(XROS_DIR)/guest/fixture.o
	$(MINGW) -nostdlib -Wl,-e,mainCRTStartup -o $@ $(XROS_DIR)/guest/fixture.o -lkernel32
endif
build/xros_clear.exe: tests/xros_clear.c
	$(MINGW) -O1 -o $@ $< -ld3d12 -ldxgi
build/xros_vr_depth.exe: tests/xros_vr_depth.c
	$(MINGW) -O1 -o $@ $< -ld3d12 -ldxgi
build/xros_child.exe: tests/xros_child.c
	$(MINGW) -O1 -o $@ $<
build/xros_input.exe: tests/xros_input.c
	$(MINGW) -O1 -o $@ $< -lxinput
# The arena on the headset (VISIONOS_PORT.md, "The arena"): the system maps 0x2e4000000-0xfc0000000 there, so the
# images in the arena (a game's exe and DLLs) are made for XROS_ARENA; the app reserves it in its first constructor.
XROS_ARENA ?= 0x7000000000
XROS_ARENA_MB ?= 1024
# Copies of tests under other names, so their modules are another kind: arena_* relocated into the arena (as a
# game's exe is), fw_* as frameworks embedded in the app (dlopen), fwarena_* both. XROS_BIG_FUNCS=<n>: also
# xros_big.exe (tools/gen_big_test.py: <n> functions; 27000 makes a module of about 300 MB) as a framework.
XROS_ARENA_TESTS = arena_hello:hello_crt arena_seh:seh_try arena_unwind:unwind arena_suite:recomp/suite
XROS_FW_TESTS = fw_hello:hello_crt fw_unwind:unwind fw_suite:recomp/suite
XROS_FWARENA_TESTS = fwarena_suite:recomp/suite
XROS_BIG_FUNCS ?= 0
build/xros_big.exe: tools/gen_big_test.py
	rm -rf build/xros_big && python3 tools/gen_big_test.py build/xros_big $(XROS_BIG_FUNCS) 32
	cd build/xros_big && for f in *.c; do $(MINGW) -O1 -c $$f & done; wait
	$(MINGW) -o $@ build/xros_big/*.o
ifeq ($(XROS_XRIZER_GAME),1)
# The game's modules are not made here: tools/skyrim_aot_pipeline.py --target xrsimulator makes them, and
# $(XROS_DIR)/game_fw (a link to its game_fw) is embedded by xros/app/embed_aot_frameworks.sh. This makes only the
# registry (the arena) and an empty libaot.a, and an empty bundle. XROS_GAME_FW=<dir> links that game_fw (the pipeline's
# --target xros output) into $(XROS_DIR)/game_fw, where embed_aot_frameworks.sh embeds it.
xros-aot-tests: build/vxrt-aot
	mkdir -p $(XROS_DIR)/bundle/exe
	$(if $(XROS_GAME_FW),ln -sfn $(abspath $(XROS_GAME_FW)) $(XROS_DIR)/game_fw)
	@test -d $(XROS_DIR)/game_fw || { echo 'xros-aot-tests: $(XROS_DIR)/game_fw is missing (ln -sfn <pipeline out>/game_fw $(XROS_DIR)/game_fw)' >&2; exit 2; }
	XROS_SDK=$(XROS_SDK) XROS_TARGET=$(XROS_TARGET) XROS_ARENA=$(XROS_ARENA) XROS_ARENA_MB=$(XROS_ARENA_MB) XROS_AOT_OUTPUT_ROOT=$(abspath $(XROS_DIR)) tools/xros_aot.sh
else
ifeq ($(XROS_XRIZER_FIXTURE),1)
# Keep the fixture's AOT work and app resources out of the default app's
# build/xros scratch and bundle. Its only linked guest is the owned fixture.
xros-aot-tests: build/vxrt-aot $(XROS_DIR)/guest/xrizer_xros_guest.exe
	mkdir -p $(XROS_DIR)/bundle/exe
	XROS_SDK=$(XROS_SDK) XROS_TARGET=$(XROS_TARGET) XROS_ARENA=$(XROS_ARENA) XROS_ARENA_MB=$(XROS_ARENA_MB) XROS_AOT_OUTPUT_ROOT=$(abspath $(XROS_DIR)) tools/xros_aot.sh $(XROS_DIR)/guest/xrizer_xros_guest.exe
	cp $(XROS_DIR)/guest/xrizer_xros_guest.exe $(XROS_DIR)/bundle/exe/
else
xros-aot-tests: build/vxrt-aot $(XROS_TESTS) $(if $(filter-out 0,$(XROS_BIG_FUNCS)),build/xros_big.exe)
	rm -rf build/xros/t && mkdir -p build/xros/t
	for t in $(XROS_ARENA_TESTS) $(XROS_FW_TESTS) $(XROS_FWARENA_TESTS); do cp build/$${t#*:}.exe build/xros/t/$${t%%:*}.exe; done
	XROS_SDK=$(XROS_SDK) XROS_TARGET=$(XROS_TARGET) XROS_ARENA=$(XROS_ARENA) XROS_ARENA_MB=$(XROS_ARENA_MB) $(if $(filter 1,$(XROS_XRIZER_FIXTURE)),XROS_AOT_OUTPUT_ROOT=$(abspath $(XROS_DIR))) tools/xros_aot.sh $(XROS_TESTS) \
	  $(foreach t,$(XROS_ARENA_TESTS),build/xros/t/$(firstword $(subst :, ,$(t))).exe@$(XROS_ARENA)) \
	  $(foreach t,$(XROS_FW_TESTS),fw:build/xros/t/$(firstword $(subst :, ,$(t))).exe) \
	  $(foreach t,$(XROS_FWARENA_TESTS),fw:build/xros/t/$(firstword $(subst :, ,$(t))).exe@$(XROS_ARENA)) \
	  $(if $(filter-out 0,$(XROS_BIG_FUNCS)),fw:build/xros_big.exe)
	rm -rf build/xros/bundle && mkdir -p build/xros/bundle/exe build/xros/bundle/tests/shaders12
	cp $(XROS_TESTS) build/xros/t/*.exe $(if $(filter-out 0,$(XROS_BIG_FUNCS)),build/xros_big.exe) build/xros/bundle/exe/
	cp tests/shaders12/*.dxil build/xros/bundle/tests/shaders12/
	@# (a game's local extras, never committed: build/xros/game_bundle/redist (the Visual C++ DLLs it loads), shadercache)
	[ ! -d build/xros/game_bundle ] || cp -R build/xros/game_bundle/. build/xros/bundle/
endif
endif
# The app (xros/app, xcodegen): signed for the headset with the team's automatic profile.
# XROS_XRIZER_GAME=1 is the Skyrim VR app: its bundle id is <XROS_BUNDLE_PREFIX>.SkyrimVR (the game files live in its container).
XROS_FIXTURE_BUNDLE_ID ?= $(if $(filter 1,$(XROS_XRIZER_GAME)),$(XROS_BUNDLE_PREFIX).SkyrimVR,$(XROS_BUNDLE_PREFIX).VXRuntimeHost.XrizerOffscreen)
XROS_APP_BUNDLE_ID ?= $(XROS_BUNDLE_PREFIX).VXRuntimeHost
# A signed device build needs the team: a clear error here, before the long builds, instead of xcodebuild's.
XROS_SIGN_FLAGS = $(if $(XROS_TEAM_ID),DEVELOPMENT_TEAM=$(XROS_TEAM_ID))
.PHONY: xros-require-team
xros-require-team:
	@if [ "$(XROS_SDK)" = xros ] && [ "$(XROS_CODE_SIGNING)" != NO ] && [ -z "$(XROS_TEAM_ID)" ]; then \
	  echo 'xros-app: a signed device build needs your Apple Developer Team ID: set XROS_TEAM_ID=<10 characters> (Xcode > Settings > Accounts, or developer.apple.com > Membership), and XROS_BUNDLE_PREFIX=<your reverse-DNS prefix>.' >&2; \
	  echo '          Put them in local/env.sh (copy local.example.sh), or build unsigned with XROS_CODE_SIGNING=NO.' >&2; exit 2; fi
# XROS_XRIZER_GAME=1: the app starts Skyrim VR by itself (Info.plist VXDefaultLaunch; a launch argument -game/-test overrides it).
XROS_DEFAULT_LAUNCH ?= $(if $(filter 1,$(XROS_XRIZER_GAME)),-game skyrimvr -xrizer -immersive)
# XROS_SHADER_SET=<dir of <key>.metallib files>: embedded as bundle/shadercache (embed_aot_frameworks.sh).
# The Klepton-style start window (xros/app/Sources/VXStartView.swift) gates the default launch: on for the Skyrim app, XROS_START_WINDOW=1 to try it
# with another default launch (the simulator smoke test uses the owned guest). The app's name on the Home View.
XROS_START_WINDOW ?= $(if $(filter 1,$(XROS_XRIZER_GAME)),1,0)
XROS_DISPLAY_NAME ?= Skyrim VR
# XROS_EXTRA_APP_FLAGS: further xcodebuild settings for the game app, for an installer that stamps its own version
# (tools/avpplay_toolchain passes MARKETING_VERSION and CURRENT_PROJECT_VERSION). Empty by default.
XROS_EXTRA_APP_FLAGS ?=
XROS_FIXTURE_APP_FLAGS = $(XROS_EXTRA_APP_FLAGS) PRODUCT_BUNDLE_IDENTIFIER=$(XROS_FIXTURE_BUNDLE_ID) 'VXRT_START_WINDOW=$(XROS_START_WINDOW)' 'VXRT_DISPLAY_NAME=$(XROS_DISPLAY_NAME)' $(if $(XROS_SHADER_SET),'VXRT_SHADER_SET=$(abspath $(XROS_SHADER_SET))') 'VXRT_DEFAULT_LAUNCH=$(XROS_DEFAULT_LAUNCH)' SWIFT_ACTIVE_COMPILATION_CONDITIONS=XRIZER_XROS_FIXTURE 'OTHER_LDFLAGS=-Wl,-force_load,$(CURDIR)/$(XROS_DIR)/libvxrt.a -Wl,-force_load,$(CURDIR)/$(XROS_DIR)/libaot.a $(XROS_XRIZER_STATIC)/libklepton.a $(XROS_XRIZER_STATIC)/libxrizer.a -licucore -lz$(if $(filter xros,$(XROS_SDK)), -framework MetalFX)'
.PHONY: xros-shader-set
xros-app: xros-require-team $(XROS_SHADER_SET_PREREQ)
# xros-shader-set: the whole shader set for $(XROS_SDK) into $(XROS_SHADER_DIR), from XROS_SHADER_MANIFEST and the install
# XROS_SHADER_GAME (read only). Private (derived from the game): never committed. Up to date means .complete holds the manifest's SHA-256 and translator revision (not file times).
xros-shader-set: build/vxrt-shader-manifest
	@test -f "$(XROS_SHADER_MANIFEST)" || { printf '%s\n' \
	  'xros-shader-set: no shader manifest at $(XROS_SHADER_MANIFEST) (set XROS_SHADER_MANIFEST=<file>).' \
	  'The committed one is tools/shader_manifests/skyrimvr-611670.tsv.gz. To make a new one, run the game on the Mac on an empty shader cache:  VXRT_SHADER_MANIFEST=$(XROS_SHADER_MANIFEST) tools/play_skyrim_dev.sh' \
	  'or by replaying a capture with an empty cache:  VXRT_SHADER_CACHE=<empty dir> VXRT_SHADER_MANIFEST=$(XROS_SHADER_MANIFEST) build/vxrt-d3d11-replay <capture>   (VISIONOS_PORT.md, "Shaders from a manifest").' \
	  'Or set XROS_SHADER_SET=<dir of .metallib files> to use a set built another way.' >&2; exit 2; }
	@test -d "$(XROS_SHADER_GAME)/Data" || { echo 'xros-shader-set: no Skyrim VR install at $(XROS_SHADER_GAME) (set SKYRIM_ASSET_ROOT=<your SkyrimVR folder>, or XROS_SHADER_GAME)' >&2; exit 2; }
	@../tools/shader_manifest_build --game "$(XROS_SHADER_GAME)" --manifest "$(XROS_SHADER_MANIFEST)" --out "$(XROS_SHADER_DIR)" --sdk $(XROS_SDK) --skip-if-complete \
	  || { echo 'xros-shader-set: incomplete (see $(XROS_SHADER_DIR)/report.tsv)' >&2; exit 1; }
xros-app: xros-lib xros-aot-tests
ifeq ($(XROS_XRIZER_FIXTURE),1)
	@test "$(XROS_SDK)" != xrsimulator -o "$(XROS_CODE_SIGNING)" = NO || { echo 'the simulator xrizer fixture/immersive build requires XROS_CODE_SIGNING=NO' >&2; exit 2; }
	mkdir -p $(XROS_DIR)/project
	ln -sfn $(abspath xros/app/Sources) $(XROS_DIR)/project/Sources
	ln -sfn $(abspath xros/app/embed_aot_frameworks.sh) $(XROS_DIR)/project/embed_aot_frameworks.sh
	ln -sfn $(abspath xros/app/Icon) $(XROS_DIR)/project/Icon
	python3 -c 'from pathlib import Path; import sys; s=Path(sys.argv[1]).read_text(); old="../../build/xros/bundle"; assert s.count(old)==1; Path(sys.argv[2]).write_text(s.replace(old,sys.argv[3]))' xros/app/project.yml $(XROS_DIR)/project/project.yml $(abspath $(XROS_DIR)/bundle)
	cd $(XROS_DIR)/project && xcodegen generate --quiet
	xcodebuild -project $(XROS_DIR)/project/VXRuntimeHost.xcodeproj -scheme VXRuntimeHost -destination 'generic/platform=$(if $(filter xrsimulator,$(XROS_SDK)),visionOS Simulator,visionOS)' -derivedDataPath $(XROS_DIR)/derived $(if $(filter 1,$(XROS_ALLOW_PROVISIONING)),-allowProvisioningUpdates) -quiet ARCHS=arm64 CODE_SIGNING_ALLOWED=$(if $(filter xrsimulator,$(XROS_SDK)),NO,$(XROS_CODE_SIGNING)) $(XROS_SIGN_FLAGS) VXRT_LIBDIR=$(CURDIR)/$(XROS_DIR) 'HEADER_SEARCH_PATHS=$(CURDIR)/src $(CURDIR)/translator' $(XROS_FIXTURE_APP_FLAGS) build
else
	cd xros/app && xcodegen generate --quiet
	xcodebuild -project xros/app/VXRuntimeHost.xcodeproj -scheme VXRuntimeHost -destination 'generic/platform=$(if $(filter xrsimulator,$(XROS_SDK)),visionOS Simulator,visionOS)' -derivedDataPath $(XROS_DIR)/derived $(if $(filter 1,$(XROS_ALLOW_PROVISIONING)),-allowProvisioningUpdates) -quiet ARCHS=arm64 CODE_SIGNING_ALLOWED=$(XROS_CODE_SIGNING) $(XROS_SIGN_FLAGS) PRODUCT_BUNDLE_IDENTIFIER=$(XROS_APP_BUNDLE_ID) VXRT_LIBDIR=$(CURDIR)/$(XROS_DIR) build
endif
	@ls -d $(XROS_DIR)/derived/Build/Products/Debug-$(XROS_SDK)/VXRuntimeHost.app
.PHONY: xros-lib xros-aot-tests xros-app
# Regression guards for the portable setup (docs/SETUP_SKYRIM.md): no personal identity in committed files; the default app links.
portability-check:
	../tests/portability_check.sh
xros-default-app-check:
	$(MAKE) xros-app XROS_CODE_SIGNING=NO XROS_XRIZER_GAME=0 XROS_XRIZER_FIXTURE=0 XROS_SDK=xros
.PHONY: portability-check xros-default-app-check
# Code that runs inside the vCPU guest (translator/guest.c): no calls, no globals, no stack protector.
GUEST_CFLAGS = -arch arm64 -O2 -ffreestanding -fno-builtin -fno-stack-protector -fno-stack-check -mmacosx-version-min=14.0 -Itranslator
build/guest.o: translator/guest.c translator/vcpu.h translator/xlat.h translator/xvheap.h
	@mkdir -p build
	$(CC) $(GUEST_CFLAGS) -c $< -o $@
build/libvxrt_vm.dylib: src/vm_hooks.c translator/xvheap.h
	@mkdir -p build
	$(CC) -arch arm64 -O1 -mmacosx-version-min=14.0 -dynamiclib -install_name @executable_path/libvxrt_vm.dylib -Itranslator -o $@ $<
$(VXRT_ARM64_TARGET): $(VXRT_ARM64_EXTRA_OBJS)
$(VXRT_ARM64_TARGET): src/native_vr.h src/native_openvr.h $(ARM64_SRC) src/npu_interp.h src/npu_proto.h $(VXRT_ARM64_THUNKS_ROOT)/thunks/stamp build/libvxrt_vm.dylib build/guest.o src/arm64.h src/pe.h src/dotnet_metadata.h src/dotnet_resources.h src/dotnet_baml.h src/ui.h src/d3d_common.h src/d3d_format.h src/d3d12_view.h src/stereo.h src/d3d_tables.h src/d3d12_tables.h src/dxil.h src/dxil_msl.h src/dxil_ir.h src/gpu_ir.h src/gpu_ir_msl.h src/gpu_ir_metal.h src/spirv.h src/spirv_ir.h src/vx_vulkan.h src/directinput_buffer.h src/directinput_format.h src/audio_tables.h src/xaudio2_tables.h src/xaudio2_reverb.h $(WMADEC_HDR) src/dwrite_tables.h src/dxbc.h translator/xlat.h translator/xlat_sse.inc translator/a64.h translator/engine.h translator/x87.h translator/cpuid_table.h translator/aot.h
	@mkdir -p $(dir $@)
	$(CC) -arch arm64 -O1 -g -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -mmacosx-version-min=14.0 -Isrc -I$(VXRT_ARM64_THUNKS_ROOT) -Ibuild -Ithird_party/vulkan $(VXRT_ARM64_EXTRA_CFLAGS) -fobjc-arc -o $@ $(ARM64_SRC) $(VXRT_ARM64_EXTRA_OBJS) -framework Cocoa -framework CoreFoundation -framework CoreServices -framework CoreText -framework Metal -framework MetalFX -framework QuartzCore -framework GameController -framework CoreGraphics -framework IOSurface -framework AudioToolbox -framework CoreAudio -framework ImageIO -framework OpenGL -framework IOKit -framework SystemConfiguration -framework CFNetwork -framework Security -framework Hypervisor build/libvxrt_vm.dylib build/guest.o -licucore -lz $(VXRT_ARM64_EXTRA_LDFLAGS)
	codesign -s - -f --entitlements translator/hypervisor.entitlements $@

tests: build/hello_k32.exe build/hello_crt.exe build/threads.exe build/cxx_exceptions.exe build/hw_exceptions.exe build/seh_try.exe build/unwind.exe build/breakpoint.exe build/child_stdout.exe \
       build/files.exe build/ini.exe build/dll_test.exe build/vxplugin.dll build/dllprobe.exe \
       build/crt_text_mode.exe build/window.exe build/winsta.exe build/scm.exe build/net.exe build/winhttp.exe build/winhttp_proxy.exe build/iphlp.exe build/winsock_nsp.exe build/midi.exe build/directinput.exe build/msvc_eh.exe build/com.exe build/msxml.exe build/vxcom.dll build/iocp.exe build/d3d11.exe build/egl_host.exe build/gl.exe build/hlslc.exe build/dxbc2msl build/vxrt-shader-manifest build/draw.exe build/compute.exe build/d3d12.exe build/d3d12_engine.exe build/d3d12_fxc.exe build/d3d11on12.exe build/input.exe build/xinput_script.exe build/audio.exe build/xaudio2.exe build/xaudio2_27.exe build/xaudio2_fx.exe build/dwrite.exe build/dxbcscan build/pipes.exe build/ipc.exe build/shared.exe build/steam.exe build/smc.exe build/order.exe build/lowmem.exe build/clip.exe build/shoplist.exe build/vulkan_win.exe build/vulkan_features.exe build/vulkan_shaders.exe build/game_imports.exe build/ucrt_extra.exe build/kernelx.exe build/jobs.exe build/security.exe \
       build/sysdlls.exe build/dbghelp.exe build/crypt32.exe build/webhelper_apis.exe build/steam_client_ui.exe build/skyrim_preset.exe build/handle_xfer.exe build/open_thread.exe build/version_info.exe build/section_access.exe build/dbfiles.exe build/updater_files.exe build/shlock.exe build/net_events.exe build/regwait.exe build/tcptable.exe build/winprops.exe build/a11y.exe build/gdi_xform.exe build/view_align.exe \
       build/client_imports.exe build/hello32.exe build/clipboard.exe build/input_route.exe build/name_reuse.exe

build/hello_k32.exe: tests/hello_k32.c
	@mkdir -p build
	$(MINGW) -O1 -nostdlib -e start -o $@ $< -lkernel32

build/hello_crt.exe: tests/hello_crt.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/game_imports.exe: tests/game_imports.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/ucrt_extra.exe: tests/ucrt_extra.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/kernelx.exe: tests/kernelx.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/jobs.exe: tests/jobs.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/security.exe: tests/security.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# -static: winpthread and libgcc are linked into the program, so it imports only the system DLLs.
build/threads.exe: tests/threads.c
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $<

build/lowmem.exe: tests/lowmem.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/hw_exceptions.exe: tests/hw_exceptions.c
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $<
# __try/__except is MSVC's extension: clang compiles it for the MinGW target (gcc has no __try), MinGW links it
build/seh_try.exe: tests/seh_try.c
	@mkdir -p build
	clang --target=x86_64-w64-mingw32 -fms-extensions -O1 -isystem $(shell $(MINGW) -print-sysroot)/x86_64-w64-mingw32/include -c -o build/seh_try.o $<
	$(MINGW) -static -o $@ build/seh_try.o

build/unwind.exe: tests/unwind.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

build/breakpoint.exe: tests/breakpoint.c
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $<

build/child_stdout.exe: tests/child_stdout.c
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $<

# Pipe ends inherited by a child as asked (CreatePipe's attributes, SetHandleInformation): src/inherit.c.
tests: build/inherit.exe
build/inherit.exe: tests/inherit.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -static -o $@ $<

build/cxx_exceptions.exe: tests/cxx_exceptions.cpp
	@mkdir -p build
	$(MINGWXX) -O1 -static -o $@ $<

build/callbench.exe: tests/callbench.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/smc.exe: tests/smc.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/smc_data_threads.exe: tests/smc_data_threads.c
	@mkdir -p build
	$(MINGW) -O1 -static -o $@ $<

tests: build/smc_data_threads.exe

build/order.exe: tests/order.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/window.exe: tests/window.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lgdi32 -lwinmm

build/winsta.exe: tests/winsta.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/scm.exe: tests/scm.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# (<VXRT_ROOT>/program_env.txt: src/launchargs.c)
tests: build/program_env.exe
build/program_env.exe: tests/program_env.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# (VXRT_EXTRA_ARGS: src/launchargs.c)
tests: build/extra_args.exe
build/extra_args.exe: tests/extra_args.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lshell32

build/clip.exe: tests/clip.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lgdi32

# GDI to the screen (tests/present.c, driven by tests/present_check.py): made-up gradients through every path.
tests: build/present.exe
build/present.exe: tests/present.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lgdi32 -lmsimg32 -ldwmapi

# The notification area (tests/tray.c, driven by tests/tray_check.py): a made-up icon file, also the program's resources,
# and made-up DLLs for ExtractIconEx (tests/tray_pe.py writes build/tray_pe_*.dll).
tests: build/tray.exe build/tray_pe.stamp
build/tray.ico: tests/tray_ico.py
	@mkdir -p build
	python3 tests/tray_ico.py $@
build/tray_pe.stamp: tests/tray_pe.py tests/tray_ico.py
	@mkdir -p build
	python3 tests/tray_pe.py build && touch $@
build/tray_res.o: tests/tray.rc build/tray.ico
	x86_64-w64-mingw32-windres -I build -i $< -o $@
build/tray.exe: tests/tray.c build/tray_res.o
	$(MINGW) -O1 -o $@ $< build/tray_res.o -lgdi32

build/shoplist.exe: tests/shoplist.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lgdi32

build/net.exe: tests/net.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lws2_32

# ReadFileEx/WriteFileEx: completion routines in alertable waits.
tests: build/file_io_ex.exe
build/file_io_ex.exe: tests/file_io_ex.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

# ShellExecute(Ex) with classes registered per user, and one process seeing what another saved in the registry.
tests: build/shellexec.exe
build/shellexec.exe: tests/shellexec.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -lshell32 -ladvapi32

# Registered waits and timer-queue timers ended with a completion event, as Chromium's ObjectWatcher does (src/system.c).
build/regwait.exe: tests/regwait.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

# Thread-pool callback instances: the *WhenCallbackReturns actions, CallbackMayRunLong, DisassociateCurrentThreadFromCallback.
tests: build/tp_callbacks.exe build/fiber_pool.exe
# Fibers as job systems use them: gs:0x20 read inline, fibers moving between threads.
build/fiber_pool.exe: tests/fiber_pool.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<
build/tp_callbacks.exe: tests/tp_callbacks.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

# Views of file mappings on the 64 KB allocation granularity (src/files.c).
build/view_align.exe: tests/view_align.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

# A DC's world transform, ROP2 and fill mode (src/gdi.c).
build/gdi_xform.exe: tests/gdi_xform.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -lgdi32

# oleacc, UIAutomationCore, uxtheme without assistive technology or visual styles (src/a11y.c).
build/a11y.exe: tests/a11y.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -loleacc -luxtheme -luser32 -lole32

# SHGetPropertyStoreForWindow: a window's property store keeps what is set in it (src/winprops.c).
build/winprops.exe: tests/winprops.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -lshell32 -lole32 -luser32 -luuid

# The Windows Steam client's sign-in imports (imagehlp certificates, RegDeleteTree, the event log, WSASendMsg, shutdown
# reasons, touch injection, SHOpenWithDialog, RtlCaptureStackBackTrace, ...) and CreateProcess of a 32-bit program
# (build/hello32.exe, built for i386, is refused with ERROR_BAD_EXE_FORMAT).
build/client_imports.exe: tests/client_imports.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -D_WIN32_WINNT=0x0A00 -o $@ $< -limagehlp -lws2_32 -ladvapi32 -lshell32 -lole32 -luser32
build/hello32.exe: tests/hello32.c
	@mkdir -p build
	i686-w64-mingw32-gcc -O1 -o $@ $<

# The clipboard on a pasteboard of the test's own (src/clipboard.m).
build/clipboard.exe: tests/clipboard.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -luser32

# Input through child windows (tests/input_route_check.py drives it through Command Clips).
build/input_route.exe: tests/input_route.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -limm32 -lgdi32

# GetExtendedTcpTable: a loopback connection's rows with this process as their owner (src/tcptable.c).
build/tcptable.exe: tests/tcptable.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -liphlpapi -lws2_32

# WSAEventSelect's network events and their error codes, as Chromium's sockets use them (src/net.c).
build/net_events.exe: tests/net_events.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $< -lws2_32

build/winhttp.exe: tests/winhttp.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lwinhttp -lws2_32

build/winhttp_proxy.exe: tests/winhttp_proxy.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lwinhttp -lws2_32

build/iphlp.exe: tests/iphlp.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -liphlpapi -lws2_32

build/winsock_nsp.exe: tests/winsock_nsp.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lws2_32

build/midi.exe: tests/midi.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lwinmm

# userenv, winspool.drv, dhcpcsvc, secur32, oleaut32 by ordinal (src/sysdlls.c); dbghelp's stack walk and symbols (src/dbghelp.c).
build/sysdlls.exe: tests/sysdlls.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -luserenv -lwinspool -ldhcpcsvc -lsecur32 -liphlpapi -loleaut32

# IsOS, downlevel API sets, touch and pointer input, RegNotifyChangeKeyValue, NtQuerySection (src/osinfo.c, pointer.c,
# regnotify.c, section.c): what the Windows Steam client's steamwebhelper stopped at.
build/webhelper_apis.exe: tests/webhelper_apis.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lgdi32

# TLS expansion slots, GetClassWord(GCW_ATOM), WindowFromPoint, WM_WINDOWPOSCHANGING/CHANGED (src/kernel32.c, client.c,
# user32.c): what the Windows Steam client's steam.exe needed past its Steam Service Error box.
build/steam_client_ui.exe: tests/steam_client_ui.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/skyrim_preset.exe: tests/skyrim_preset.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# DuplicateHandle between processes both ways: pipe ends and events taken from and given to another process
# (src/handlexfer.c): Steam's process pipes.
build/handle_xfer.exe: tests/handle_xfer.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# OpenThread by ID for any running thread (the main thread; one whose CreateThread handle was closed) (src/sync.c):
# Valve's tier0 freed the data of Steam's main thread when it could not open it.
build/open_thread.exe: tests/open_thread.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# version.dll (src/version.c): a file's version resource (this test's own, made-up: tests/version_info.rc), a runtime
# DLL's made-up one, VerQueryValueA/W. Chromium (Steam's web helper) stopped when kernel32.dll had none.
build/version_info_res.o: tests/version_info.rc
	@mkdir -p build
	x86_64-w64-mingw32-windres -i $< -o $@
build/version_info.exe: tests/version_info.c build/version_info_res.o
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< build/version_info_res.o -lversion

# What a file mapping handle may do (src/sync.c, src/files.c): no more access through DuplicateHandle than its source,
# views by access. Chromium's read-only shared memory check (Steam's web helper).
build/section_access.exe: tests/section_access.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/dbghelp.exe: tests/dbghelp.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ldbghelp

# crypt32/wintrust with made-up certificates (tests/crypt32_certs.sh made them) and DPAPI
build/crypt32.exe: tests/crypt32.c tests/crypt32_certs.h
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lcrypt32 -lwintrust

build/directinput.exe: tests/directinput.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ldinput8 -ldxguid

# MSVC-ABI test programs: compiled by clang for x86_64-pc-windows-msvc, linked by MinGW's linker against import
# libraries of this runtime's DLLs, without any C runtime.
MSVCCC = clang -target x86_64-pc-windows-msvc -O1 -fexceptions -fcxx-exceptions
build/libvcruntime140.a: tests/msvc/vcruntime140.def
	@mkdir -p build
	x86_64-w64-mingw32-dlltool -d $< -l $@ -m i386:x86-64

build/msvc_eh.exe: tests/msvc_eh.cpp tests/msvc/start.c build/libvcruntime140.a
	$(MSVCCC) -c tests/msvc_eh.cpp -o build/msvc_eh.obj
	$(MSVCCC) -c tests/msvc/start.c -o build/msvc_start.obj
	$(MINGW) -nostdlib -e mainCRTStartup -o $@ build/msvc_eh.obj build/msvc_start.obj -Lbuild -lvcruntime140 -lkernel32 -lucrtbase

build/com.exe: tests/com.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lole32 -loleaut32 -luuid

build/msxml.exe: tests/msxml.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lole32 -loleaut32 -luuid

build/vxcom.dll: tests/vxcom.c
	@mkdir -p build
	$(MINGW) -O1 -shared -o $@ $< -luuid

build/iocp.exe: tests/iocp.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# What ANGLE asks of the system before it makes an EGL display on Direct3D 11 (tests/egl_host.c).
build/egl_host.exe: tests/egl_host.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d11 -ldxgi -ldxguid -luuid -lgdi32

build/gl.exe: tests/gl.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lopengl32 -lgdi32

build/d3d11.exe: tests/d3d11.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d11 -ldxgi -ldxguid -luuid

# The Steam bridge against the Steam client running on the Mac (VXRT_STEAM_BRIDGE=1 build/vxrt build/steam.exe;
# not part of make check, which must not depend on Steam).
build/steam.exe: tests/steam.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/drawbench.exe: tests/drawbench.c tests/shaders/*.h
	@mkdir -p build
	$(MINGW) -O2 -Itests -o $@ $<  -ld3d11 -ldxgi -ldxguid -luuid

# The translator (TRANSLATOR.md) is native ARM64 code: its tools build for this Mac, not for Rosetta.
HOSTCC = clang -O2 -Wall -Wextra
build/x86dec_test: translator/x86dec.c translator/x86dec.h translator/x86dec_test.c
	@mkdir -p build
	$(HOSTCC) translator/x86dec.c translator/x86dec_test.c -o $@
# llvm-objdump -d --no-show-raw-insn <pe> | build/x86dec_check <pe>: the decoder against LLVM on a real binary.
build/x86dec_check: translator/x86dec.c translator/x86dec.h translator/x86dec_check.c
	@mkdir -p build
	$(HOSTCC) translator/x86dec.c translator/x86dec_check.c -o $@

# The differential test (TRANSLATOR.md): ref_x86 runs instructions for real under Rosetta 2, difftest translates them
# and compares. `make translator-check` runs 3000 cases per form; make check a quick 200.
build/ref_x86: translator/diff/ref_x86.c translator/diff/difftest.h
	@mkdir -p build
	$(CC) -arch x86_64 -O1 -Wall -o $@ translator/diff/ref_x86.c
build/difftest: build/guest.o translator/vcpu.c translator/vcpu.h translator/diff/difftest.c translator/diff/difftest.h translator/xlat.c translator/xlat_sse.inc translator/xlat.h translator/a64.h translator/x86dec.c translator/x86dec.h translator/x87.c translator/x87.h translator/engine.c translator/engine.h translator/cpuid_table.h
	@mkdir -p build
	$(HOSTCC) -Wno-missing-field-initializers translator/x86dec.c translator/xlat.c translator/x87.c translator/engine.c translator/vcpu.c translator/diff/difftest.c build/guest.o -framework Hypervisor -o $@
	codesign -s - -f --entitlements translator/hypervisor.entitlements $@
# translator coverage over the installed games' PEs (every function in .pdata): `make coverage`
build/coverage: translator/cpuid_table.h translator/coverage.c translator/xlat.c translator/xlat_sse.inc translator/xlat.h translator/a64.h translator/x86dec.c translator/x86dec.h translator/x87.c translator/x87.h
	@mkdir -p build
	$(HOSTCC) -Wno-missing-field-initializers -Itranslator translator/coverage.c translator/x86dec.c translator/xlat.c translator/x87.c -o $@
# COVERAGE_ROOT=<a folder of installed games' steamapps/common>
coverage: build/coverage
	@test -n "$(COVERAGE_ROOT)" || { echo 'coverage: set COVERAGE_ROOT=<folder holding the installed games>' >&2; exit 2; }
	python3 translator/coverage.py build/coverage $(COVERAGE_ROOT)
# the engine against Rosetta 2 and native ARM64 on the same kernels: `make xlat-bench`
BENCH_X86 = -arch x86_64 -O2 -fno-stack-protector -ffreestanding -fno-builtin -fno-vectorize
build/bench_kernels_x86.o: translator/bench/kernels.c
	@mkdir -p build
	$(CC) $(BENCH_X86) -c $< -o $@
build/bench_image: build/bench_kernels_x86.o
	ld -arch x86_64 -preload -e _start -segaddr __TEXT 0x500000000 $< -o $@
build/bench_rosetta: build/bench_kernels_x86.o translator/bench/rosetta_main.c
	$(CC) -arch x86_64 -O2 translator/bench/rosetta_main.c build/bench_kernels_x86.o -o $@
build/bench_native: translator/bench/kernels.c translator/bench/rosetta_main.c
	$(CC) -arch arm64 -O2 -fno-stack-protector -fno-builtin -fno-vectorize translator/bench/rosetta_main.c translator/bench/kernels.c -o $@
build/bench: build/guest.o translator/bench/bench.c translator/vcpu.c translator/vcpu.h translator/engine.c translator/engine.h translator/xlat.c translator/xlat_sse.inc translator/xlat.h translator/a64.h translator/x86dec.c translator/x87.c translator/cpuid_table.h
	$(HOSTCC) -Wno-missing-field-initializers -Itranslator translator/bench/bench.c translator/engine.c translator/vcpu.c translator/xlat.c translator/x87.c translator/x86dec.c build/guest.o -framework Hypervisor -o $@
	codesign -s - -f --entitlements translator/hypervisor.entitlements $@
xlat-bench: build/bench build/bench_image build/bench_rosetta build/bench_native
	@echo "== Rosetta 2"; build/bench_rosetta 5
	@echo "== VXRuntime engine"; build/bench build/bench_image 5 0
	@echo "== VXRuntime engine, ordered accesses (in-process, no TSO)"; build/bench build/bench_image 5 1
	@echo "== native ARM64"; build/bench_native 5
# x87 transcendentals against exact values (slow: decimal arithmetic): `make x87-exact`
build/x87_ref: translator/diff/x87_ref.c
	@mkdir -p build
	$(CC) -arch x86_64 -O1 -Wall -o $@ translator/diff/x87_ref.c
build/x87_ours: translator/diff/x87_ours.c translator/x87.c translator/x87.h translator/xlat.h
	@mkdir -p build
	$(HOSTCC) -O1 -Wall -Itranslator -o $@ translator/diff/x87_ours.c translator/x87.c
x87-exact: build/x87_ref build/x87_ours
	python3 translator/diff/x87_exact.py build/x87_ref build/x87_ours 500
translator-check: build/ref_x86 build/difftest build/x86dec_test
	build/x86dec_test
	build/difftest build/ref_x86 3000
	DT_ORDERED=1 build/difftest build/ref_x86 1000    # (the ARM64 runtime's default: x86's order with LDAPR / STLR)

build/hvprobe: translator/hvprobe.c translator/hypervisor.entitlements
	@mkdir -p build
	$(HOSTCC) translator/hvprobe.c -framework Hypervisor -o $@
	codesign -s - -f --entitlements translator/hypervisor.entitlements $@

build/dxbcscan: tools/dxbcscan.m src/dxbc.c src/dxbc.h
	@mkdir -p build
	$(CC) $(CFLAGS) -fobjc-arc -o $@ tools/dxbcscan.m src/dxbc.c -framework Metal -framework Foundation

build/dxbc2msl: tools/dxbc2msl.m src/dxbc.c src/dxbc.h
	@mkdir -p build
	$(CC) $(CFLAGS) -fobjc-arc -o $@ tools/dxbc2msl.m src/dxbc.c -framework Metal

# The pixel shader variant for foveated rendering (dxbc_translate_fove): every pixel shader fixture translates to it and
# Metal compiles the result (gathers, loads, size queries and samples of 2D textures all go through its coordinate
# mapping); the plain translation of the same shader is byte for byte what it was; a vertex shader has no such variant.
.PHONY: fove-variant-check
fove-variant-check: build/dxbc2msl
	@for s in color_ps features_ps math_ps tex_ps unbound_ps; do \
	  build/dxbc2msl tests/shaders/$$s.dxbc > build/fove-check.base.msl 2>/dev/null || { echo "fove-variant-check: $$s does not translate" >&2; exit 1; }; \
	  build/dxbc2msl -fove tests/shaders/$$s.dxbc > build/fove-check.fove.msl 2> build/fove-check.err || { cat build/fove-check.err >&2; echo "fove-variant-check: $$s has no compiling variant" >&2; exit 1; }; \
	  build/dxbc2msl -fove-far tests/shaders/$$s.dxbc > /dev/null 2> build/fove-check.err || { cat build/fove-check.err >&2; echo "fove-variant-check: $$s has no compiling far variant" >&2; exit 1; }; \
	  grep -q 'constant VxFove &vx_fove' build/fove-check.fove.msl || { echo "fove-variant-check: $$s: the variant takes no VxFove" >&2; exit 1; }; \
	  ! grep -q 'vx_fove' build/fove-check.base.msl || { echo "fove-variant-check: $$s: the plain translation mentions vx_fove" >&2; exit 1; }; \
	done
	@build/dxbc2msl -fove tests/shaders/tex_ps.dxbc 2>/dev/null | grep -q 'VX_FOVE_UV(0, ' || { echo 'fove-variant-check: tex_ps samples t0 without the mapping' >&2; exit 1; }
	@! build/dxbc2msl -fove tests/shaders/color_vs.dxbc > /dev/null 2>&1 || { echo 'fove-variant-check: a vertex shader got a variant' >&2; exit 1; }
	@echo 'fove variant: ok'
check: fove-variant-check

# The Direct3D 11 replayer (tools/d3d11_replay.m): plays a VXRT_D3D11_CAPTURE stream on this checkout's Direct3D 11
# (linked in, native ARM64, no program and no translator; the thunk includes are empty here).
REPLAY_D3D_SRC = src/shader_cache.m src/dither_source.m src/d3d11.m src/d3d11_draw.m src/d3d11_shared.m src/d3d11_capture.m src/d3d11on12.m src/dxgi.m src/dxbc.c src/d3d_format.c src/gpu_ir.c src/gpu_ir_msl.c src/gpu_ir_metal.m
build/vxrt-d3d11-replay: tools/d3d11_replay.m tools/d3d11_replay_stubs.c $(REPLAY_D3D_SRC) src/d3d11_capture.h src/d3d_common.h src/d3d_tables.h src/dxbc.h src/gpu_ir.h src/gpu_ir_msl.h src/gpu_ir_metal.h src/vx.h src/ui.h
	@mkdir -p build/d3d11-replay/thunks
	@for f in $(notdir $(REPLAY_D3D_SRC)); do : > build/d3d11-replay/thunks/$$f.inc; done
	$(CC) -arch arm64 -O1 -g -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -mmacosx-version-min=14.0 -Ibuild/d3d11-replay -Isrc -Ithird_party/vulkan -fobjc-arc \
	  -o $@ tools/d3d11_replay.m tools/d3d11_replay_stubs.c $(REPLAY_D3D_SRC) -framework Foundation -framework Metal -framework MetalFX -framework QuartzCore \
	  -framework CoreGraphics -framework ImageIO -framework IOSurface -framework Cocoa

# The offline shader manifest tool (tools/shader_manifest.m; run by ../tools/shader_manifest_build): the translator and the
# runtime's own shader cache writer, so the sources and keys it makes are the ones a game run makes.
build/vxrt-shader-manifest: tools/shader_manifest.m src/shader_cache.m src/dither_source.m src/dxbc.c src/dxbc.h src/d3d_common.h src/vx.h
	@mkdir -p build/shader-manifest/thunks
	@for f in shader_cache.m dxbc.c; do : > build/shader-manifest/thunks/$$f.inc; done
	$(CC) -arch arm64 -O1 -g -Wall -Wextra -Wno-unused-parameter -Wno-missing-field-initializers -mmacosx-version-min=14.0 -Ibuild/shader-manifest -Isrc -fobjc-arc \
	  -o $@ tools/shader_manifest.m src/shader_cache.m src/dither_source.m src/dxbc.c -framework Foundation -framework Metal

# DXIL (Shader Model 6, Direct3D 12): src/dxil.c reads the container and its LLVM bitcode.
build/dxildump: tools/dxildump.c src/dxil.c src/dxil.h
	@mkdir -p build
	$(CC) $(CFLAGS) -o $@ tools/dxildump.c src/dxil.c

# DXIL -> Metal Shading Language (src/dxil_msl.c): translated and compiled (dxil2msl), compute shaders run and checked (dxilrun).
build/dxil2msl: tools/dxil2msl.m src/dxil_msl.c src/dxil_msl.h src/dxil.c src/dxil.h
	@mkdir -p build
	$(CC) -O1 -g -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=14.0 -fobjc-arc -o $@ tools/dxil2msl.m src/dxil_msl.c src/dxil.c -framework Metal -framework Foundation

build/dxilrun: tools/dxilrun.m src/dxil_msl.c src/dxil_msl.h src/dxil.c src/dxil.h
	@mkdir -p build
	$(CC) -O1 -g -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=14.0 -fobjc-arc -o $@ tools/dxilrun.m src/dxil_msl.c src/dxil.c -framework Metal -framework Foundation

build/dxil_msl_test: src/dxil_msl.c src/dxil_msl.h src/dxil.c src/dxil.h tests/dxil_msl.c tests/shaders12/bindless_ps.dxil tests/shaders12/samplegrad_ps.dxil tests/shaders12/cmp_ps.dxil tests/shaders12/sum_cs.dxil
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/dxil_msl.c src/dxil.c tests/dxil_msl.c

build/dxil_ir_test.o: tests/dxil_ir.c src/dxil_ir.h src/dxil_msl.h src/gpu_ir.h src/gpu_ir_msl.h src/gpu_ir_metal.h
	@mkdir -p build
	$(HOSTCC) -Isrc -c -o $@ tests/dxil_ir.c

build/dxil_ir_test: src/dxil_ir.c src/dxil_ir.h src/dxil_msl.c src/dxil_msl.h src/dxil.c src/dxil.h src/gpu_ir.c src/gpu_ir.h src/gpu_ir_msl.c src/gpu_ir_msl.h src/gpu_ir_metal.m src/gpu_ir_metal.h build/dxil_ir_test.o tests/shaders12/typed_buffer_cs.dxil tests/shaders12/typed_sint_buffer_cs.dxil tests/shaders12/typed_float_buffer_cs.dxil tests/shaders12/texture_dimensions_cs.dxil tests/shaders12/texture_dimensions_msaa_cs.dxil tests/shaders12/texture_load_msaa_cs.dxil tests/shaders12/texload_bounds_cs.dxil tests/shaders12/texload_array_bounds_cs.dxil tests/shaders12/texload_sint_bounds_cs.dxil tests/shaders12/texload_array_sint_bounds_cs.dxil tests/shaders12/texload_float_bounds_cs.dxil tests/shaders12/signed_conversion_cs.dxil tests/shaders12/integer_minmax_buffer_cs.dxil tests/shaders12/integer_mad_buffer_cs.dxil tests/shaders12/float_mad_buffer_cs.dxil tests/shaders12/float_minmax_buffer_cs.dxil tests/shaders12/wave_ops_partial_cs.dxil tests/shaders12/samplegrad_ps.dxil
	@mkdir -p build
	$(HOSTCC) -fobjc-arc -Isrc -o $@ build/dxil_ir_test.o src/dxil_ir.c src/dxil_msl.c src/dxil.c src/gpu_ir.c src/gpu_ir_msl.c src/gpu_ir_metal.m -framework Metal -framework Foundation

build/dxil_core_compute.metal: build/dxil_ir_test
	build/dxil_ir_test --write-core-compute $@

build/dxil_core_compute.air: build/dxil_core_compute.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_wave_queries.metal: build/dxil_ir_test
	build/dxil_ir_test --write-common-wave-queries $@

build/dxil_wave_queries.air: build/dxil_wave_queries.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_bit_intrinsics.metal: build/dxil_ir_test
	build/dxil_ir_test --write-bit-intrinsics $@

build/dxil_bit_intrinsics.air: build/dxil_bit_intrinsics.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_fragment_discard.metal: build/dxil_ir_test
	build/dxil_ir_test --write-fragment-discard $@

build/dxil_fragment_discard.air: build/dxil_fragment_discard.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_target0_fragment.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-target0 $@

build/dxil_target0_fragment.air: build/dxil_target0_fragment.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_vertex_position.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-vertex-position $@

build/dxil_vertex_position.air: build/dxil_vertex_position.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_vertex_input.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-vertex-input $@

build/dxil_vertex_input.air: build/dxil_vertex_input.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_vertex_system_values.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-vertex-system-values $@

build/dxil_vertex_system_values.air: build/dxil_vertex_system_values.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_typed_buffer.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-typed-buffer $@

build/dxil_typed_buffer.air: build/dxil_typed_buffer.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_ir_raw_buffer_load.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-raw-buffer-common $@

build/dxil_ir_raw_buffer_load.air: build/dxil_ir_raw_buffer_load.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_ir_byteaddress_load_lanes.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil tests/shaders12/typed_float_buffer_cs.dxil
	build/dxil_ir_test --write-byteaddress-load-lanes $@

build/dxil_ir_byteaddress_load_lanes.air: build/dxil_ir_byteaddress_load_lanes.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_typed_sint_buffer.metal: build/dxil_ir_test tests/shaders12/typed_sint_buffer_cs.dxil
	build/dxil_ir_test --write-typed-sint-buffer $@

build/dxil_typed_sint_buffer.air: build/dxil_typed_sint_buffer.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_typed_float_buffer.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-typed-float-buffer $@

build/dxil_typed_float_buffer.air: build/dxil_typed_float_buffer.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_signed_conversions.metal: build/dxil_ir_test tests/shaders12/signed_conversion_cs.dxil
	build/dxil_ir_test --write-signed-conversions $@

build/dxil_signed_conversions.air: build/dxil_signed_conversions.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_typed_float_real.metal: build/dxil_ir_test tests/shaders12/typed_float_buffer_cs.dxil
	build/dxil_ir_test --write-typed-float-dxil $@

build/dxil_typed_float_real.air: build/dxil_typed_float_real.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_dimensions.metal: build/dxil_ir_test tests/shaders12/texture_dimensions_cs.dxil
	build/dxil_ir_test --write-texture-dimensions $@

build/dxil_texture_dimensions.air: build/dxil_texture_dimensions.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_dimensions_lod1.metal: build/dxil_ir_test tests/shaders12/texture_dimensions_cs.dxil
	build/dxil_ir_test --write-texture-dimensions-lod1 $@

build/dxil_texture_dimensions_lod1.air: build/dxil_texture_dimensions_lod1.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_dimensions_array.metal: build/dxil_ir_test tests/shaders12/texture_dimensions_cs.dxil
	build/dxil_ir_test --write-texture-dimensions-array $@

build/dxil_texture_dimensions_array.air: build/dxil_texture_dimensions_array.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_dimensions_msaa.metal: build/dxil_ir_test tests/shaders12/texture_dimensions_msaa_cs.dxil
	build/dxil_ir_test --write-texture-dimensions-msaa $@

build/dxil_texture_dimensions_msaa.air: build/dxil_texture_dimensions_msaa.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_msaa.metal: build/dxil_ir_test tests/shaders12/texture_load_msaa_cs.dxil
	build/dxil_ir_test --write-texture-load-msaa $@

build/dxil_texture_load_msaa.air: build/dxil_texture_load_msaa.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_msaa_array.metal: build/dxil_ir_test tests/shaders12/texture_load_msaa_cs.dxil
	build/dxil_ir_test --write-texture-load-msaa-array $@

build/dxil_texture_load_msaa_array.air: build/dxil_texture_load_msaa_array.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load.metal: build/dxil_ir_test tests/shaders12/texload_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load $@

build/dxil_texture_load.air: build/dxil_texture_load.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_array.metal: build/dxil_ir_test tests/shaders12/texload_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-array $@

build/dxil_texture_load_array.air: build/dxil_texture_load_array.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_array_dxil.metal: build/dxil_ir_test tests/shaders12/texload_array_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-array-dxil $@

build/dxil_texture_load_array_dxil.air: build/dxil_texture_load_array_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_sint_dxil.metal: build/dxil_ir_test tests/shaders12/texload_sint_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-sint-dxil $@

build/dxil_texture_load_sint_dxil.air: build/dxil_texture_load_sint_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_array_sint_dxil.metal: build/dxil_ir_test tests/shaders12/texload_array_sint_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-array-sint-dxil $@

build/dxil_texture_load_array_sint_dxil.air: build/dxil_texture_load_array_sint_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_float_dxil.metal: build/dxil_ir_test tests/shaders12/texload_float_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-float-dxil $@

build/dxil_texture_load_float_dxil.air: build/dxil_texture_load_float_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_float_channel_dxil.metal: build/dxil_ir_test tests/shaders12/texload_float_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-float-channel-dxil $@

build/dxil_texture_load_float_channel_dxil.air: build/dxil_texture_load_float_channel_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_float_channel_z_dxil.metal: build/dxil_ir_test tests/shaders12/texload_float_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-float-channel-z-dxil $@

build/dxil_texture_load_float_channel_z_dxil.air: build/dxil_texture_load_float_channel_z_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_float_channel_w_dxil.metal: build/dxil_ir_test tests/shaders12/texload_float_bounds_cs.dxil
	build/dxil_ir_test --write-texture-load-float-channel-w-dxil $@

build/dxil_texture_load_float_channel_w_dxil.air: build/dxil_texture_load_float_channel_w_dxil.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_mapping.metal: build/dxil_ir_test tests/shaders12/texload_float_bounds_cs.dxil
	build/dxil_ir_test --write-direct-texture-load-mapping $@

build/dxil_texture_load_mapping.air: build/dxil_texture_load_mapping.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_mapping_uint.metal: build/dxil_ir_test tests/shaders12/texload_bounds_cs.dxil
	build/dxil_ir_test --write-direct-texture-load-mapping-uint $@

build/dxil_texture_load_mapping_uint.air: build/dxil_texture_load_mapping_uint.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_texture_load_mapping_sint.metal: build/dxil_ir_test tests/shaders12/texload_sint_bounds_cs.dxil
	build/dxil_ir_test --write-direct-texture-load-mapping-sint $@

build/dxil_texture_load_mapping_sint.air: build/dxil_texture_load_mapping_sint.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_typed_buffer_load.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-direct-typed-buffer-mapping $@

build/dxil_typed_buffer_load.air: build/dxil_typed_buffer_load.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_typed_buffer_texture_load.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-direct-typed-buffer-texture-load-mapping $@

build/dxil_typed_buffer_texture_load.air: build/dxil_typed_buffer_texture_load.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_raw_buffer_load.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-direct-raw-buffer-mapping $@

build/dxil_raw_buffer_load.air: build/dxil_raw_buffer_load.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_structured_buffer_load.metal: build/dxil_ir_test tests/shaders12/typed_buffer_cs.dxil
	build/dxil_ir_test --write-direct-structured-buffer-mapping $@

build/dxil_structured_buffer_load.air: build/dxil_structured_buffer_load.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_derivative_modes.metal: build/dxil_ir_test tests/shaders12/samplegrad_ps.dxil
	build/dxil_ir_test --write-derivative-modes $@

build/dxil_derivative_modes.air: build/dxil_derivative_modes.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_unary_intrinsics.metal: build/dxil_ir_test
	build/dxil_ir_test --write-unary-intrinsics $@

build/dxil_unary_intrinsics.air: build/dxil_unary_intrinsics.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_integer_minmax.metal: build/dxil_ir_test tests/shaders12/integer_minmax_buffer_cs.dxil
	build/dxil_ir_test --write-integer-minmax $@

build/dxil_integer_minmax.air: build/dxil_integer_minmax.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_integer_mad.metal: build/dxil_ir_test tests/shaders12/integer_mad_buffer_cs.dxil
	build/dxil_ir_test --write-integer-mad $@

build/dxil_integer_mad.air: build/dxil_integer_mad.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_vector_integer_mad.metal: build/dxil_ir_test
	build/dxil_ir_test --check-vector-integer-mad $@

build/dxil_vector_integer_mad.air: build/dxil_vector_integer_mad.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_float_mad.metal: build/dxil_ir_test tests/shaders12/float_mad_buffer_cs.dxil
	build/dxil_ir_test --write-float-mad $@

build/dxil_float_mad.air: build/dxil_float_mad.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_float_minmax.metal: build/dxil_ir_test tests/shaders12/float_minmax_buffer_cs.dxil
	build/dxil_ir_test --write-float-minmax $@

build/dxil_float_minmax.air: build/dxil_float_minmax.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_atomic_add.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-atomic-add $@

build/dxil_atomic_add.air: build/dxil_atomic_add.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_atomic_ops.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-atomic-ops $@

build/dxil_atomic_ops.air: build/dxil_atomic_ops.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxil_atomic_compare_exchange.metal: build/dxil_ir_test
	build/dxil_ir_test --write-dxil-atomic-compare-exchange $@

build/dxil_atomic_compare_exchange.air: build/dxil_atomic_compare_exchange.metal
	xcrun -sdk macosx metal -c $< -o $@

build/dxc.exe: tools/dxc.cpp
	@mkdir -p build
	$(MINGWXX) -O1 -static -o $@ $<

build/draw.exe: tests/draw.c tests/shaders/*.h
	@mkdir -p build
	$(MINGW) -O1 -Itests -o $@ $< -ld3d11 -ldxgi -ldxguid -luuid -lm

build/d3d11_capture.exe: tests/d3d11_capture.c tests/shaders/*.h
	@mkdir -p build
	$(MINGW) -O1 -Itests -o $@ $< -ld3d11 -ldxgi -ldxguid -luuid -lgdi32

build/compute.exe: tests/compute.c tests/shaders/*.h
	@mkdir -p build
	$(MINGW) -O1 -Itests -o $@ $< -ld3d11 -ldxguid -luuid -lm

# Vulkan from a Windows program: an import library of this runtime's vulkan-1.dll (every command it exports, as the
# Vulkan SDK's vulkan-1.lib names them), and a program linked against it that draws, reads back and presents.
build/vulkan-1.def: build/vxrt
	@mkdir -p build
	(echo "LIBRARY vulkan-1.dll"; echo "EXPORTS"; build/vxrt --list-exports | awk '$$1=="vulkan-1.dll" { print "    " $$2 }') > $@

build/libvulkan-1.a: build/vulkan-1.def
	x86_64-w64-mingw32-dlltool -d $< -l $@ -m i386:x86-64

build/vulkan_shaders.exe: tests/vulkan_shaders.c $(wildcard tests/vulkan_shaders/*.h) build/libvulkan-1.a third_party/vulkan/vulkan/vulkan_core.h
	$(MINGW) -O1 -Wall -Ithird_party/vulkan -o $@ $< -Lbuild -lvulkan-1

# The SPIR-V of tests/vulkan_shaders/* is committed (as C arrays): after changing a shader there, run this (needs
# glslang); the tests themselves need no shader compiler.
vulkan-test-shaders:
	cd tests/vulkan_shaders && for f in *.comp *.vert *.frag *.geom *.tesc *.tese; do \
		glslang -V --target-env vulkan1.2 --vn spv_$$(echo $$f | tr . _) -o $$f.h $$f > /dev/null || exit 1; done

build/vulkan_features.exe: tests/vulkan_features.c build/libvulkan-1.a third_party/vulkan/vulkan/vulkan_core.h
	$(MINGW) -O1 -Wall -Ithird_party/vulkan -o $@ $< -Lbuild -lvulkan-1

build/vulkan_win.exe: tests/vulkan_win.c src/vx_vulkan.h build/libvulkan-1.a build/vulkan_spirv_vertex_fixture.spv build/vulkan_spirv_fragment_fixture.spv build/vulkan_spirv_uniform_vertex_fixture.spv build/vulkan_spirv_uniform_fragment_fixture.spv
	$(MINGW) -O1 -Wall -o $@ $< -Lbuild -lvulkan-1

build/d3d12.exe: tests/d3d12.c tests/shaders12/sum_cs.dxil tests/shaders12/tri_vs.dxil tests/shaders12/tri_ps.dxil tests/shaders12/cmp_ps.dxil tests/shaders12/gather_ps.dxil tests/shaders12/gather_cmp_ps.dxil tests/shaders12/dim_ps.dxil tests/shaders12/dim1da_ps.dxil tests/shaders12/typed_buffer_cs.dxil tests/shaders12/typed_sint_buffer_cs.dxil tests/shaders12/integer_minmax_buffer_cs.dxil tests/shaders12/integer_mad_buffer_cs.dxil tests/shaders12/float_mad_buffer_cs.dxil tests/shaders12/float_minmax_buffer_cs.dxil tests/shaders12/signed_conversion_cs.dxil tests/shaders12/typed_float_buffer_cs.dxil tests/shaders12/texture_dimensions_cs.dxil tests/shaders12/texture_dimensions_msaa_cs.dxil tests/shaders12/texture_load_msaa_cs.dxil tests/shaders12/atomic_resources_cs.dxil tests/shaders12/texload_bounds_cs.dxil tests/shaders12/texload_array_bounds_cs.dxil tests/shaders12/texload_sint_bounds_cs.dxil tests/shaders12/texload_array_sint_bounds_cs.dxil tests/shaders12/texload_float_bounds_cs.dxil tests/shaders12/wave_ops_cs.dxil tests/shaders12/wave_ops_partial_cs.dxil tests/shaders12/half_ops_cs.dxil
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d12 -ldxgi -lm

build/d3d12_engine.exe: tests/d3d12_engine.c tests/shaders12/tri_vs.dxil tests/shaders12/tri_ps.dxil tests/shaders12/sum_cs.dxil
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d12 -ldxgi

build/d3d12_fxc.exe: tests/d3d12_fxc.c tests/shaders12/tess_vs.dxil tests/shaders12/tess_hs.dxil tests/shaders12/tess_ds.dxil tests/shaders12/passcolor_vs.dxil tests/shaders12/quad_gs.dxil tests/shaders12/passcolor_ps.dxil tests/shaders/tex_vs.dxbc tests/shaders/tex_ps.dxbc tests/shaders/sum_cs.dxbc tests/shaders/append_cs.dxbc tests/shaders/color_vs.dxbc tests/shaders/quad_gs.dxbc tests/shaders/color_ps.dxbc
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d12

build/d3d11on12.exe: tests/d3d11on12.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d12 -ld3d11

build/d3d12_view_test: src/d3d12_view.h src/gpu_ir.h tests/d3d12_view.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ tests/d3d12_view.c

build/d3d_format_test: src/d3d_format.c src/d3d_format.h tests/d3d_format.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ tests/d3d_format.c src/d3d_format.c

build/input.exe: tests/input.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lxinput
build/xinput_script.exe: tests/xinput_script.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lxinput

build/audio.exe: tests/audio.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lole32 -luuid -lm

build/xaudio2.exe: tests/xaudio2.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lxaudio2_9 -lm

build/xaudio2_fx.exe: tests/xaudio2_fx.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -lxaudio2_9 -lole32 -luuid -lm

build/xaudio2_reverb_test: tests/xaudio2_reverb_test.c src/xaudio2_reverb.h
	@mkdir -p build
	$(HOSTCC) -O2 -Isrc -o $@ tests/xaudio2_reverb_test.c -lm

build/xaudio2_27.exe: tests/xaudio2_27.c tests/wma/m22_24k_packets.h
	@mkdir -p build
	$(MINGW) -O1 -Itests -o $@ $< -lole32 -luuid -lm

build/dwrite.exe: tests/dwrite.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ldwrite -lgdi32 -lm

# Vulkan images shared with Direct3D 11 through Win32 handles (VK_KHR_external_memory_win32).
tests: build/vulkan_external.exe
build/vulkan_external.exe: tests/vulkan_external.c build/libvulkan-1.a third_party/vulkan/vulkan/vulkan_core.h
	$(MINGW) -O1 -Wall -Ithird_party/vulkan -o $@ $< -Lbuild -lvulkan-1 -ld3d11 -ldxgi -ldxguid -luuid

build/shared.exe: tests/shared.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d11 -ldxgi -ldxguid -luuid

build/name_reuse.exe: tests/name_reuse.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/ipc.exe: tests/ipc.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/pipes.exe: tests/pipes.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/hlslc.exe: tools/hlslc.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/dllprobe.exe: tools/dllprobe.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/files.exe: tests/files.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

build/ini.exe: tests/ini.c
	@mkdir -p build
	$(MINGW) -O1 -o $@ $<

# A database engine's file calls (SQLite's documented patterns: locks near 1 GiB, OVERLAPPED offsets, a mapped
# database, a -shm file, deleting on close): src/filestate.c, src/files.c.
build/dbfiles.exe: tests/dbfiles.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

# A self-updating program's file calls (Steam's bootstrapper): seeking before the start of a file, ...: src/files.c.
build/updater_files.exe: tests/updater_files.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

# A process ending while it holds the lock of a named object's shared state: the next one takes it over (src/shlock.c).
build/shlock.exe: tests/shlock.c
	@mkdir -p build
	$(MINGW) -O1 -Wall -o $@ $<

build/vxdll.dll: tests/vxdll.cpp
	@mkdir -p build
	$(MINGWXX) -O1 -shared -static -o $@ $< -Wl,--out-implib,build/libvxdll.a

build/dll_test.exe: tests/dll_test.cpp build/vxdll.dll
	@mkdir -p build
	$(MINGWXX) -O1 -static -o $@ $< build/libvxdll.a

build/vxplugin.dll: tests/vxplugin.c tests/vxplugin.def
	@mkdir -p build
	$(MINGW) -O1 -shared -o $@ tests/vxplugin.c tests/vxplugin.def

# Test shaders: HLSL compiled to DXBC by a d3dcompiler DLL (Microsoft's, as games ship it) running on vxrt.
# The generated tests/shaders/*.h are kept in the repository; regenerate with
#   make shaders D3DCOMPILER='Z:\path\to\d3dcompiler_43.dll'
SHADERS = color_vs:vs_4_0 color_ps:ps_4_0 tex_vs:vs_4_0 tex_ps:ps_4_0 fullscreen_vs:vs_4_0 math_ps:ps_4_0 sum_cs:cs_5_0 atomic_cs:cs_5_0 append_cs:cs_5_0 views_cs:cs_5_0 formats_cs:cs_5_0 features_ps:ps_5_0 features_vs:vs_5_0 features_cs:cs_5_0 quad_gs:gs_4_0 bounds_cs:cs_5_0 cbounds_cs:cs_5_0 unbound_ps:ps_5_0
shaders: build/vxrt build/hlslc.exe
	@for s in $(SHADERS); do n=$${s%%:*}; p=$${s##*:}; \
	  VXRT_ROOT=build/root build/vxrt build/hlslc.exe '$(D3DCOMPILER)' tests/shaders/$$n.hlsl main $$p tests/shaders/$$n.h $$n || exit 1; done

# Shader Model 6 test shaders: HLSL compiled to DXIL by Microsoft's dxcompiler.dll running on vxrt (Chromium ships one
# beside SteamVR's vrwebhelper), with dxcompiler's own disassembly of each as the reference tools/dxil_check.py reads
# src/dxil.c's reading against. tests/shaders12/*.dxil and *.dis.txt are kept in the repository; regenerate with
#   make shaders12 DXCOMPILER='Z:\path\to\dxcompiler.dll'
SHADERS12 = color_ps:ps_6_0 tex_ps:ps_6_0 sum_cs:cs_6_0 color_vs:vs_6_0 bindless_ps:ps_6_6 tri_vs:vs_6_0 tri_ps:ps_6_0 texq_vs:vs_6_0 texq_ps:ps_6_0 cmp_ps:ps_6_0 gather_ps:ps_6_0 gather_cmp_ps:ps_6_0 dim_ps:ps_6_0 dim1da_ps:ps_6_0 vector_math_ps:ps_6_0 samplegrad_ps:ps_6_0 atomic_resources_cs:cs_6_0 texload_bounds_cs:cs_6_0 texload_array_bounds_cs:cs_6_0 texload_sint_bounds_cs:cs_6_0 texload_array_sint_bounds_cs:cs_6_0 texload_float_bounds_cs:cs_6_0 signed_conversion_cs:cs_6_0 typed_sint_buffer_cs:cs_6_0 typed_float_buffer_cs:cs_6_0 texture_dimensions_cs:cs_6_0 texture_dimensions_msaa_cs:cs_6_0 texture_load_msaa_cs:cs_6_0 integer_minmax_buffer_cs:cs_6_0 integer_mad_buffer_cs:cs_6_0 float_mad_buffer_cs:cs_6_0 float_minmax_buffer_cs:cs_6_0 wave_ops_cs:cs_6_5 wave_ops_partial_cs:cs_6_5 half_ops_cs:cs_6_2+16 sm66_misc_ps:ps_6_6+16 cmp_level_zero_cs:cs_6_0 passcolor_vs:vs_6_0 quad_gs:gs_6_0 passcolor_ps:ps_6_0 minprec_ps:ps_6_0 tess_vs:vs_6_0 tess_hs:hs_6_0 tess_ds:ds_6_0
shaders12: build/vxrt build/dxc.exe
	@for s in $(SHADERS12); do n=$${s%%:*}; p=$${s##*:}; \
	  VXRT_ROOT=build/root build/vxrt build/dxc.exe '$(DXCOMPILER)' tests/shaders12/$$n.hlsl main $$p tests/shaders12/$$n.h $$n || exit 1; \
	  VXRT_ROOT=build/root build/vxrt build/dxc.exe -dis '$(DXCOMPILER)' tests/shaders12/$$n.dxil tests/shaders12/$$n.dis.txt || exit 1; done

# Skyrim VR on the Mac dev host against the baselines in games/611670.json (tools/vxrt_run.py: tools/play_skyrim_dev.sh, strict AOT,
# evidence in runs/): minutes per scenario; needs the private inputs (local/env.sh) and no other Skyrim run. GAME=skyrim|611670.
vr-check: build/vxrt
	python3 ../tools/vxrt_run.py --baselines $(GAME)

# The tests' C: drive and registry live in build/root, not in ~/.vxrt.
build/gpu_ir_test: src/gpu_ir.c src/gpu_ir.h tests/gpu_ir.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/gpu_ir.c tests/gpu_ir.c

build/gpu_ir_metal_test: src/gpu_ir.c src/gpu_ir.h src/gpu_ir_msl.c src/gpu_ir_msl.h src/gpu_ir_metal.m src/gpu_ir_metal.h tests/gpu_ir_metal.m
	@mkdir -p build
	$(CC) $(CFLAGS) -Isrc -fobjc-arc -o $@ src/gpu_ir.c src/gpu_ir_msl.c src/gpu_ir_metal.m tests/gpu_ir_metal.m -framework Metal -framework Foundation

# SPIR-V -> common shader IR -> MSL is exercised by dispatching a storage-buffer compute kernel on Metal.
build/spirv_msl_test: src/gpu_ir.c src/gpu_ir.h src/gpu_ir_msl.c src/gpu_ir_msl.h src/gpu_ir_metal.m src/gpu_ir_metal.h src/spirv.c src/spirv.h src/spirv_ir.c src/spirv_ir.h tests/spirv_msl.m
	@mkdir -p build
	$(CC) $(CFLAGS) -Isrc -fobjc-arc -o $@ src/gpu_ir.c src/gpu_ir_msl.c src/gpu_ir_metal.m src/spirv.c src/spirv_ir.c tests/spirv_msl.m -framework Metal -framework Foundation

build/spirv_loop.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-loop $@

build/spirv_graphics_sampled_image.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-graphics-sampled-image-layout $@

build/spirv_graphics_sampled_image.air: build/spirv_graphics_sampled_image.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_graphics_sampled_image_implicit.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-graphics-sampled-image-implicit-layout $@

build/spirv_graphics_sampled_image_implicit.air: build/spirv_graphics_sampled_image_implicit.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_fragment_termination.metal: build/spirv_msl_test
	build/spirv_msl_test --write-fragment-termination $@

build/spirv_fragment_termination.air: build/spirv_fragment_termination.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_graphics_separate_image_sampler.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-graphics-separate-image-sampler-layout $@

build/spirv_graphics_separate_image_sampler.air: build/spirv_graphics_separate_image_sampler.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_graphics_separate_image_sampler_implicit.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-graphics-separate-image-sampler-implicit-layout $@

build/spirv_graphics_separate_image_sampler_implicit.air: build/spirv_graphics_separate_image_sampler_implicit.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_helper.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-helper $@

build/spirv_helper_capture.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-helper-capture $@

build/spirv_vector_classification.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-vector-classification $@

build/spirv_vector_classification.air: build/spirv_vector_classification.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_vertex_input.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-vertex-input $@

build/spirv_vertex_input.air: build/spirv_vertex_input.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_uint_vertex_input.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-uint-vertex-input $@

build/spirv_sint_vertex_input.metal: build/spirv_msl_test
	build/spirv_msl_test --emit-sint-vertex-input $@

build/spirv_uint_vertex_input.air: build/spirv_uint_vertex_input.metal
	xcrun -sdk macosx metal -c $< -o $@

build/spirv_sint_vertex_input.air: build/spirv_sint_vertex_input.metal
	xcrun -sdk macosx metal -c $< -o $@

build/vulkan_spirv_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-fixture $@

build/vulkan_spirv_vertex_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-vertex-fixture $@

build/vulkan_spirv_fragment_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-fragment-fixture $@

build/vulkan_spirv_uniform_vertex_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-uniform-vertex-fixture $@

build/vulkan_spirv_uniform_fragment_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-uniform-fragment-fixture $@

build/vulkan_spirv_graphics_sampled_image_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-sampled-image-fixture $@

build/vulkan_spirv_graphics_separate_image_sampler_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-separate-image-sampler-fixture $@

build/vulkan_spirv_graphics_sampled_image_implicit_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-sampled-image-implicit-fixture $@

build/vulkan_spirv_graphics_separate_image_sampler_implicit_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-separate-image-sampler-implicit-fixture $@

build/vulkan_spirv_uint_vertex_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-uint-vertex-fixture $@

build/vulkan_spirv_sint_vertex_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-graphics-sint-vertex-fixture $@

build/vulkan_spirv_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-array-fixture $@

build/vulkan_spirv_dynamic_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-dynamic-array-fixture $@

build/vulkan_spirv_dynamic_storage_image_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-dynamic-storage-image-array-fixture $@

build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-dynamic-sampled-image-array-fixture $@

build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-dynamic-separate-image-sampler-array-fixture $@

build/vulkan_spirv_dynamic_nonuniform_sampled_image_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-nonuniform-sampled-image-array-fixture $@

build/vulkan_spirv_uniform_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-uniform-fixture $@

build/vulkan_spirv_push_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-push-fixture $@

build/vulkan_spirv_storage_image_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-storage-image-fixture $@

build/vulkan_spirv_sampled_image_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-sampled-image-fixture $@

build/vulkan_spirv_image_size_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-image-size-fixture $@

build/vulkan_spirv_image_size_lod_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-image-size-lod-fixture $@

build/vulkan_spirv_image_size_lod1_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-image-size-lod1-fixture $@

build/vulkan_spirv_image_array_size_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-image-array-size-fixture $@

build/vulkan_spirv_image_levels_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-image-levels-fixture $@

build/vulkan_spirv_image_levels_storage_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-image-levels-storage-fixture $@

build/vulkan_spirv_atomic_add_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-atomic-add-fixture $@

build/vulkan_spirv_atomic_compare_exchange_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-atomic-compare-exchange-fixture $@

build/vulkan_spirv_atomic_rmw_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-atomic-rmw-fixture $@

build/vulkan_spirv_sampler_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-sampler-fixture $@

build/vulkan_spirv_separate_sampler_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-separate-sampler-fixture $@

build/vulkan_spirv_combined_image_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-combined-image-array-fixture $@

build/vulkan_spirv_separate_image_sampler_array_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-separate-image-sampler-array-fixture $@

build/vulkan_spirv_high_texture_fixture.spv: build/spirv_msl_test
	build/spirv_msl_test --write-high-texture-fixture $@

# Translate a compute SPIR-V module through the in-tree reader, common IR and MSL emitter.
# vkmsl: the Vulkan front end's SPIR-V -> MSL translator (src/vk_msl.c) on one shader, or as a scanner of many (--scan).
build/vkmsl: tools/vkmsl.m src/vk_msl.c src/vk_msl.h
	@mkdir -p build
	$(CC) $(CFLAGS) -Isrc -fobjc-arc -o $@ src/vk_msl.c tools/vkmsl.m -framework Metal -framework Foundation

build/spirv2msl: tools/spirv2msl.m src/gpu_ir.c src/gpu_ir.h src/gpu_ir_msl.c src/gpu_ir_msl.h src/spirv.c src/spirv.h src/spirv_ir.c src/spirv_ir.h
	@mkdir -p build
	$(CC) $(CFLAGS) -Isrc -fobjc-arc -o $@ src/gpu_ir.c src/gpu_ir_msl.c src/spirv.c src/spirv_ir.c tools/spirv2msl.m -framework Metal -framework Foundation

# SPIR-V's binary reader and CPU-only common-IR/MSL checks (no Metal device required).
build/spirv_test: src/spirv.c src/spirv.h src/spirv_ir.c src/spirv_ir.h src/gpu_ir.c src/gpu_ir.h src/gpu_ir_msl.c src/gpu_ir_msl.h tests/spirv.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/spirv.c src/spirv_ir.c src/gpu_ir.c src/gpu_ir_msl.c tests/spirv.c

# DirectInput's buffered event queue is independent from host HID enumeration and can be tested without a joystick.
build/directinput_buffer_test: src/directinput_buffer.c src/directinput_buffer.h tests/directinput_buffer.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/directinput_buffer.c tests/directinput_buffer.c

# DirectInput's standard and custom data formats can be resolved against synthetic HID inventories without hardware.
build/directinput_format_test: src/directinput_format.c src/directinput_format.h tests/directinput_format.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/directinput_format.c tests/directinput_format.c

# iphlpapi's change notifications when a change completes a request that is being cancelled or started again on the same
# OVERLAPPED: a Mac program that includes src/iphlp.c, since a real change cannot be made on demand without privileges.
build/iphlp_notify_test: tests/iphlp_notify.c src/iphlp.c src/vx.h
	@mkdir -p build
	$(CC) $(CFLAGS) -o $@ tests/iphlp_notify.c -framework CoreFoundation -framework SystemConfiguration

build/pe_test: src/pe.c src/pe.h tests/pe.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/pe.c tests/pe.c

# stereo.m's DIBR pass on the GPU (tests/stereo.m): a made-up scene, or a dumped game frame
build/stereo_test: src/stereo.m src/stereo.h tests/stereo.m
	@mkdir -p build
	$(HOSTCC) -fobjc-arc -Isrc -o $@ tests/stereo.m src/stereo.m -framework Foundation -framework Metal -framework CoreGraphics -framework ImageIO

# The warp core (src/warp_core.m: prediction from motion vectors, reprojection, stereo eyes in one warp) on synthetic
# frames; and, when the visionOS SDK is installed, the core compiled for visionOS (it must stay Metal + Foundation).
build/warp_core_test: src/warp_core.m src/warp_core.h tests/warp_core_test.m
	@mkdir -p build
	$(HOSTCC) -arch arm64 -O1 -fobjc-arc -Isrc -o $@ tests/warp_core_test.m src/warp_core.m -framework Foundation -framework Metal
# The upscale core (src/upscale_core.m: MetalFX in place of FSR2) on synthetic frames shaped as Cyberpunk's.
build/upscale_core_test: src/upscale_core.m src/upscale_core.h tests/upscale_core_test.m
	@mkdir -p build
	$(HOSTCC) -arch arm64 -O1 -fobjc-arc -Isrc -o $@ tests/upscale_core_test.m src/upscale_core.m -framework Foundation -framework Metal -framework MetalFX
check: build/warp_core_test build/upscale_core_test xros-check
xros-check: src/warp_core.m src/warp_core.h src/upscale_core.m src/upscale_core.h
	@if xcrun --sdk xros --show-sdk-path >/dev/null 2>&1; then \
	  mkdir -p build && xcrun -sdk xros clang -target arm64-apple-xros2.0 -fobjc-arc -Wall -Wextra -Werror -c -o build/warp_core_xros.o src/warp_core.m && \
	  echo "xros-check: src/warp_core.m builds for visionOS ($$(xcrun --sdk xros --show-sdk-version))" && \
	  xcrun -sdk xros clang -target arm64-apple-xros2.0 -fobjc-arc -Wall -Wextra -Werror -c -o build/upscale_core_xros.o src/upscale_core.m && \
	  echo "xros-check: src/upscale_core.m builds for visionOS (spatial scaler only: the temporal one is API_UNAVAILABLE(visionos))"; \
	else echo "xros-check: no visionOS SDK, skipped"; fi
	@if xcrun --sdk xrsimulator --show-sdk-path >/dev/null 2>&1; then \
	  mkdir -p build && xcrun -sdk xrsimulator clang -target arm64-apple-xros2.0-simulator -fobjc-arc -Wall -Wextra -Werror -c -o build/warp_core_xrsim.o src/warp_core.m && \
	  echo "xros-check: src/warp_core.m builds for the visionOS simulator ($$(xcrun --sdk xrsimulator --show-sdk-version))"; \
	else echo "xros-check: no visionOS simulator SDK, skipped"; fi
.PHONY: xros-check

build/aes_gcm_test: src/aes_gcm.c src/aes_gcm.h tests/aes_gcm.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ tests/aes_gcm.c src/aes_gcm.c

# The WMA v2 decoder (src/wmadec) on the owned vectors in tests/wma, natively.
build/wmadec_vectors: src/wmadec/wmadec.c $(WMADEC_HDR) tests/wmadec_vectors.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ tests/wmadec_vectors.c src/wmadec/wmadec.c

build/dotnet_eh_test: src/pe.c src/pe.h src/dotnet_metadata.c src/dotnet_metadata.h src/dotnet_resources.c src/dotnet_resources.h src/dotnet_baml.c src/dotnet_baml.h src/dotnet_il.c src/dotnet_il.h src/dotnet_exec.c src/dotnet_runtime.c src/dotnet_exec.h tests/dotnet_eh.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/pe.c src/dotnet_metadata.c src/dotnet_resources.c src/dotnet_baml.c src/dotnet_il.c src/dotnet_exec.c src/dotnet_runtime.c tests/dotnet_eh.c -framework CoreFoundation -framework CoreServices -licucore -lz

build/dotnet_metadata_test: src/pe.c src/pe.h src/dotnet_metadata.c src/dotnet_metadata.h src/dotnet_resources.c src/dotnet_resources.h src/dotnet_baml.c src/dotnet_baml.h src/dotnet_il.c src/dotnet_il.h src/dotnet_exec.c src/dotnet_runtime.c src/dotnet_exec.h tests/dotnet_metadata.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/pe.c src/dotnet_metadata.c src/dotnet_resources.c src/dotnet_baml.c src/dotnet_il.c src/dotnet_exec.c src/dotnet_runtime.c tests/dotnet_metadata.c -framework CoreFoundation -framework CoreServices -licucore -lz

build/dotnet_resources_test: src/dotnet_resources.c src/dotnet_resources.h tests/dotnet_resources.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/dotnet_resources.c tests/dotnet_resources.c

build/dotnet_baml_test: src/dotnet_baml.c src/dotnet_baml.h tests/dotnet_baml.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/dotnet_baml.c tests/dotnet_baml.c

build/dotnet_il_test: src/dotnet_il.c src/dotnet_il.h tests/dotnet_il.c
	@mkdir -p build
	$(HOSTCC) -Isrc -o $@ src/dotnet_il.c tests/dotnet_il.c

build/vulkan_test: src/vulkan.c src/vx_vulkan.h src/vx.h src/gpu_ir.c src/gpu_ir.h src/gpu_ir_msl.c src/gpu_ir_msl.h src/gpu_ir_metal.m src/gpu_ir_metal.h src/spirv.c src/spirv.h src/spirv_ir.c src/spirv_ir.h tests/vulkan.c build/vulkan_spirv_fixture.spv build/vulkan_spirv_vertex_fixture.spv build/vulkan_spirv_fragment_fixture.spv build/vulkan_spirv_graphics_sampled_image_fixture.spv build/vulkan_spirv_graphics_separate_image_sampler_fixture.spv build/vulkan_spirv_uint_vertex_fixture.spv build/vulkan_spirv_sint_vertex_fixture.spv build/vulkan_spirv_array_fixture.spv build/vulkan_spirv_dynamic_array_fixture.spv build/vulkan_spirv_dynamic_storage_image_array_fixture.spv build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_nonuniform_sampled_image_array_fixture.spv build/vulkan_spirv_uniform_fixture.spv build/vulkan_spirv_push_fixture.spv build/vulkan_spirv_storage_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_image_size_fixture.spv build/vulkan_spirv_image_size_lod_fixture.spv build/vulkan_spirv_image_levels_fixture.spv build/vulkan_spirv_image_levels_storage_fixture.spv build/vulkan_spirv_sampler_fixture.spv build/vulkan_spirv_separate_sampler_fixture.spv build/vulkan_spirv_combined_image_array_fixture.spv build/vulkan_spirv_separate_image_sampler_array_fixture.spv build/vulkan_spirv_high_texture_fixture.spv build/vulkan_spirv_atomic_add_fixture.spv
	@mkdir -p build
	$(HOSTCC) -DVX_VULKAN_TEST_HOOKS -Isrc -fobjc-arc -o $@ src/vulkan.c src/gpu_ir.c src/gpu_ir_msl.c src/gpu_ir_metal.m src/spirv.c src/spirv_ir.c tests/vulkan.c -framework Metal -framework Foundation -framework CoreFoundation

build/vulkan_test: build/vulkan_spirv_atomic_compare_exchange_fixture.spv build/vulkan_spirv_atomic_rmw_fixture.spv
build/vulkan_test: build/vulkan_spirv_graphics_sampled_image_implicit_fixture.spv
build/vulkan_test: build/vulkan_spirv_graphics_separate_image_sampler_implicit_fixture.spv

check: export VXRT_ROOT = build/root
check: export VXRT_NO_ACTIVATE = 1
check: build/iphlp_notify_test
check: build/vulkan_spirv_atomic_compare_exchange_fixture.spv
check: build/aes_gcm_test
check: build/stereo_test
check: build/vulkan_spirv_atomic_rmw_fixture.spv
check: build/spirv_graphics_separate_image_sampler.air
check: build/spirv_graphics_sampled_image_implicit.air
check: build/spirv_graphics_separate_image_sampler_implicit.air
check: build/dxil_texture_dimensions_array.air
check: build/dxil_texture_dimensions_msaa.air
check: build/dxil_vector_integer_mad.air
check: build/dxil_texture_load_msaa.air
check: build/dxil_texture_load_msaa_array.air
check: build/dxil_texture_load.air
check: build/dxil_texture_load_array.air
check: build/dxil_texture_load_array_dxil.air
check: build/dxil_texture_load_sint_dxil.air
check: build/dxil_texture_load_array_sint_dxil.air
check: build/dxil_texture_load_float_dxil.air
check: build/dxil_texture_load_float_channel_dxil.air
check: build/dxil_texture_load_float_channel_z_dxil.air
check: build/dxil_texture_load_float_channel_w_dxil.air
check: build/dxil_texture_load_mapping.air
check: build/dxil_texture_load_mapping_uint.air
check: build/dxil_texture_load_mapping_sint.air
check: build/dxil_typed_buffer_load.air
check: build/dxil_typed_buffer_texture_load.air
check: build/dxil_raw_buffer_load.air
check: build/dxil_ir_raw_buffer_load.air
check: build/dxil_ir_byteaddress_load_lanes.air
check: build/dxil_structured_buffer_load.air
check: build/dxil_derivative_modes.air
check: build/dxil_wave_queries.air
check: build/dxil_target0_fragment.air
check: build/dxil_vertex_position.air build/dxil_vertex_input.air build/dxil_vertex_system_values.air
check: all build/vkmsl build/x86dec_test build/x86dec_check build/ref_x86 build/difftest build/dxildump build/dxil2msl build/dxilrun build/dxil_msl_test build/dxil_ir_test build/dxil_core_compute.air build/dxil_bit_intrinsics.air build/dxil_fragment_discard.air build/dxil_typed_buffer.air build/dxil_typed_sint_buffer.air build/dxil_signed_conversions.air build/dxil_typed_float_real.air build/dxil_texture_dimensions.air build/dxil_texture_dimensions_lod1.air build/dxil_unary_intrinsics.air build/dxil_integer_minmax.air build/dxil_integer_mad.air build/dxil_float_mad.air build/dxil_float_minmax.air build/dxil_atomic_add.air build/dxil_atomic_ops.air build/dxil_atomic_compare_exchange.air build/gpu_ir_test build/gpu_ir_metal_test build/spirv_test build/spirv_msl_test build/spirv_graphics_sampled_image.air build/spirv_fragment_termination.air build/spirv_loop.metal build/spirv_helper.metal build/spirv_helper_capture.metal build/spirv_vector_classification.air build/spirv_vertex_input.air build/spirv_uint_vertex_input.air build/spirv_sint_vertex_input.air build/spirv2msl build/directinput_buffer_test build/directinput_format_test build/d3d_format_test build/pe_test build/dotnet_metadata_test build/dotnet_resources_test build/dotnet_baml_test build/dotnet_il_test build/vulkan_test build/vulkan_spirv_storage_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_image_size_fixture.spv build/vulkan_spirv_image_size_lod_fixture.spv build/vulkan_spirv_image_size_lod1_fixture.spv build/vulkan_spirv_image_array_size_fixture.spv build/vulkan_spirv_image_levels_fixture.spv build/vulkan_spirv_image_levels_storage_fixture.spv build/vulkan_spirv_sampler_fixture.spv build/vulkan_spirv_separate_sampler_fixture.spv build/vulkan_spirv_combined_image_array_fixture.spv build/vulkan_spirv_separate_image_sampler_array_fixture.spv build/vulkan_spirv_high_texture_fixture.spv build/vulkan_spirv_dynamic_array_fixture.spv build/vulkan_spirv_dynamic_storage_image_array_fixture.spv build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv build/vulkan_spirv_atomic_add_fixture.spv build/d3d12_view_test
	python3 ../tools/vxrt_games.py check
	python3 ../tests/vxrt_run_profile_test.py
	python3 ../tests/vxrt_doctor_pe_test.py
	python3 ../tools/vxrt_agents.py check
	python3 ../tests/mods_default_test.py
	python3 ../tests/mods_override_test.py
	python3 ../tests/skyrim_splits_test.py
	python3 ../tests/vxrt_build_gaps_test.py
	python3 ../tests/msvcp140_recorded_test.py
	python3 ../tests/nexus_fetch_fix_test.py
	python3 ../tests/nexus_test.py
	python3 ../tools/vxrt_tune.py --selftest
	python3 ../tools/vxrt_playtest.py --selftest
	python3 tools/vk_dispatch.py --check
	build/x86dec_test
	python3 translator/a64_check.py
	python3 tools/dxil_check.py build/dxildump tests/shaders12
	build/dxil_msl_test
	build/dxil_ir_test --check-fragment-discard
	build/dxil_ir_test --write-system-values build/dxil_system_values.metal
	xcrun -sdk macosx metal -c build/dxil_system_values.metal -o build/dxil_system_values.air
	build/dxil_msl_test --sample-mask build/dxil_sample_mask.metal
	xcrun -sdk macosx metal -c build/dxil_sample_mask.metal -o build/dxil_sample_mask.air
	build/dxil_msl_test --cube-array-min-lod build/dxil_cube_array_min_lod.metal
	xcrun -sdk macosx metal -c build/dxil_cube_array_min_lod.metal -o build/dxil_cube_array_min_lod.air
	xcrun -sdk macosx metal -D VXRT_HAS_MIN_LOD_CLAMP=1 -c build/dxil_cube_array_min_lod.metal -o build/dxil_cube_array_min_lod_supported.air
	build/dxil_msl_test --depth-cube-compare build/dxil_depth_cube_compare.metal
	xcrun -sdk macosx metal -c build/dxil_depth_cube_compare.metal -o build/dxil_depth_cube_compare.air
	xcrun -sdk macosx metal -D VXRT_HAS_MIN_LOD_CLAMP=1 -c build/dxil_depth_cube_compare.metal -o build/dxil_depth_cube_compare_supported.air
	build/dxil_msl_test --fcmp-ueq build/dxil_fcmp_ueq.metal
	xcrun -sdk macosx metal -c build/dxil_fcmp_ueq.metal -o build/dxil_fcmp_ueq.air
	build/dxil_msl_test --texture-gather build/dxil_texture_gather.metal
	xcrun -sdk macosx metal -c build/dxil_texture_gather.metal -o build/dxil_texture_gather.air
	build/dxil_msl_test build/wave_prefix_min.metal build/wave_prefix_max.metal build/wave_match_multiprefix.metal build/wave_match_pixel.metal build/wave_pixel_helpers.metal build/buffer_update_counter.metal build/dxil_atomic
	xcrun -sdk macosx metal -c build/wave_prefix_min.metal -o build/wave_prefix_min.air
	xcrun -sdk macosx metal -c build/wave_prefix_max.metal -o build/wave_prefix_max.air
	xcrun -sdk macosx metal -c build/wave_match_multiprefix.metal -o build/wave_match_multiprefix.air
	xcrun -sdk macosx metal -c build/wave_match_pixel.metal -o build/wave_match_pixel.air
	xcrun -sdk macosx metal -c build/wave_pixel_helpers.metal -o build/wave_pixel_helpers.air
	xcrun -sdk macosx metal -c build/buffer_update_counter.metal -o build/buffer_update_counter.air
	xcrun -sdk macosx metal -c build/dxil_atomic_typed_buffer.metal -o build/dxil_atomic_typed_buffer.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_1d.metal -o build/dxil_atomic_texture_1d.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_1d_array.metal -o build/dxil_atomic_texture_1d_array.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_2d.metal -o build/dxil_atomic_texture_2d.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_2d_array.metal -o build/dxil_atomic_texture_2d_array.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_3d.metal -o build/dxil_atomic_texture_3d.air
	xcrun -sdk macosx metal -c build/dxil_atomic_typed_sint_umin.metal -o build/dxil_atomic_typed_sint_umin.air
	xcrun -sdk macosx metal -c build/dxil_atomic_typed_uint_imin.metal -o build/dxil_atomic_typed_uint_imin.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_2d_uint_imin.metal -o build/dxil_atomic_texture_2d_uint_imin.air
	xcrun -sdk macosx metal -c build/dxil_atomic_texture_2d_sint_umin.metal -o build/dxil_atomic_texture_2d_sint_umin.air
	build/gpu_ir_test
	build/gpu_ir_metal_test
	build/spirv_test
	build/spirv_msl_test
	build/spirv_msl_test --check-graphics-sampled-image-layout
	xcrun -sdk macosx metal -c build/spirv_loop.metal -o build/spirv_loop.air
	xcrun -sdk macosx metal -c build/spirv_helper.metal -o build/spirv_helper.air
	xcrun -sdk macosx metal -c build/spirv_helper_capture.metal -o build/spirv_helper_capture.air
	build/spirv_msl_test --write-fixture build/spirv_arithmetic_cs.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/spirv_arithmetic_cs.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_atomic_add_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_atomic_compare_exchange_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_atomic_rmw_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_uniform_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_storage_image_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_image_size_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_image_size_lod_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_image_size_lod1_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_image_array_size_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_combined_image_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_separate_image_sampler_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_dynamic_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_dynamic_storage_image_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv
	python3 ../tools/spirv_check.py --translator build/spirv2msl --compile build/vulkan_spirv_dynamic_nonuniform_sampled_image_array_fixture.spv
	build/directinput_buffer_test
	build/directinput_format_test
	build/iphlp_notify_test
	build/d3d_format_test
	build/d3d12_view_test
	build/pe_test
	build/aes_gcm_test
	build/stereo_test
	build/warp_core_test
	build/upscale_core_test
	build/dotnet_metadata_test
	build/dotnet_eh_test | tail -1
	build/dotnet_resources_test
	build/dotnet_baml_test
	build/dotnet_il_test
	build/vulkan_test --check-graphics-specialization-fixture build/vulkan_spirv_vertex_fixture.spv
	build/vulkan_test build/vulkan_spirv_fixture.spv build/vulkan_spirv_array_fixture.spv build/vulkan_spirv_uniform_fixture.spv build/vulkan_spirv_push_fixture.spv build/vulkan_spirv_storage_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampler_fixture.spv build/vulkan_spirv_separate_sampler_fixture.spv build/vulkan_spirv_high_texture_fixture.spv build/vulkan_spirv_combined_image_array_fixture.spv build/vulkan_spirv_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_array_fixture.spv build/vulkan_spirv_dynamic_storage_image_array_fixture.spv build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_nonuniform_sampled_image_array_fixture.spv build/vulkan_spirv_image_size_fixture.spv build/vulkan_spirv_image_size_lod_fixture.spv build/vulkan_spirv_atomic_add_fixture.spv build/vulkan_spirv_atomic_compare_exchange_fixture.spv build/vulkan_spirv_atomic_rmw_fixture.spv build/vulkan_spirv_image_levels_fixture.spv build/vulkan_spirv_image_levels_storage_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_vertex_fixture.spv build/vulkan_spirv_fragment_fixture.spv
	build/vulkan_test build/vulkan_spirv_fixture.spv build/vulkan_spirv_array_fixture.spv build/vulkan_spirv_uniform_fixture.spv build/vulkan_spirv_push_fixture.spv build/vulkan_spirv_storage_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampler_fixture.spv build/vulkan_spirv_separate_sampler_fixture.spv build/vulkan_spirv_high_texture_fixture.spv build/vulkan_spirv_combined_image_array_fixture.spv build/vulkan_spirv_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_array_fixture.spv build/vulkan_spirv_dynamic_storage_image_array_fixture.spv build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_nonuniform_sampled_image_array_fixture.spv build/vulkan_spirv_image_size_fixture.spv build/vulkan_spirv_image_size_lod_fixture.spv build/vulkan_spirv_atomic_add_fixture.spv build/vulkan_spirv_atomic_compare_exchange_fixture.spv build/vulkan_spirv_atomic_rmw_fixture.spv build/vulkan_spirv_image_levels_fixture.spv build/vulkan_spirv_image_levels_storage_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_vertex_fixture.spv build/vulkan_spirv_fragment_fixture.spv
	build/vulkan_test build/vulkan_spirv_fixture.spv build/vulkan_spirv_array_fixture.spv build/vulkan_spirv_uniform_fixture.spv build/vulkan_spirv_push_fixture.spv build/vulkan_spirv_storage_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampler_fixture.spv build/vulkan_spirv_separate_sampler_fixture.spv build/vulkan_spirv_high_texture_fixture.spv build/vulkan_spirv_combined_image_array_fixture.spv build/vulkan_spirv_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_array_fixture.spv build/vulkan_spirv_dynamic_storage_image_array_fixture.spv build/vulkan_spirv_dynamic_sampled_image_array_fixture.spv build/vulkan_spirv_dynamic_separate_image_sampler_array_fixture.spv build/vulkan_spirv_dynamic_nonuniform_sampled_image_array_fixture.spv build/vulkan_spirv_image_size_fixture.spv build/vulkan_spirv_image_size_lod_fixture.spv build/vulkan_spirv_atomic_add_fixture.spv build/vulkan_spirv_atomic_compare_exchange_fixture.spv build/vulkan_spirv_atomic_rmw_fixture.spv build/vulkan_spirv_image_levels_fixture.spv build/vulkan_spirv_image_levels_storage_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_sampled_image_fixture.spv build/vulkan_spirv_vertex_fixture.spv build/vulkan_spirv_fragment_fixture.spv build/vulkan_spirv_uint_vertex_fixture.spv build/vulkan_spirv_sint_vertex_fixture.spv build/vulkan_spirv_graphics_sampled_image_fixture.spv build/vulkan_spirv_graphics_separate_image_sampler_fixture.spv build/vulkan_spirv_graphics_sampled_image_implicit_fixture.spv build/vulkan_spirv_graphics_separate_image_sampler_implicit_fixture.spv
	build/dxil2msl $(filter-out tests/shaders12/samplegrad_ps.dxil tests/shaders12/quad_gs.dxil tests/shaders12/tess_hs.dxil tests/shaders12/tess_ds.dxil,$(wildcard tests/shaders12/*.dxil))
	build/dxil2msl -vs tests/shaders12/tess_vs.dxil -hs tests/shaders12/tess_hs.dxil tests/shaders12/tess_ds.dxil
	build/dxil2msl -vs tests/shaders12/passcolor_vs.dxil tests/shaders12/quad_gs.dxil
	build/dxilrun tests/shaders12
	build/difftest build/ref_x86 200
	$(MAKE) runtime-tests VXRT=$(VXRT_ROSETTA_TARGET)

# The runtime's own tests, run by $(VXRT): the x86 build under Rosetta (make check) or the ARM64 build with the
# translator (make check-arm64).
VXRT ?= $(VXRT_ROSETTA_TARGET)
runtime-tests: export VXRT_ROOT = build/root
runtime-tests: export VXRT_NO_ACTIVATE = 1
runtime-tests: $(VXRT) build/vxrt-npu tests build/wmadec_vectors build/xaudio2_reverb_test build/vxrt-d3d11-replay build/d3d11_capture.exe
	$(VXRT) build/hello_k32.exe
	$(VXRT) build/smc.exe
	n=0; while [ $$n -lt 40 ]; do $(VXRT) build/smc_data_threads.exe >/dev/null || exit 1; n=$$((n+1)); done
	$(VXRT) build/order.exe
	$(VXRT) build/hello_crt.exe one "two words"
	$(VXRT) build/game_imports.exe
	$(VXRT) build/ucrt_extra.exe
	$(VXRT) build/crt_text_mode.exe | tee build/crt_text_mode.out; grep -q 'crt_text_mode: all ok' build/crt_text_mode.out
	$(VXRT) build/security.exe
	$(VXRT) build/kernelx.exe
	$(VXRT) build/jobs.exe
	$(VXRT) build/threads.exe
	$(VXRT) build/cxx_exceptions.exe
	$(VXRT) build/hw_exceptions.exe
	$(VXRT) build/seh_try.exe
	$(VXRT) build/unwind.exe
	$(VXRT) build/breakpoint.exe
	$(VXRT) build/child_stdout.exe
	$(VXRT) build/inherit.exe
	VXRT_EXTRA_ARGS='other.exe=--not-me;EXTRA_ARGS.EXE=--first "two words"' $(VXRT) build/extra_args.exe self tail
	mkdir -p build/root && printf '# a comment\nother.exe VXRT_TEST_PROGRAM_ENV_OTHER=1\nPROGRAM_ENV.EXE VXRT_TEST_PROGRAM_ENV="two words" VXRT_TEST_PROGRAM_ENV_B=1\n' > build/root/program_env.txt
	$(VXRT) build/program_env.exe; s=$$?; rm -f build/root/program_env.txt; exit $$s
	$(VXRT) build/lowmem.exe
	$(VXRT) build/files.exe
	$(VXRT) build/ini.exe
	rm -rf build/ovtree build/ovshadow && mkdir -p build/ovtree/save && echo old > build/ovtree/save/old.sav && echo orig > build/ovtree/save/same.hl1 && mkdir -p build/ovshadow/mod/Textures/Landscape && echo dds > build/ovshadow/mod/Textures/Landscape/Dirt01.dds
	VXRT_OVERLAY=$(CURDIR)/build/ovtree:$(CURDIR)/build/ovshadow $(VXRT) build/files.exe overlay 'Z:$(subst /,\,$(CURDIR))\build\ovtree'
	test "$$(cat build/ovtree/save/same.hl1)" = orig && test ! -e build/ovtree/save/a.hl1
	$(VXRT) build/dbfiles.exe
	for via in dbov dbovlink; do \
	  rm -rf build/dbov build/dbovlink build/dbovshadow && mkdir -p build/dbov/keep && ln -s dbov build/dbovlink && \
	  for f in a b c d e; do echo orig > build/dbov/$$f.db; done && \
	  VXRT_OVERLAY=$(CURDIR)/build/$$via:$(CURDIR)/build/dbovshadow $(VXRT) build/dbfiles.exe overlay "Z:$(subst /,\,$(CURDIR))\\build\\$$via" && \
	  for f in a b c d e; do test "$$(cat build/dbov/$$f.db)" = orig || exit 1; test ! -e build/dbovshadow/$$f.db || exit 1; done && \
	  test -d build/dbov/keep && test ! -e build/dbovshadow/new.db || exit 1; \
	done
	$(VXRT) build/updater_files.exe
	$(VXRT) build/shlock.exe
	$(VXRT) build/dll_test.exe
	$(VXRT) build/net.exe
	$(VXRT) build/net_events.exe
	$(VXRT) build/regwait.exe
	$(VXRT) build/tp_callbacks.exe
	$(VXRT) build/fiber_pool.exe
	build/vxrt-npu --selftest 2>/dev/null   # NPU mode's interpolator and optical flow (skipped where unsupported)
	$(VXRT) build/shellexec.exe
	$(VXRT) build/file_io_ex.exe
	$(VXRT) build/tcptable.exe
	$(VXRT) build/winprops.exe
	$(VXRT) build/a11y.exe
	$(VXRT) build/client_imports.exe build/hello32.exe
	VXRT_PASTEBOARD=vxrt-check-$$$$-$(notdir $(VXRT)) VXRT_PASTEBOARD_TEMP=1 $(VXRT) build/clipboard.exe
	$(VXRT) build/gdi_xform.exe
	$(VXRT) build/view_align.exe
	$(VXRT) build/winhttp.exe
	$(VXRT) build/winhttp_proxy.exe
	$(VXRT) build/iphlp.exe
	$(VXRT) build/winsock_nsp.exe
	$(VXRT) build/midi.exe
	$(VXRT) build/crypt32.exe
	$(VXRT) build/crypt32.exe nomem
	for k in 2 3 5 7 11 13 23 47 97; do VXRT_TEST_CRYPT32_NOMEM=$$k $(VXRT) build/crypt32.exe nomem || exit 1; done
	$(VXRT) build/crypt32.exe protect build/dpapi_blob.bin && $(VXRT) build/crypt32.exe unprotect build/dpapi_blob.bin
	test "$$(stat -f %Lp build/root/dpapi)" = 700 && test "$$(stat -f %Lp build/root/dpapi/user.key)" = 600
	tmutil isexcluded build/root/dpapi | grep -q '^\[Excluded\]'
	$(VXRT) build/directinput.exe
	$(VXRT) build/msvc_eh.exe
	$(VXRT) build/com.exe
	$(VXRT) build/msxml.exe
	$(VXRT) build/iocp.exe
	$(VXRT) build/sysdlls.exe
	$(VXRT) build/dbghelp.exe
	$(VXRT) build/webhelper_apis.exe
	$(VXRT) build/steam_client_ui.exe
	VXRT_SKYRIM_PRESET=p2 $(VXRT) build/skyrim_preset.exe p2
	VXRT_SKYRIM_PRESET=p2 VXRT_INI_SET='Display.iShadowMapResolution=1024;Display.bUseTAA=0' $(VXRT) build/skyrim_preset.exe p2 set
	VXRT_SKYRIM_PRESET=off $(VXRT) build/skyrim_preset.exe off
	VXRT_INI_SET='VRInput.bGamepadLookAngleSnapping=0;VRInput.bDirectMovementWithWands=1;VRInput.fGamepadLookAngleSnapAmount=45' $(VXRT) build/skyrim_preset.exe gameplay
	$(VXRT) build/handle_xfer.exe
	$(VXRT) build/open_thread.exe
	$(VXRT) build/version_info.exe build/hello_crt.exe
	$(VXRT) build/section_access.exe
	$(VXRT) build/window.exe
	$(VXRT) build/winsta.exe
	$(VXRT) build/scm.exe
	python3 tests/clip_check.py $(VXRT)
	python3 tests/present_check.py $(VXRT)
	python3 tests/shoplist_check.py $(VXRT)
	python3 tests/input_route_check.py $(VXRT)
	python3 tests/name_reuse_check.py $(VXRT)
	python3 tests/tray_check.py $(VXRT)
	$(VXRT) build/d3d11.exe
	$(VXRT) build/egl_host.exe
	$(VXRT) build/gl.exe
	build/dxbcscan tests/shaders/*.dxbc
	$(VXRT) build/draw.exe
	python3 tests/d3d11_capture_check.py $(VXRT)
	python3 tests/shader_cache_check.py $(VXRT)
	python3 tests/shader_manifest_check.py
	$(VXRT) build/compute.exe
	$(VXRT) build/d3d12.exe
	$(VXRT) build/d3d12_engine.exe
	$(VXRT) build/d3d12_fxc.exe
	$(VXRT) build/d3d11on12.exe
	$(VXRT) build/vulkan_features.exe
	$(VXRT) build/vulkan_shaders.exe
	$(VXRT) build/vulkan_external.exe
	$(VXRT) build/vulkan_win.exe build/vulkan_spirv_vertex_fixture.spv build/vulkan_spirv_fragment_fixture.spv \
		build/vulkan_spirv_uniform_vertex_fixture.spv build/vulkan_spirv_uniform_fragment_fixture.spv
	$(VXRT) build/input.exe
	VXRT_XINPUT_SCRIPT=3:A+START:1 $(VXRT) build/xinput_script.exe
	$(VXRT) build/audio.exe
	$(VXRT) build/xaudio2.exe
	build/wmadec_vectors tests/wma
	rm -f build/xaudio2_27.capture
	VXRT_MUTE=1 VXRT_XAUDIO2_CAPTURE=build/xaudio2_27.capture $(VXRT) build/xaudio2_27.exe
	python3 tests/xaudio2_wma_check.py build/xaudio2_27.capture tests/wma/m22_24k.ref.s16
	build/xaudio2_reverb_test
	for m in none disabled enabled; do rm -f build/xaudio2_fx_$$m.capture; VXRT_MUTE=1 VXRT_XAUDIO2_CAPTURE=build/xaudio2_fx_$$m.capture $(VXRT) build/xaudio2_fx.exe $$m || exit 1; done
	rm -f build/xaudio2_fx_off.capture; VXRT_XAUDIO2_NO_EFFECTS=1 VXRT_MUTE=1 VXRT_XAUDIO2_CAPTURE=build/xaudio2_fx_off.capture $(VXRT) build/xaudio2_fx.exe enabled || exit 1
	python3 tests/xaudio2_fx_check.py build/xaudio2_fx_none.capture build/xaudio2_fx_disabled.capture build/xaudio2_fx_enabled.capture build/xaudio2_fx_off.capture
	$(VXRT) build/dwrite.exe
	$(VXRT) build/pipes.exe
	$(VXRT) build/pipes.exe serve & server=$$!; $(VXRT) build/pipes.exe ask; client_status=$$?; wait $$server; server_status=$$?; test $$client_status -eq 0 -a $$server_status -eq 0
	$(VXRT) build/ipc.exe second & second=$$!; $(VXRT) build/ipc.exe first; first_status=$$?; wait $$second; second_status=$$?; test $$first_status -eq 0 -a $$second_status -eq 0
	$(VXRT) build/shared.exe make & creator=$$!; $(VXRT) build/shared.exe open; open_status=$$?; wait $$creator; creator_status=$$?; test $$open_status -eq 0 -a $$creator_status -eq 0
	$(VXRT) build/shared.exe pingpong 1 & first=$$!; $(VXRT) build/shared.exe pingpong 2 & second=$$!; wait $$first; first_status=$$?; wait $$second; second_status=$$?; test $$first_status -eq 0 -a $$second_status -eq 0

check-arm64: $(VXRT_ARM64_TARGET) tests
	$(MAKE) runtime-tests VXRT=$(VXRT_ARM64_TARGET)

# CPU cost per Direct3D 11 draw (numbers only, not a test).
bench: export VXRT_ROOT = build/root
bench: export VXRT_NO_ACTIVATE = 1
bench: build/vxrt build/drawbench.exe
	build/vxrt build/drawbench.exe

# CPU and GPU cost of a Direct3D 12 frame with a game-sized descriptor heap (numbers only, not a test).
d3d12-bench: export VXRT_ROOT = build/root
d3d12-bench: export VXRT_NO_ACTIVATE = 1
d3d12-bench: build/vxrt build/d3d12_bench.exe
	build/vxrt build/d3d12_bench.exe 500000 20

build/d3d12_bench.exe: tests/d3d12_bench.c tests/shaders/tex_vs.dxbc tests/shaders/tex_ps.dxbc tests/shaders/sum_cs.dxbc
	@mkdir -p build
	$(MINGW) -O1 -o $@ $< -ld3d12

clean:
	rm -rf build

.PHONY: vr-check all tests check bench d3d12-bench clean shaders translator-check vulkan-test-shaders
