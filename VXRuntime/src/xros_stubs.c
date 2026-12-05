// visionOS (VISIONOS_PORT.md): what the files the app leaves out would have given the rest of the runtime.
//   menus.m, tray.m      the notification area and popup menus: the stand-ins in user32.c / desktop.c stay
//   clipboard.m          the Windows clipboard: desktop.c's stand-ins stay (the text one is in xros_ui.m)
//   opengl.c             no OpenGL on visionOS: opengl32.dll is not there, a program importing it does not load
//   directinput.m        is built for visionOS now: no IOKit HID, the Game Controller framework's pads stand in (VX_XROS blocks there)
//   vcpu.c, guest.c      no Hypervisor.framework there: no vCPU
//   vm_hooks.c           (the vCPU's interposed allocator): the host's malloc
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include "vx.h"
#include "../translator/vcpu.h"

void vx_tray_init(void) { }
void vx_tray_window_destroyed(HANDLE hwnd) { (void)hwnd; }
char *vx_tray_state(void) { return strdup("{\"ok\":true,\"icons\":[]}"); }
int vx_tray_click(int index, const char *how, char *why, size_t cap) { snprintf(why, cap, "no notification area on visionOS"); return 0; }
int vx_tray_snapshot(int index, const char *png, char *why, size_t cap) { snprintf(why, cap, "no notification area on visionOS"); return 0; }
char *vx_menu_state(void) { return strdup("{\"ok\":true,\"open\":false}"); }
int vx_menu_pick(const char *text, int wait_ms, char *why, size_t cap) { snprintf(why, cap, "no popup menus on visionOS"); return 0; }
void vx_clipboard_init(void) { }
#if defined(VX_XROS) && VX_XROS
static WINAPI HANDLE xros_wglCreateContext(HANDLE dc) { (void)dc; return NULL; }
static WINAPI BOOL xros_wglDeleteContext(HANDLE h) { (void)h; return 0; }
static WINAPI BOOL xros_wglMakeCurrent(HANDLE dc, HANDLE h) { (void)dc; (void)h; return 0; }
static WINAPI HANDLE xros_wglGetCurrentContext(void) { return NULL; }
static WINAPI HANDLE xros_wglGetCurrentDC(void) { return NULL; }
static WINAPI void *xros_wglGetProcAddress(const char *name) { (void)name; return NULL; }
void vx_opengl_init(void) {
    static const vx_export gl_stubs[] = {
        { "wglCreateContext", (void *)xros_wglCreateContext },
        { "wglDeleteContext", (void *)xros_wglDeleteContext },
        { "wglMakeCurrent", (void *)xros_wglMakeCurrent },
        { "wglGetCurrentContext", (void *)xros_wglGetCurrentContext },
        { "wglGetCurrentDC", (void *)xros_wglGetCurrentDC },
        { "wglGetProcAddress", (void *)xros_wglGetProcAddress },
    };
    vx_register_module("opengl32.dll", gl_stubs, sizeof gl_stubs / sizeof gl_stubs[0]);
}
#else
void vx_opengl_init(void) { }
#endif
int vx_gl_describe_pixel_format(void *pfd, uint32_t size) { (void)pfd; (void)size; return 0; }
int vx_gl_swap(void) { return 0; }

// The vCPU (translator/vcpu.c) and its guest code (translator/guest.c): never started (xe_new_vcpu answers NULL).
static __thread int t_depth;
int xv_depth(void) { return t_depth; }
void xv_set_depth(int depth) { t_depth = depth; }
int xv_interrupt(void) { return 0; }
void xv_unmap(uint64_t va, uint64_t len) { (void)va; (void)len; }
void xv_set_low(uint64_t base) { (void)base; }
void xv_set_interrupt_hook(void (*hook)(x86_ctx *c, const xv_regs *r)) { (void)hook; }
int xv_guest_defer(x86_ctx *c, const xv_defer *d) { (void)c; (void)d; return 1; }
#define G(name) int name(x86_ctx *c, const void *d) { (void)c; (void)d; return 1; }   // (1: the host's function instead)
G(xv_g_tls_get) G(xv_g_tls_set) G(xv_g_get_last_error) G(xv_g_set_last_error) G(xv_g_qpc) G(xv_g_qpf) G(xv_g_tick64) G(xv_g_tick)
G(xv_g_memcpy) G(xv_g_memmove) G(xv_g_memset) G(xv_g_memcmp) G(xv_g_strlen) G(xv_g_wcslen) G(xv_g_malloc) G(xv_g_calloc)
G(xv_g_free) G(xv_g_realloc) G(xv_g_msize) G(xv_g_heap_alloc) G(xv_g_heap_free) G(xv_g_heap_size) G(xv_g_heap_realloc)
G(xv_g_cs_enter) G(xv_g_cs_try) G(xv_g_cs_leave) G(xv_g_srw_acquire_exclusive) G(xv_g_srw_acquire_shared)
G(xv_g_srw_try_exclusive) G(xv_g_srw_try_shared) G(xv_g_srw_release_exclusive) G(xv_g_srw_release_shared)
G(xv_g_const) G(xv_g_local_alloc) G(xv_g_local_free)
#undef G

// src/vm_hooks.c's allocator: the host's malloc (no guest to share small blocks with).
void vxvm_set_hook(void (*hook)(uint64_t addr, uint64_t len)) { (void)hook; }
void *vxvm_heap(void) { return NULL; }
int vxvm_owns(const void *p) { (void)p; return 0; }
void *vxvm_alloc(size_t n) { return malloc(n ? n : 1); }
void *vxvm_zalloc(size_t n) { return calloc(1, n ? n : 1); }

#if VX_XROS_SIM
// The visionOS simulator has no MetalFX (src/upscale_core.m is left out there): no scaler.
#include "upscale_core.h"
int vxu_supported(void *device, int mode) { (void)device; (void)mode; return 0; }
int vxu_encode(void *command_buffer, int mode, const vxu_frame *f, char *why, size_t why_len, int *note) {
    (void)command_buffer; (void)mode; (void)f; (void)note;
    snprintf(why, why_len, "no MetalFX in the visionOS simulator");
    return 0;
}
#endif

// The app's Swift (VXKeyboard.swift, VXApp.swift, VXImmersive.swift) calls these in every build, but their real
// definitions (xrizer_guest_bridge.c, xrizer_xros_fixture.m, native_vr_present.m) are linked only with
// XROS_XRIZER_FIXTURE=1 (XROS_XRIZER_GAME=1 implies it). Weak, so the plain app links (immersive off, no keyboard
// hook) and the fixture/game build's strong definitions replace them unchanged.
#define VX_WEAK __attribute__((weak))
VX_WEAK int vx_xros_immersive_enabled(void) { return 0; }
VX_WEAK double vx_xros_immersive_age_ema(void) { return 0; }
VX_WEAK void vx_xrizer_guest_set_keyboard_hook(void (*show)(const char *, const char *, unsigned, int, void *),
                                               void (*hide)(void *), void *context) { (void)show; (void)hide; (void)context; }
VX_WEAK void vx_xrizer_guest_keyboard_complete(const char *text, int accepted) { (void)text; (void)accepted; }
