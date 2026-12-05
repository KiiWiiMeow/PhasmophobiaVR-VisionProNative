// Guest openxr_loader.dll -> Klepton OpenXR + D3D11-on-Metal bridge for Mac dev host and visionOS.
#import <Foundation/Foundation.h>
#import <Metal/Metal.h>
#import <objc/runtime.h>
#include "vx.h"
#include "d3d_common.h"
#include "openxr_guest_bridge.h"
#include "xrizer_xros_fixture.h"
#define XR_USE_GRAPHICS_API_METAL 1
#include <openxr/openxr_platform.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Windows XR_KHR_D3D11_enable ABI structs (no Windows SDK headers on Darwin).
#define VX_XR_KHR_D3D11_ENABLE_EXTENSION_NAME "XR_KHR_D3D11_enable"
#define VX_XR_KHR_d3d11_enable_SPEC_VERSION 11u
#define VX_XR_EXT_LOCAL_FLOOR_EXTENSION_NAME "XR_EXT_local_floor"
#define VX_XR_EXT_local_floor_SPEC_VERSION 1u
#define VX_XR_TYPE_GRAPHICS_BINDING_D3D11_KHR ((XrStructureType)1000027000)
#define VX_XR_TYPE_SWAPCHAIN_IMAGE_D3D11_KHR  ((XrStructureType)1000027001)
#define VX_XR_TYPE_GRAPHICS_REQUIREMENTS_D3D11_KHR ((XrStructureType)1000027002)

typedef struct { uint32_t LowPart; int32_t HighPart; } VX_LUID;
typedef struct {
    XrStructureType type;
    const void *next;
    void *device;   // ID3D11Device *
} VX_XrGraphicsBindingD3D11KHR;
typedef struct {
    XrStructureType type;
    void *next;
    void *texture;  // ID3D11Texture2D *
} VX_XrSwapchainImageD3D11KHR;
typedef struct {
    XrStructureType type;
    void *next;
    VX_LUID adapterLuid;
    uint32_t minFeatureLevel;
} VX_XrGraphicsRequirementsD3D11KHR;

// Associated-object selector shared with xrizer_guest_d3d.m / xrizer_xros_host.m.
@interface VXOXRProducers : NSObject
- (instancetype)initWithDevice:(d3d_device *)d target:(uint64_t)t;
- (BOOL)vxProducersOK;
@end
@implementation VXOXRProducers { d3d_device *_dev; uint64_t _target; }
- (instancetype)initWithDevice:(d3d_device *)d target:(uint64_t)t {
    if ((self = [super init])) { _dev = d; _target = t; d3d_addref(&d->base); }
    return self;
}
- (BOOL)vxProducersOK { return d3d_producers_ok(_dev, _target) == 0; }
- (void)dealloc { d3d_release(&_dev->base); }
@end

static pthread_mutex_t g_lock = PTHREAD_MUTEX_INITIALIZER;
static struct {
    int configured;
    PFN_xrGetInstanceProcAddr provider;
    void *device;
    void *queue;
    vx_openxr_record_fn record;
    void *record_ctx;
    void *event;            // id<MTLSharedEvent>
    uint64_t event_value;
    d3d_device *last_dev;
    uint64_t last_target, last_signal;
} g_oxr;

// Cached Klepton native entry points for the active XrInstance.
static struct {
    XrInstance instance;
    PFN_xrEnumerateApiLayerProperties EnumerateApiLayerProperties;
    PFN_xrEnumerateInstanceExtensionProperties EnumerateInstanceExtensionProperties;
    PFN_xrCreateInstance CreateInstance;
    PFN_xrDestroyInstance DestroyInstance;
    PFN_xrGetInstanceProperties GetInstanceProperties;
    PFN_xrGetSystem GetSystem;
    PFN_xrGetSystemProperties GetSystemProperties;
    PFN_xrStringToPath StringToPath;
    PFN_xrPathToString PathToString;
    PFN_xrCreateActionSet CreateActionSet;
    PFN_xrDestroyActionSet DestroyActionSet;
    PFN_xrCreateAction CreateAction;
    PFN_xrDestroyAction DestroyAction;
    PFN_xrSuggestInteractionProfileBindings SuggestInteractionProfileBindings;
    PFN_xrEnumerateViewConfigurations EnumerateViewConfigurations;
    PFN_xrGetViewConfigurationProperties GetViewConfigurationProperties;
    PFN_xrEnumerateViewConfigurationViews EnumerateViewConfigurationViews;
    PFN_xrEnumerateEnvironmentBlendModes EnumerateEnvironmentBlendModes;
    PFN_xrEnumerateReferenceSpaces EnumerateReferenceSpaces;
    PFN_xrCreateReferenceSpace CreateReferenceSpace;
    PFN_xrCreateActionSpace CreateActionSpace;
    PFN_xrDestroySpace DestroySpace;
    PFN_xrLocateSpace LocateSpace;
    PFN_xrWaitFrame WaitFrame;
    PFN_xrBeginFrame BeginFrame;
    PFN_xrEndFrame EndFrame;
    PFN_xrLocateViews LocateViews;
    PFN_xrPollEvent PollEvent;
    PFN_xrCreateSession CreateSession;
    PFN_xrDestroySession DestroySession;
    PFN_xrBeginSession BeginSession;
    PFN_xrEndSession EndSession;
    PFN_xrRequestExitSession RequestExitSession;
    PFN_xrAttachSessionActionSets AttachSessionActionSets;
    PFN_xrSyncActions SyncActions;
    PFN_xrApplyHapticFeedback ApplyHapticFeedback;
    PFN_xrStopHapticFeedback StopHapticFeedback;
    PFN_xrGetCurrentInteractionProfile GetCurrentInteractionProfile;
    PFN_xrGetActionStateBoolean GetActionStateBoolean;
    PFN_xrGetActionStateFloat GetActionStateFloat;
    PFN_xrGetActionStateVector2f GetActionStateVector2f;
    PFN_xrGetActionStatePose GetActionStatePose;
    PFN_xrEnumerateSwapchainFormats EnumerateSwapchainFormats;
    PFN_xrCreateSwapchain CreateSwapchain;
    PFN_xrDestroySwapchain DestroySwapchain;
    PFN_xrEnumerateSwapchainImages EnumerateSwapchainImages;
    PFN_xrAcquireSwapchainImage AcquireSwapchainImage;
    PFN_xrWaitSwapchainImage WaitSwapchainImage;
    PFN_xrReleaseSwapchainImage ReleaseSwapchainImage;
    PFN_xrGetMetalGraphicsRequirementsKHR GetMetalGraphicsRequirementsKHR;
    PFN_xrGetVisibilityMaskKHR GetVisibilityMaskKHR;
} g_kl;

#define OXR_MAX_SWAPCHAINS 64
#define OXR_SWAPCHAIN_IMAGES 3
typedef struct {
    int live;
    XrSession session;
    d3d_device *dev;
    XrSwapchain native;
    uint32_t width, height, array_size, dxgi_format;
    MTLPixelFormat mtl_format;
    void *kl_tex[OXR_SWAPCHAIN_IMAGES];
    d3d_texture *d3d_tex[OXR_SWAPCHAIN_IMAGES];
    uint8_t fifo[OXR_SWAPCHAIN_IMAGES];
    unsigned fifo_count;
} oxr_swapchain;
static oxr_swapchain g_swapchains[OXR_MAX_SWAPCHAINS];

#define OXR_MAX_SESSIONS 8
typedef struct {
    int live;
    XrSession native;
    d3d_device *dev;
} oxr_session_map;
static oxr_session_map g_sessions[OXR_MAX_SESSIONS];

#define OXR_MAX_SPACES 256
typedef struct {
    int live;
    XrSpace handle;
    XrSession session;
    XrReferenceSpaceType ref_type;
    XrPosef offset;
} oxr_space_map;
static oxr_space_map g_spaces[OXR_MAX_SPACES];

static XrQuaternionf oxr_qmul(XrQuaternionf a, XrQuaternionf b) {
    return (XrQuaternionf){
        a.w * b.x + a.x * b.w + a.y * b.z - a.z * b.y,
        a.w * b.y - a.x * b.z + a.y * b.w + a.z * b.x,
        a.w * b.z + a.x * b.y - a.y * b.x + a.z * b.w,
        a.w * b.w - a.x * b.x - a.y * b.y - a.z * b.z,
    };
}
static XrVector3f oxr_qrot(XrQuaternionf q, XrVector3f v) {
    float tx = 2.0f * (q.y * v.z - q.z * v.y);
    float ty = 2.0f * (q.z * v.x - q.x * v.z);
    float tz = 2.0f * (q.x * v.y - q.y * v.x);
    return (XrVector3f){
        v.x + q.w * tx + (q.y * tz - q.z * ty),
        v.y + q.w * ty + (q.z * tx - q.x * tz),
        v.z + q.w * tz + (q.x * ty - q.y * tx),
    };
}
static XrPosef oxr_pose_compose(XrPosef base, XrPosef p) {
    XrVector3f r = oxr_qrot(base.orientation, p.position);
    return (XrPosef){
        .orientation = oxr_qmul(base.orientation, p.orientation),
        .position = { base.position.x + r.x, base.position.y + r.y, base.position.z + r.z },
    };
}
static XrPosef oxr_pose_relative(XrPosef a, XrPosef b) {
    XrQuaternionf inv = { -a.orientation.x, -a.orientation.y, -a.orientation.z, a.orientation.w };
    XrVector3f d = { b.position.x - a.position.x, b.position.y - a.position.y, b.position.z - a.position.z };
    return (XrPosef){
        .orientation = oxr_qmul(inv, b.orientation),
        .position = oxr_qrot(inv, d),
    };
}
static void record_ref_space(XrSpace handle, XrSession session, XrReferenceSpaceType type, XrPosef offset) {
    if (!handle) return;
    pthread_mutex_lock(&g_lock);
    int slot = -1;
    for (unsigned i = 0; i < OXR_MAX_SPACES; i++) {
        if (g_spaces[i].live && g_spaces[i].handle == handle) { slot = (int)i; break; }
        if (!g_spaces[i].live && slot < 0) slot = (int)i;
    }
    if (slot >= 0) {
        g_spaces[slot] = (oxr_space_map){ .live = 1, .handle = handle, .session = session, .ref_type = type, .offset = offset };
    }
    pthread_mutex_unlock(&g_lock);
}
static int lookup_ref_space(XrSpace handle, XrReferenceSpaceType *type_out, XrPosef *offset_out) {
    if (!handle) return 0;
    pthread_mutex_lock(&g_lock);
    int found = 0;
    for (unsigned i = 0; i < OXR_MAX_SPACES; i++) {
        if (g_spaces[i].live && g_spaces[i].handle == handle) {
            if (type_out) *type_out = g_spaces[i].ref_type;
            if (offset_out) *offset_out = g_spaces[i].offset;
            found = 1;
            break;
        }
    }
    pthread_mutex_unlock(&g_lock);
    return found;
}
static void remove_ref_space(XrSpace handle) {
    if (!handle) return;
    pthread_mutex_lock(&g_lock);
    for (unsigned i = 0; i < OXR_MAX_SPACES; i++)
        if (g_spaces[i].live && g_spaces[i].handle == handle) g_spaces[i].live = 0;
    pthread_mutex_unlock(&g_lock);
}
static void remove_session_spaces(XrSession session) {
    pthread_mutex_lock(&g_lock);
    for (unsigned i = 0; i < OXR_MAX_SPACES; i++)
        if (g_spaces[i].live && g_spaces[i].session == session) g_spaces[i].live = 0;
    pthread_mutex_unlock(&g_lock);
}
static int oxr_local_from_ref_space(XrReferenceSpaceType type, XrPosef offset,
                                    const XrPosef *head, uint64_t head_flags,
                                    const XrPosef *stage, int stage_valid,
                                    XrPosef *out, XrSpaceLocationFlags *flags) {
    XrPosef base = { .orientation = { 0.f, 0.f, 0.f, 1.f }, .position = { 0.f, 0.f, 0.f } };
    *flags = XR_SPACE_LOCATION_ORIENTATION_VALID_BIT | XR_SPACE_LOCATION_POSITION_VALID_BIT;
    if (type == XR_REFERENCE_SPACE_TYPE_STAGE) {
        if (!stage_valid) { *flags = 0; return 0; }
        base = *stage;
    } else if (type == XR_REFERENCE_SPACE_TYPE_LOCAL_FLOOR) {
        if (!stage_valid) { *flags = 0; return 0; }
        base.position.y = stage->position.y;
    } else if (type == XR_REFERENCE_SPACE_TYPE_VIEW) {
        *flags = head_flags;
        if ((*flags & (XR_SPACE_LOCATION_ORIENTATION_VALID_BIT | XR_SPACE_LOCATION_POSITION_VALID_BIT)) !=
            (XR_SPACE_LOCATION_ORIENTATION_VALID_BIT | XR_SPACE_LOCATION_POSITION_VALID_BIT)) { *flags = 0; return 0; }
        base = *head;
    }
    *out = oxr_pose_compose(base, offset);
    return 1;
}

int vx_openxr_enabled(void) {
    const char *v = getenv("VXRT_OPENXR");
    return v && !strcmp(v, "1");
}

int vx_openxr_configure(PFN_xrGetInstanceProcAddr provider, void *device, void *queue,
                        vx_openxr_record_fn record, void *record_context) {
    if (!provider || !device || !queue || !record) return -1;
    pthread_mutex_lock(&g_lock);
    g_oxr.provider = provider;
    g_oxr.device = (void *)CFRetain(device);
    g_oxr.queue = (void *)CFRetain(queue);
    g_oxr.record = record;
    g_oxr.record_ctx = record_context;
    g_oxr.configured = 1;
    pthread_mutex_unlock(&g_lock);
    vx_log("openxr guest bridge: configured provider=%p device=%p queue=%p", (void *)provider, device, queue);
    return 0;
}

static void resolve_global(void) {
    if (!g_oxr.provider || g_kl.CreateInstance) return;
    g_oxr.provider(XR_NULL_HANDLE, "xrEnumerateApiLayerProperties", (PFN_xrVoidFunction *)&g_kl.EnumerateApiLayerProperties);
    g_oxr.provider(XR_NULL_HANDLE, "xrEnumerateInstanceExtensionProperties", (PFN_xrVoidFunction *)&g_kl.EnumerateInstanceExtensionProperties);
    g_oxr.provider(XR_NULL_HANDLE, "xrCreateInstance", (PFN_xrVoidFunction *)&g_kl.CreateInstance);
}

static void resolve_instance(XrInstance inst) {
    g_kl.instance = inst;
#define RES(n) g_oxr.provider(inst, "xr" #n, (PFN_xrVoidFunction *)&g_kl.n)
    RES(DestroyInstance); RES(GetInstanceProperties); RES(GetSystem); RES(GetSystemProperties);
    RES(StringToPath); RES(PathToString);
    RES(CreateActionSet); RES(DestroyActionSet); RES(CreateAction); RES(DestroyAction);
    RES(SuggestInteractionProfileBindings);
    RES(EnumerateViewConfigurations); RES(GetViewConfigurationProperties);
    RES(EnumerateViewConfigurationViews); RES(EnumerateEnvironmentBlendModes);
    RES(EnumerateReferenceSpaces); RES(CreateReferenceSpace); RES(CreateActionSpace); RES(DestroySpace);
    RES(LocateSpace); RES(WaitFrame); RES(BeginFrame); RES(EndFrame); RES(LocateViews); RES(PollEvent);
    RES(CreateSession); RES(DestroySession); RES(BeginSession); RES(EndSession); RES(RequestExitSession);
    RES(AttachSessionActionSets); RES(SyncActions); RES(ApplyHapticFeedback); RES(StopHapticFeedback);
    RES(GetCurrentInteractionProfile);
    RES(GetActionStateBoolean); RES(GetActionStateFloat); RES(GetActionStateVector2f); RES(GetActionStatePose);
    RES(EnumerateSwapchainFormats); RES(CreateSwapchain); RES(DestroySwapchain);
    RES(EnumerateSwapchainImages); RES(AcquireSwapchainImage); RES(WaitSwapchainImage); RES(ReleaseSwapchainImage);
    RES(GetMetalGraphicsRequirementsKHR); RES(GetVisibilityMaskKHR);
#undef RES
}

static d3d_device *session_device(XrSession session) {
    for (unsigned i = 0; i < OXR_MAX_SESSIONS; i++)
        if (g_sessions[i].live && g_sessions[i].native == session) return g_sessions[i].dev;
    return NULL;
}

static uint32_t mtl_to_dxgi(int64_t fmt) {
    switch ((MTLPixelFormat)fmt) {
    case MTLPixelFormatRGBA8Unorm:      return 28; // DXGI_FORMAT_R8G8B8A8_UNORM
    case MTLPixelFormatRGBA8Unorm_sRGB: return 29; // DXGI_FORMAT_R8G8B8A8_UNORM_SRGB
    case MTLPixelFormatBGRA8Unorm:      return 87; // DXGI_FORMAT_B8G8R8A8_UNORM
    case MTLPixelFormatBGRA8Unorm_sRGB: return 91; // DXGI_FORMAT_B8G8R8A8_UNORM_SRGB
    default: return 0;
    }
}

static MTLPixelFormat dxgi_to_mtl(uint32_t dxgi, uint32_t *d3d_tex_dxgi) {
    switch (dxgi) {
    case 27: // R8G8B8A8_TYPELESS -> create UNORM_SRGB or UNORM view-compatible texture
        if (d3d_tex_dxgi) *d3d_tex_dxgi = 27;
        return MTLPixelFormatRGBA8Unorm;
    case 28: if (d3d_tex_dxgi) *d3d_tex_dxgi = 28; return MTLPixelFormatRGBA8Unorm;
    case 29: if (d3d_tex_dxgi) *d3d_tex_dxgi = 29; return MTLPixelFormatRGBA8Unorm_sRGB;
    case 90: // B8G8R8A8_TYPELESS
        if (d3d_tex_dxgi) *d3d_tex_dxgi = 90;
        return MTLPixelFormatBGRA8Unorm;
    case 87: if (d3d_tex_dxgi) *d3d_tex_dxgi = 87; return MTLPixelFormatBGRA8Unorm;
    case 91: if (d3d_tex_dxgi) *d3d_tex_dxgi = 91; return MTLPixelFormatBGRA8Unorm_sRGB;
    default: return MTLPixelFormatInvalid;
    }
}

static oxr_swapchain *lookup_swapchain(XrSwapchain handle) {
    for (unsigned i = 0; i < OXR_MAX_SWAPCHAINS; i++)
        if (&g_swapchains[i] == (void *)handle && g_swapchains[i].live) return &g_swapchains[i];
    return NULL;
}

static void free_swapchain_slot(oxr_swapchain *sc) {
    for (unsigned i = 0; i < OXR_SWAPCHAIN_IMAGES; i++) {
        if (sc->d3d_tex[i]) { d3d_release(&sc->d3d_tex[i]->base); sc->d3d_tex[i] = NULL; }
        sc->kl_tex[i] = NULL;
    }
    if (sc->dev) { d3d_release(&sc->dev->base); sc->dev = NULL; }
    sc->native = XR_NULL_HANDLE;
    sc->fifo_count = 0;
    sc->live = 0;
}

// ---- Exported / ProcAddr OpenXR functions (all WINAPI for Windows x86-64 guest ABI) -------------------------------

static WINAPI XrResult oxr_InitializeLoaderKHR(const void *info) {
    (void)info;
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_EnumerateApiLayerProperties(uint32_t capacity, uint32_t *count, XrApiLayerProperties *props) {
    resolve_global();
    if (!g_kl.EnumerateApiLayerProperties) return XR_ERROR_RUNTIME_UNAVAILABLE;
    return g_kl.EnumerateApiLayerProperties(capacity, count, props);
}

static WINAPI XrResult oxr_EnumerateInstanceExtensionProperties(const char *layer, uint32_t capacity, uint32_t *count, XrExtensionProperties *props) {
    resolve_global();
    if (!g_oxr.configured || !g_kl.EnumerateInstanceExtensionProperties) return XR_ERROR_RUNTIME_UNAVAILABLE;
    if (layer) return XR_ERROR_API_LAYER_NOT_PRESENT;
    // Query Klepton for visibility_mask / metal, then expose XR_KHR_D3D11_enable instead of XR_KHR_metal_enable.
    uint32_t kl_n = 0;
    XrResult r = g_kl.EnumerateInstanceExtensionProperties(NULL, 0, &kl_n, NULL);
    if (XR_FAILED(r)) return r;
    XrExtensionProperties kl_props[8];
    if (kl_n > 8) kl_n = 8;
    for (uint32_t i = 0; i < kl_n; i++) kl_props[i] = (XrExtensionProperties){ .type = XR_TYPE_EXTENSION_PROPERTIES };
    if (kl_n) {
        r = g_kl.EnumerateInstanceExtensionProperties(NULL, kl_n, &kl_n, kl_props);
        if (XR_FAILED(r)) return r;
    }
    XrExtensionProperties out_list[8];
    uint32_t have = 0;
    out_list[have] = (XrExtensionProperties){ .type = XR_TYPE_EXTENSION_PROPERTIES, .extensionVersion = VX_XR_KHR_d3d11_enable_SPEC_VERSION };
    snprintf(out_list[have].extensionName, sizeof out_list[have].extensionName, "%s", VX_XR_KHR_D3D11_ENABLE_EXTENSION_NAME);
    have++;
    out_list[have] = (XrExtensionProperties){ .type = XR_TYPE_EXTENSION_PROPERTIES, .extensionVersion = VX_XR_EXT_local_floor_SPEC_VERSION };
    snprintf(out_list[have].extensionName, sizeof out_list[have].extensionName, "%s", VX_XR_EXT_LOCAL_FLOOR_EXTENSION_NAME);
    have++;
    for (uint32_t i = 0; i < kl_n && have < 8; i++) {
        if (!strcmp(kl_props[i].extensionName, XR_KHR_METAL_ENABLE_EXTENSION_NAME)) continue;
        if (!strcmp(kl_props[i].extensionName, VX_XR_EXT_LOCAL_FLOOR_EXTENSION_NAME)) continue;
        out_list[have++] = kl_props[i];
    }
    if (!count) return XR_ERROR_VALIDATION_FAILURE;
    *count = have;
    if (!capacity) return XR_SUCCESS;
    if (capacity < have) return XR_ERROR_SIZE_INSUFFICIENT;
    if (!props) return XR_ERROR_VALIDATION_FAILURE;
    for (uint32_t i = 0; i < have; i++) {
        if (props[i].type != XR_TYPE_EXTENSION_PROPERTIES) return XR_ERROR_VALIDATION_FAILURE;
        void *next = props[i].next;
        props[i] = out_list[i];
        props[i].next = next;
    }
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_CreateInstance(const XrInstanceCreateInfo *info, XrInstance *instance) {
    resolve_global();
    if (!g_oxr.configured || !g_kl.CreateInstance) return XR_ERROR_RUNTIME_UNAVAILABLE;
    if (!info || !instance || info->type != XR_TYPE_INSTANCE_CREATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    *instance = XR_NULL_HANDLE;
    const char *const *guest_exts = info->enabledExtensionCount && info->enabledExtensionNames ?
        (const char *const *)VX_LOW(info->enabledExtensionNames) : NULL;
    const char *mapped[16];
    uint32_t mapped_n = 0;
    int saw_metal = 0;
    for (uint32_t i = 0; i < info->enabledExtensionCount; i++) {
        const char *ext = guest_exts && guest_exts[i] ? (const char *)VX_LOW(guest_exts[i]) : NULL;
        if (!ext) return XR_ERROR_VALIDATION_FAILURE;
        if (!strcmp(ext, VX_XR_KHR_D3D11_ENABLE_EXTENSION_NAME)) {
            if (!saw_metal && mapped_n < 16) { mapped[mapped_n++] = XR_KHR_METAL_ENABLE_EXTENSION_NAME; saw_metal = 1; }
        } else if (!strcmp(ext, XR_KHR_VISIBILITY_MASK_EXTENSION_NAME)) {
            if (mapped_n < 16) mapped[mapped_n++] = XR_KHR_VISIBILITY_MASK_EXTENSION_NAME;
        } else if (!strcmp(ext, VX_XR_EXT_LOCAL_FLOOR_EXTENSION_NAME)) {
            // Klepton supports XR_REFERENCE_SPACE_TYPE_LOCAL_FLOOR natively without needing the extension name in CreateInstance.
        } else {
            vx_log("openxr guest bridge: unsupported extension requested: %s", ext);
            return XR_ERROR_EXTENSION_NOT_PRESENT;
        }
    }
    if (!saw_metal && mapped_n < 16) mapped[mapped_n++] = XR_KHR_METAL_ENABLE_EXTENSION_NAME;
    XrInstanceCreateInfo native_info = *info;
    native_info.next = NULL;
    native_info.enabledApiLayerCount = 0;
    native_info.enabledApiLayerNames = NULL;
    native_info.enabledExtensionCount = mapped_n;
    native_info.enabledExtensionNames = mapped;
    // Klepton requires OpenXR 1.0 apiVersion.
    native_info.applicationInfo.apiVersion = XR_MAKE_VERSION(1, 0, XR_VERSION_PATCH(info->applicationInfo.apiVersion));
    XrResult r = g_kl.CreateInstance(&native_info, instance);
    vx_log("openxr guest bridge: CreateInstance app='%.64s' exts=%u -> r=%d inst=%p",
           info->applicationInfo.applicationName, info->enabledExtensionCount, r, (void *)*instance);
    if (XR_SUCCEEDED(r) && *instance) resolve_instance(*instance);
    return r;
}

static WINAPI XrResult oxr_DestroyInstance(XrInstance inst) {
    if (!g_kl.DestroyInstance) return XR_ERROR_HANDLE_INVALID;
    for (unsigned i = 0; i < OXR_MAX_SWAPCHAINS; i++)
        if (g_swapchains[i].live) free_swapchain_slot(&g_swapchains[i]);
    for (unsigned i = 0; i < OXR_MAX_SESSIONS; i++)
        if (g_sessions[i].live) { if (g_sessions[i].dev) d3d_release(&g_sessions[i].dev->base); g_sessions[i].live = 0; }
    return g_kl.DestroyInstance(inst);
}

static WINAPI XrResult oxr_GetInstanceProperties(XrInstance inst, XrInstanceProperties *props) {
    return g_kl.GetInstanceProperties ? g_kl.GetInstanceProperties(inst, props) : XR_ERROR_FUNCTION_UNSUPPORTED;
}

static WINAPI XrResult oxr_ResultToString(XrInstance inst, XrResult value, char *buffer) {
    (void)inst;
    if (!buffer) return XR_ERROR_VALIDATION_FAILURE;
    snprintf(buffer, XR_MAX_RESULT_STRING_SIZE, "XR_RESULT_%d", (int)value);
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_StructureTypeToString(XrInstance inst, XrStructureType value, char *buffer) {
    (void)inst;
    if (!buffer) return XR_ERROR_VALIDATION_FAILURE;
    snprintf(buffer, XR_MAX_STRUCTURE_NAME_SIZE, "XR_TYPE_%d", (int)value);
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_GetSystem(XrInstance inst, const XrSystemGetInfo *info, XrSystemId *sys) {
    XrResult r = g_kl.GetSystem ? g_kl.GetSystem(inst, info, sys) : XR_ERROR_FUNCTION_UNSUPPORTED;
    vx_log("openxr guest bridge: GetSystem -> r=%d sys=%llu", r, sys ? (unsigned long long)*sys : 0ull);
    return r;
}

static WINAPI XrResult oxr_GetSystemProperties(XrInstance inst, XrSystemId sys, XrSystemProperties *props) {
    if (!g_kl.GetSystemProperties) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!props || props->type != XR_TYPE_SYSTEM_PROPERTIES) return XR_ERROR_VALIDATION_FAILURE;
    void *saved_next = props->next;
    props->next = NULL;
    XrResult r = g_kl.GetSystemProperties(inst, sys, props);
    props->next = saved_next;
    vx_log("openxr guest bridge: GetSystemProperties -> r=%d name='%.64s'", r, props->systemName);
    return r;
}

static WINAPI XrResult oxr_GetD3D11GraphicsRequirementsKHR(XrInstance inst, XrSystemId sys, VX_XrGraphicsRequirementsD3D11KHR *req) {
    if (!req || req->type != VX_XR_TYPE_GRAPHICS_REQUIREMENTS_D3D11_KHR) return XR_ERROR_VALIDATION_FAILURE;
    if (!g_kl.GetMetalGraphicsRequirementsKHR) return XR_ERROR_FUNCTION_UNSUPPORTED;
    XrGraphicsRequirementsMetalKHR mreq = { .type = XR_TYPE_GRAPHICS_REQUIREMENTS_METAL_KHR };
    XrResult r = g_kl.GetMetalGraphicsRequirementsKHR(inst, sys, &mreq);
    vx_log("openxr guest bridge: GetD3D11GraphicsRequirementsKHR -> r=%d", r);
    if (XR_FAILED(r)) return r;
    req->adapterLuid = (VX_LUID){ .LowPart = 0x5658, .HighPart = 0 };   // matches dxgi.m
    req->minFeatureLevel = 0xb000;   // D3D_FEATURE_LEVEL_11_0
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_StringToPath(XrInstance inst, const char *str, XrPath *path) {
    return g_kl.StringToPath ? g_kl.StringToPath(inst, str, path) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_PathToString(XrInstance inst, XrPath path, uint32_t cap, uint32_t *out, char *buf) {
    return g_kl.PathToString ? g_kl.PathToString(inst, path, cap, out, buf) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_CreateActionSet(XrInstance inst, const XrActionSetCreateInfo *info, XrActionSet *set) {
    return g_kl.CreateActionSet ? g_kl.CreateActionSet(inst, info, set) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_DestroyActionSet(XrActionSet set) {
    return g_kl.DestroyActionSet ? g_kl.DestroyActionSet(set) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_CreateAction(XrActionSet set, const XrActionCreateInfo *info, XrAction *action) {
    if (!g_kl.CreateAction) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_ACTION_CREATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrActionCreateInfo copy = *info;
    copy.next = NULL;
    if (copy.countSubactionPaths && copy.subactionPaths) copy.subactionPaths = (const XrPath *)VX_LOW(copy.subactionPaths);
    return g_kl.CreateAction(set, &copy, action);
}
static WINAPI XrResult oxr_DestroyAction(XrAction action) {
    return g_kl.DestroyAction ? g_kl.DestroyAction(action) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_SuggestInteractionProfileBindings(XrInstance inst, const XrInteractionProfileSuggestedBinding *info) {
    if (!g_kl.SuggestInteractionProfileBindings) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_INTERACTION_PROFILE_SUGGESTED_BINDING) return XR_ERROR_VALIDATION_FAILURE;
    XrInteractionProfileSuggestedBinding copy = *info;
    copy.next = NULL;
    if (copy.countSuggestedBindings && copy.suggestedBindings)
        copy.suggestedBindings = (const XrActionSuggestedBinding *)VX_LOW(copy.suggestedBindings);
    XrResult r = g_kl.SuggestInteractionProfileBindings(inst, &copy);
    if (r == XR_ERROR_PATH_UNSUPPORTED) {
        char prof[128] = ""; uint32_t pn = 0;
        if (g_kl.PathToString) g_kl.PathToString(inst, copy.interactionProfile, sizeof prof, &pn, prof);
        vx_log("openxr guest bridge: SuggestInteractionProfileBindings unsupported profile '%s' (%u bindings) -> ignoring gracefully", prof, copy.countSuggestedBindings);
        // UnityOpenXR suggests bindings for many profiles (Vive, Index, Touch, HP, etc.); unsupported profiles are skipped by Unity.
    }
    return r;
}

static WINAPI XrResult oxr_EnumerateViewConfigurations(XrInstance inst, XrSystemId sys, uint32_t cap, uint32_t *cnt, XrViewConfigurationType *out) {
    return g_kl.EnumerateViewConfigurations ? g_kl.EnumerateViewConfigurations(inst, sys, cap, cnt, out) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_GetViewConfigurationProperties(XrInstance inst, XrSystemId sys, XrViewConfigurationType type, XrViewConfigurationProperties *out) {
    return g_kl.GetViewConfigurationProperties ? g_kl.GetViewConfigurationProperties(inst, sys, type, out) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_EnumerateViewConfigurationViews(XrInstance inst, XrSystemId sys, XrViewConfigurationType type, uint32_t cap, uint32_t *cnt, XrViewConfigurationView *views) {
    if (!g_kl.EnumerateViewConfigurationViews) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (views && cap) {
        for (uint32_t i = 0; i < cap; i++) views[i].next = NULL;
    }
    return g_kl.EnumerateViewConfigurationViews(inst, sys, type, cap, cnt, views);
}
static WINAPI XrResult oxr_EnumerateEnvironmentBlendModes(XrInstance inst, XrSystemId sys, XrViewConfigurationType type, uint32_t cap, uint32_t *cnt, XrEnvironmentBlendMode *out) {
    return g_kl.EnumerateEnvironmentBlendModes ? g_kl.EnumerateEnvironmentBlendModes(inst, sys, type, cap, cnt, out) : XR_ERROR_FUNCTION_UNSUPPORTED;
}

static WINAPI XrResult oxr_CreateSession(XrInstance inst, const XrSessionCreateInfo *info, XrSession *session) {
    if (!g_kl.CreateSession || !g_oxr.configured) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || !session || info->type != XR_TYPE_SESSION_CREATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    *session = XR_NULL_HANDLE;
    const VX_XrGraphicsBindingD3D11KHR *d3d_bind = NULL;
    const XrBaseInStructure *cur = info->next ? (const XrBaseInStructure *)VX_LOW(info->next) : NULL;
    while (cur) {
        if (cur->type == VX_XR_TYPE_GRAPHICS_BINDING_D3D11_KHR) {
            d3d_bind = (const VX_XrGraphicsBindingD3D11KHR *)cur;
            break;
        }
        cur = cur->next ? (const XrBaseInStructure *)VX_LOW(cur->next) : NULL;
    }
    if (!d3d_bind || !d3d_bind->device) return XR_ERROR_GRAPHICS_DEVICE_INVALID;
    d3d_device *dev = (d3d_device *)VX_LOW(d3d_bind->device);
    if (!dev || dev->base.kind != K_DEVICE || !dev->mtl || dev->mtl != g_oxr.device) {
        vx_log("openxr guest bridge: CreateSession device mismatch dev=%p mtl=%p host=%p",
               (void *)dev, dev ? dev->mtl : NULL, g_oxr.device);
        return XR_ERROR_GRAPHICS_DEVICE_INVALID;
    }
    XrGraphicsBindingMetalKHR metal_bind = {
        .type = XR_TYPE_GRAPHICS_BINDING_METAL_KHR,
        .next = NULL,
        .commandQueue = g_oxr.queue,
    };
    XrSessionCreateInfo native_info = *info;
    native_info.next = &metal_bind;
    XrResult r = g_kl.CreateSession(inst, &native_info, session);
    if (XR_SUCCEEDED(r) && *session) {
        for (unsigned i = 0; i < OXR_MAX_SESSIONS; i++) {
            if (!g_sessions[i].live) {
                g_sessions[i].live = 1;
                g_sessions[i].native = *session;
                d3d_addref(&dev->base);
                g_sessions[i].dev = dev;
                break;
            }
        }
    }
    vx_log("openxr guest bridge: CreateSession -> r=%d session=%p", r, (void *)*session);
    return r;
}

static WINAPI XrResult oxr_DestroySession(XrSession session) {
    if (!g_kl.DestroySession) return XR_ERROR_FUNCTION_UNSUPPORTED;
    for (unsigned i = 0; i < OXR_MAX_SWAPCHAINS; i++)
        if (g_swapchains[i].live && g_swapchains[i].session == session) free_swapchain_slot(&g_swapchains[i]);
    remove_session_spaces(session);
    XrResult r = g_kl.DestroySession(session);
    if (XR_SUCCEEDED(r)) {
        for (unsigned i = 0; i < OXR_MAX_SESSIONS; i++) {
            if (g_sessions[i].live && g_sessions[i].native == session) {
                if (g_sessions[i].dev) d3d_release(&g_sessions[i].dev->base);
                g_sessions[i].live = 0;
            }
        }
    }
    return r;
}

static WINAPI XrResult oxr_BeginSession(XrSession session, const XrSessionBeginInfo *info) {
    if (!g_kl.BeginSession) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_SESSION_BEGIN_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrSessionBeginInfo copy = *info; copy.next = NULL;
    return g_kl.BeginSession(session, &copy);
}
static WINAPI XrResult oxr_EndSession(XrSession session) { return g_kl.EndSession ? g_kl.EndSession(session) : XR_ERROR_FUNCTION_UNSUPPORTED; }
static WINAPI XrResult oxr_RequestExitSession(XrSession session) { return g_kl.RequestExitSession ? g_kl.RequestExitSession(session) : XR_ERROR_FUNCTION_UNSUPPORTED; }
static WINAPI XrResult oxr_PollEvent(XrInstance inst, XrEventDataBuffer *buf) { return g_kl.PollEvent ? g_kl.PollEvent(inst, buf) : XR_ERROR_FUNCTION_UNSUPPORTED; }

static WINAPI XrResult oxr_EnumerateReferenceSpaces(XrSession session, uint32_t cap, uint32_t *cnt, XrReferenceSpaceType *out) {
    return g_kl.EnumerateReferenceSpaces ? g_kl.EnumerateReferenceSpaces(session, cap, cnt, out) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_CreateReferenceSpace(XrSession session, const XrReferenceSpaceCreateInfo *info, XrSpace *space) {
    if (!g_kl.CreateReferenceSpace) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_REFERENCE_SPACE_CREATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrReferenceSpaceCreateInfo copy = *info; copy.next = NULL;
    // Align LOCAL to the user's initial calibrated eye pose (OpenXR spec: LOCAL origin is near initial head, y ≈ 0,
    // not ARKit's floor at y = +1.1..1.6 m, which otherwise double-counts Unity XROrigin's m_CameraYOffset), and align
    // LOCAL_FLOOR's horizontal origin/yaw with LOCAL/STAGE (Klepton's core already supplies stage.y for LOCAL_FLOOR).
    float orig[7];
    if (vx_xros_fixture_head_origin(orig)) {
        if (info->referenceSpaceType == XR_REFERENCE_SPACE_TYPE_LOCAL) {
            XrPosef local_origin = { .orientation = { orig[3], orig[4], orig[5], orig[6] },
                                     .position = { orig[0], orig[1], orig[2] } };
            copy.poseInReferenceSpace = oxr_pose_compose(local_origin, info->poseInReferenceSpace);
        } else if (info->referenceSpaceType == XR_REFERENCE_SPACE_TYPE_LOCAL_FLOOR) {
            XrPosef horiz = { .orientation = { orig[3], orig[4], orig[5], orig[6] },
                              .position = { orig[0], 0.f, orig[2] } };
            copy.poseInReferenceSpace = oxr_pose_compose(horiz, info->poseInReferenceSpace);
        }
    }
    XrResult r = g_kl.CreateReferenceSpace(session, &copy, space);
    static int logged;
    if (XR_FAILED(r)) vx_log("openxr guest bridge: CreateReferenceSpace type=%d failed r=%d", (int)info->referenceSpaceType, r);
    else {
        if (space) record_ref_space(*space, session, info->referenceSpaceType, copy.poseInReferenceSpace);
        if (logged++ < 32) vx_log("openxr guest bridge: CreateReferenceSpace type=%d in_y=%.3f eff_y=%.3f -> space=%p",
                                  (int)info->referenceSpaceType, (double)info->poseInReferenceSpace.position.y,
                                  (double)copy.poseInReferenceSpace.position.y, space ? (void *)*space : NULL);
    }
    return r;
}
static WINAPI XrResult oxr_CreateActionSpace(XrSession session, const XrActionSpaceCreateInfo *info, XrSpace *space) {
    if (!g_kl.CreateActionSpace) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_ACTION_SPACE_CREATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrActionSpaceCreateInfo copy = *info; copy.next = NULL;
    return g_kl.CreateActionSpace(session, &copy, space);
}
static WINAPI XrResult oxr_DestroySpace(XrSpace space) {
    remove_ref_space(space);
    return g_kl.DestroySpace ? g_kl.DestroySpace(space) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static XrTime g_last_predicted_time;

static WINAPI XrResult oxr_LocateSpace(XrSpace space, XrSpace base, XrTime time, XrSpaceLocation *loc) {
    if (!g_kl.LocateSpace) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!loc || loc->type != XR_TYPE_SPACE_LOCATION) return XR_ERROR_VALIDATION_FAILURE;
    void *saved_next = loc->next;
    void *vel_next = NULL;
    XrSpaceVelocity *vel = NULL;
    if (saved_next) {
        XrSpaceVelocity *cand = (XrSpaceVelocity *)VX_LOW(saved_next);
        if (cand->type == XR_TYPE_SPACE_VELOCITY) {
            vel = cand;
            vel_next = vel->next;
            vel->next = NULL;
            loc->next = vel;
        } else {
            loc->next = NULL;
        }
    }
    XrResult r = g_kl.LocateSpace(space, base, time, loc);
    if (r == XR_ERROR_TIME_INVALID && g_last_predicted_time > 0) {
        XrResult r2 = g_kl.LocateSpace(space, base, g_last_predicted_time, loc);
        if (XR_SUCCEEDED(r2)) r = r2;
    }
    if (r == XR_ERROR_TIME_INVALID) {
        // Between EndFrame and the next WaitFrame (e.g. during scene loads when UnityOpenXR's SetAppSpace validates
        // LOCAL_FLOOR with xrLocateSpace(VIEW, LOCAL_FLOOR, ...)), Klepton has no active frame ticket and returns
        // XR_ERROR_TIME_INVALID. Resolve reference-space queries from the fixture's latest valid poses instead of
        // returning locationFlags = 0 (which causes UnityOpenXR to reject LOCAL_FLOOR and fall back to Device/LOCAL).
        XrReferenceSpaceType stype = 0, btype = 0;
        XrPosef soff = {0}, boff = {0};
        float hp[7], sp[7];
        uint64_t hflags = 0;
        int st_valid = 0;
        if (lookup_ref_space(space, &stype, &soff) && lookup_ref_space(base, &btype, &boff) &&
            vx_xros_fixture_latest_poses(hp, &hflags, sp, &st_valid)) {
            XrPosef head_pose = { .orientation = { hp[3], hp[4], hp[5], hp[6] }, .position = { hp[0], hp[1], hp[2] } };
            XrPosef stage_pose = { .orientation = { sp[3], sp[4], sp[5], sp[6] }, .position = { sp[0], sp[1], sp[2] } };
            XrPosef a, b;
            XrSpaceLocationFlags fa = 0, fb = 0;
            if (oxr_local_from_ref_space(stype, soff, &head_pose, hflags, &stage_pose, st_valid, &a, &fa) &&
                oxr_local_from_ref_space(btype, boff, &head_pose, hflags, &stage_pose, st_valid, &b, &fb)) {
                loc->pose = oxr_pose_relative(b, a);
                loc->locationFlags = fa & fb;
                if (vel) vel->velocityFlags = 0;
                static int fb_logged;
                if (fb_logged++ < 16)
                    vx_log("openxr guest bridge: LocateSpace out-of-frame fallback type=%d in base=%d -> flags=0x%llx pos=(%.3f,%.3f,%.3f)",
                           (int)stype, (int)btype, (unsigned long long)loc->locationFlags,
                           (double)loc->pose.position.x, (double)loc->pose.position.y, (double)loc->pose.position.z);
                r = XR_SUCCESS;
            }
        }
    }
    if (r == XR_ERROR_TIME_INVALID) {
        loc->locationFlags = 0;
        loc->pose = (XrPosef){ .orientation = { 0.f, 0.f, 0.f, 1.f }, .position = { 0.f, 0.f, 0.f } };
        if (vel) { vel->velocityFlags = 0; }
        r = XR_SUCCESS;
    }
    if (vel) vel->next = vel_next;
    loc->next = saved_next;
    return r;
}
static WINAPI XrResult oxr_GetReferenceSpaceBoundsRect(XrSession session, XrReferenceSpaceType type, XrExtent2Df *bounds) {
    (void)session;
    if (!bounds) return XR_ERROR_VALIDATION_FAILURE;
    if (type == XR_REFERENCE_SPACE_TYPE_STAGE) {
        bounds->width = 2.0f; bounds->height = 2.0f;
        return XR_SUCCESS;
    }
    bounds->width = 0.f; bounds->height = 0.f;
    return XR_SPACE_BOUNDS_UNAVAILABLE;
}

static WINAPI XrResult oxr_EnumerateSwapchainFormats(XrSession session, uint32_t cap, uint32_t *cnt, int64_t *formats) {
    if (!g_kl.EnumerateSwapchainFormats) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!cnt) return XR_ERROR_VALIDATION_FAILURE;
    uint32_t kl_n = 0;
    XrResult r = g_kl.EnumerateSwapchainFormats(session, 0, &kl_n, NULL);
    if (XR_FAILED(r)) return r;
    int64_t kl_fmts[32];
    if (kl_n > 32) kl_n = 32;
    r = g_kl.EnumerateSwapchainFormats(session, kl_n, &kl_n, kl_fmts);
    if (XR_FAILED(r)) return r;
    int64_t dxgi[32];
    uint32_t have = 0;
    // Prefer sRGB first so Unity linear rendering gets hardware sRGB.
    for (int pass = 0; pass < 2; pass++) {
        for (uint32_t i = 0; i < kl_n && have < 32; i++) {
            uint32_t d = mtl_to_dxgi(kl_fmts[i]);
            if (!d) continue;
            int is_srgb = (d == 29 || d == 91);
            if ((pass == 0 && is_srgb) || (pass == 1 && !is_srgb)) dxgi[have++] = (int64_t)d;
        }
    }
    *cnt = have;
    if (!cap) return XR_SUCCESS;
    if (cap < have) return XR_ERROR_SIZE_INSUFFICIENT;
    if (!formats) return XR_ERROR_VALIDATION_FAILURE;
    memcpy(formats, dxgi, have * sizeof(int64_t));
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_CreateSwapchain(XrSession session, const XrSwapchainCreateInfo *info, XrSwapchain *swapchain) {
    if (!g_kl.CreateSwapchain || !g_kl.EnumerateSwapchainImages) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || !swapchain || info->type != XR_TYPE_SWAPCHAIN_CREATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    *swapchain = XR_NULL_HANDLE;
    d3d_device *dev = session_device(session);
    if (!dev) return XR_ERROR_HANDLE_INVALID;
    uint32_t tex_dxgi = 0;
    MTLPixelFormat mtl_fmt = dxgi_to_mtl((uint32_t)info->format, &tex_dxgi);
    if (mtl_fmt == MTLPixelFormatInvalid) {
        vx_log("openxr guest bridge: CreateSwapchain unsupported format %lld", (long long)info->format);
        return XR_ERROR_SWAPCHAIN_FORMAT_UNSUPPORTED;
    }
    oxr_swapchain *sc = NULL;
    for (unsigned i = 0; i < OXR_MAX_SWAPCHAINS; i++) if (!g_swapchains[i].live) { sc = &g_swapchains[i]; break; }
    if (!sc) return XR_ERROR_LIMIT_REACHED;

    XrSwapchainCreateInfo native_info = *info;
    native_info.next = NULL;
    native_info.createFlags = 0;
    native_info.format = (int64_t)mtl_fmt;
    native_info.sampleCount = 1;
    native_info.mipCount = 1;
    XrSwapchainUsageFlags allowed = XR_SWAPCHAIN_USAGE_COLOR_ATTACHMENT_BIT | XR_SWAPCHAIN_USAGE_SAMPLED_BIT |
                                    XR_SWAPCHAIN_USAGE_TRANSFER_SRC_BIT | XR_SWAPCHAIN_USAGE_TRANSFER_DST_BIT;
    native_info.usageFlags = (info->usageFlags & allowed);
    if (!native_info.usageFlags) native_info.usageFlags = XR_SWAPCHAIN_USAGE_COLOR_ATTACHMENT_BIT | XR_SWAPCHAIN_USAGE_SAMPLED_BIT;

    XrSwapchain native_sc = XR_NULL_HANDLE;
    XrResult r = g_kl.CreateSwapchain(session, &native_info, &native_sc);
    if (XR_FAILED(r)) return r;

    XrSwapchainImageMetalKHR kl_imgs[OXR_SWAPCHAIN_IMAGES];
    for (unsigned i = 0; i < OXR_SWAPCHAIN_IMAGES; i++) kl_imgs[i] = (XrSwapchainImageMetalKHR){ .type = XR_TYPE_SWAPCHAIN_IMAGE_METAL_KHR };
    uint32_t img_cnt = 0;
    r = g_kl.EnumerateSwapchainImages(native_sc, OXR_SWAPCHAIN_IMAGES, &img_cnt, (XrSwapchainImageBaseHeader *)kl_imgs);
    if (XR_FAILED(r) || img_cnt != OXR_SWAPCHAIN_IMAGES) {
        g_kl.DestroySwapchain(native_sc);
        return XR_FAILED(r) ? r : XR_ERROR_RUNTIME_FAILURE;
    }

    sc->live = 1;
    sc->session = session;
    d3d_addref(&dev->base);
    sc->dev = dev;
    sc->native = native_sc;
    sc->width = info->width;
    sc->height = info->height;
    sc->array_size = info->arraySize;
    sc->dxgi_format = tex_dxgi;
    sc->mtl_format = mtl_fmt;
    sc->fifo_count = 0;

    uint32_t desc[TD_COUNT] = {0};
    desc[TD_WIDTH] = info->width;
    desc[TD_HEIGHT] = info->height;
    desc[TD_MIPS] = 1;
    desc[TD_ARRAY] = info->arraySize;
    desc[TD_FORMAT] = tex_dxgi;
    desc[TD_SAMPLES] = 1;
    desc[TD_BIND] = 0x28;   // D3D11_BIND_SHADER_RESOURCE | D3D11_BIND_RENDER_TARGET
    for (unsigned i = 0; i < OXR_SWAPCHAIN_IMAGES; i++) {
        HRESULT hr = 0;
        sc->kl_tex[i] = kl_imgs[i].texture;
        sc->d3d_tex[i] = d3d_texture_create(dev, desc, &hr);
        if (!sc->d3d_tex[i]) {
            g_kl.DestroySwapchain(native_sc);
            free_swapchain_slot(sc);
            return XR_ERROR_OUT_OF_MEMORY;
        }
    }
    *swapchain = (XrSwapchain)sc;
    vx_log("openxr guest bridge: CreateSwapchain %ux%u array=%u dxgi=%u -> %p",
           info->width, info->height, info->arraySize, tex_dxgi, (void *)sc);
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_DestroySwapchain(XrSwapchain swapchain) {
    oxr_swapchain *sc = lookup_swapchain(swapchain);
    if (!sc) return XR_ERROR_HANDLE_INVALID;
    XrResult r = g_kl.DestroySwapchain(sc->native);
    if (XR_SUCCEEDED(r)) free_swapchain_slot(sc);
    return r;
}

static WINAPI XrResult oxr_EnumerateSwapchainImages(XrSwapchain swapchain, uint32_t cap, uint32_t *cnt, XrSwapchainImageBaseHeader *images) {
    oxr_swapchain *sc = lookup_swapchain(swapchain);
    if (!sc) return XR_ERROR_HANDLE_INVALID;
    if (!cnt) return XR_ERROR_VALIDATION_FAILURE;
    *cnt = OXR_SWAPCHAIN_IMAGES;
    if (!cap) return XR_SUCCESS;
    if (cap < OXR_SWAPCHAIN_IMAGES) return XR_ERROR_SIZE_INSUFFICIENT;
    if (!images) return XR_ERROR_VALIDATION_FAILURE;
    VX_XrSwapchainImageD3D11KHR *d3d_imgs = (VX_XrSwapchainImageD3D11KHR *)images;
    for (unsigned i = 0; i < OXR_SWAPCHAIN_IMAGES; i++) {
        if (d3d_imgs[i].type != VX_XR_TYPE_SWAPCHAIN_IMAGE_D3D11_KHR) return XR_ERROR_VALIDATION_FAILURE;
        d3d_imgs[i].texture = (void *)(uintptr_t)vx_unlow((uint64_t)(uintptr_t)sc->d3d_tex[i]);
    }
    return XR_SUCCESS;
}

static WINAPI XrResult oxr_AcquireSwapchainImage(XrSwapchain swapchain, const XrSwapchainImageAcquireInfo *info, uint32_t *index) {
    oxr_swapchain *sc = lookup_swapchain(swapchain);
    if (!sc || !g_kl.AcquireSwapchainImage) return XR_ERROR_HANDLE_INVALID;
    XrSwapchainImageAcquireInfo copy = info ? *info : (XrSwapchainImageAcquireInfo){ .type = XR_TYPE_SWAPCHAIN_IMAGE_ACQUIRE_INFO };
    copy.next = NULL;
    XrResult r = g_kl.AcquireSwapchainImage(sc->native, info ? &copy : NULL, index);
    if (XR_SUCCEEDED(r) && index && sc->fifo_count < OXR_SWAPCHAIN_IMAGES) sc->fifo[sc->fifo_count++] = (uint8_t)*index;
    return r;
}

static WINAPI XrResult oxr_WaitSwapchainImage(XrSwapchain swapchain, const XrSwapchainImageWaitInfo *info) {
    oxr_swapchain *sc = lookup_swapchain(swapchain);
    if (!sc || !g_kl.WaitSwapchainImage) return XR_ERROR_HANDLE_INVALID;
    if (!info || info->type != XR_TYPE_SWAPCHAIN_IMAGE_WAIT_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrSwapchainImageWaitInfo copy = *info; copy.next = NULL;
    return g_kl.WaitSwapchainImage(sc->native, &copy);
}

static WINAPI XrResult oxr_ReleaseSwapchainImage(XrSwapchain swapchain, const XrSwapchainImageReleaseInfo *info) {
    oxr_swapchain *sc = lookup_swapchain(swapchain);
    if (!sc || !g_kl.ReleaseSwapchainImage) return XR_ERROR_HANDLE_INVALID;
    if (!sc->fifo_count) return XR_ERROR_CALL_ORDER_INVALID;
    unsigned idx = sc->fifo[0];
    d3d_texture *t = sc->d3d_tex[idx];
    d3d_device *dev = sc->dev;
    id<MTLTexture> src = (__bridge id<MTLTexture>)t->mtl;
    id<MTLTexture> dst = (__bridge id<MTLTexture>)sc->kl_tex[idx];
    if (!src || !dst) { vx_log("oxr_ReleaseSwapchainImage: missing src/dst"); return XR_ERROR_RUNTIME_FAILURE; }

    pthread_mutex_lock(&g_lock);
    if (!g_oxr.event) {
        id<MTLSharedEvent> ev = [(__bridge id<MTLDevice>)g_oxr.device newSharedEvent];
        if (!ev) { pthread_mutex_unlock(&g_lock); vx_log("oxr_ReleaseSwapchainImage: newSharedEvent failed"); return XR_ERROR_RUNTIME_FAILURE; }
        g_oxr.event = (void *)CFBridgingRetain(ev);
    }
    uint64_t target = 0, v1;
    if (g_oxr.last_dev == dev && g_oxr.last_signal &&
        __atomic_load_n(&dev->producer_submitted, __ATOMIC_ACQUIRE) == g_oxr.last_target &&
        !((d3d_context *)dev->context)->cmd) {
        v1 = g_oxr.last_signal; target = g_oxr.last_target;
    } else {
        v1 = ++g_oxr.event_value;
        if (d3d_flush_signal(dev, g_oxr.event, v1, &target)) { pthread_mutex_unlock(&g_lock); vx_log("oxr_ReleaseSwapchainImage: d3d_flush_signal failed"); return XR_ERROR_RUNTIME_FAILURE; }
        g_oxr.last_dev = dev; g_oxr.last_target = target; g_oxr.last_signal = v1;
    }
    uint64_t v2 = ++g_oxr.event_value;
    void *ev_ptr = g_oxr.event;
    pthread_mutex_unlock(&g_lock);

    id<MTLCommandBuffer> cb = [(__bridge id<MTLCommandQueue>)g_oxr.queue commandBuffer];
    if (!cb) { vx_log("oxr_ReleaseSwapchainImage: commandBuffer nil"); return XR_ERROR_RUNTIME_FAILURE; }
    [cb encodeWaitForEvent:(__bridge id<MTLEvent>)ev_ptr value:v1];
    id<MTLBlitCommandEncoder> blit = [cb blitCommandEncoder];
    if (!blit) { vx_log("oxr_ReleaseSwapchainImage: blitCommandEncoder nil"); return XR_ERROR_RUNTIME_FAILURE; }
    NSUInteger slices = sc->array_size < src.arrayLength ? sc->array_size : src.arrayLength;
    if (dst.arrayLength < slices) slices = dst.arrayLength;
    for (NSUInteger sl = 0; sl < slices; sl++) {
        [blit copyFromTexture:src sourceSlice:sl sourceLevel:0 sourceOrigin:MTLOriginMake(0, 0, 0)
                   sourceSize:MTLSizeMake(sc->width, sc->height, 1) toTexture:dst destinationSlice:sl
             destinationLevel:0 destinationOrigin:MTLOriginMake(0, 0, 0)];
    }
    [blit endEncoding];
    [cb encodeSignalEvent:(__bridge id<MTLEvent>)ev_ptr value:v2];
    d3d_addref(&dev->base);
    objc_setAssociatedObject(cb, @selector(vxProducersOK), [[VXOXRProducers alloc] initWithDevice:dev target:target], OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    [cb addCompletedHandler:^(id<MTLCommandBuffer> done) {
        if (done.status != MTLCommandBufferStatusCompleted || done.error)
            vx_log("oxr_ReleaseSwapchainImage: copy cb failed status=%ld err=%s", (long)done.status, done.error ? done.error.localizedDescription.UTF8String : "nil");
        d3d_xr_guard_clear(dev, v2);
        d3d_release(&dev->base);
    }];
    [cb commit];
    d3d_xr_guard_set(dev, ev_ptr, v2);

    XrResult rr = g_oxr.record(g_oxr.record_ctx, (__bridge void *)dst, (__bridge void *)cb);
    if (rr) { vx_log("oxr_ReleaseSwapchainImage: record failed rr=%d", rr); return XR_ERROR_RUNTIME_FAILURE; }

    XrSwapchainImageReleaseInfo copy = info ? *info : (XrSwapchainImageReleaseInfo){ .type = XR_TYPE_SWAPCHAIN_IMAGE_RELEASE_INFO };
    copy.next = NULL;
    XrResult r = g_kl.ReleaseSwapchainImage(sc->native, info ? &copy : NULL);
    if (XR_FAILED(r)) vx_log("oxr_ReleaseSwapchainImage: g_kl.ReleaseSwapchainImage failed r=%d", r);
    if (XR_SUCCEEDED(r)) {
        sc->fifo_count--;
        memmove(sc->fifo, sc->fifo + 1, sc->fifo_count);
    }
    return r;
}

static WINAPI XrResult oxr_WaitFrame(XrSession session, const XrFrameWaitInfo *info, XrFrameState *state) {
    if (!g_kl.WaitFrame) return XR_ERROR_FUNCTION_UNSUPPORTED;
    XrFrameWaitInfo copy = info ? *info : (XrFrameWaitInfo){ .type = XR_TYPE_FRAME_WAIT_INFO };
    copy.next = NULL;
    void *saved_next = state ? state->next : NULL;
    if (state) state->next = NULL;
    extern __thread int vx_in_wait;
    vx_in_wait++;
    XrResult r = g_kl.WaitFrame(session, info ? &copy : NULL, state);
    vx_in_wait--;
    if (XR_SUCCEEDED(r) && state && state->predictedDisplayTime > 0) g_last_predicted_time = state->predictedDisplayTime;
    if (state) state->next = saved_next;
    return r;
}

static WINAPI XrResult oxr_BeginFrame(XrSession session, const XrFrameBeginInfo *info) {
    if (!g_kl.BeginFrame) return XR_ERROR_FUNCTION_UNSUPPORTED;
    XrFrameBeginInfo copy = info ? *info : (XrFrameBeginInfo){ .type = XR_TYPE_FRAME_BEGIN_INFO };
    copy.next = NULL;
    return g_kl.BeginFrame(session, info ? &copy : NULL);
}

static WINAPI XrResult oxr_EndFrame(XrSession session, const XrFrameEndInfo *info) {
    if (!g_kl.EndFrame) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_FRAME_END_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrFrameEndInfo copy = *info;
    copy.next = NULL;
    if (!info->layerCount) return g_kl.EndFrame(session, &copy);

    const XrCompositionLayerBaseHeader *const *guest_layers = info->layers ?
        (const XrCompositionLayerBaseHeader *const *)VX_LOW(info->layers) : NULL;
    if (!guest_layers) return XR_ERROR_LAYER_INVALID;
    const XrCompositionLayerBaseHeader *first = (const XrCompositionLayerBaseHeader *)VX_LOW(guest_layers[0]);
    if (!first || first->type != XR_TYPE_COMPOSITION_LAYER_PROJECTION) return XR_ERROR_LAYER_INVALID;

    const XrCompositionLayerProjection *gproj = (const XrCompositionLayerProjection *)first;
    const XrCompositionLayerProjectionView *gviews = gproj->views ?
        (const XrCompositionLayerProjectionView *)VX_LOW(gproj->views) : NULL;
    if (!gviews || gproj->viewCount != 2) return XR_ERROR_LAYER_INVALID;

    XrCompositionLayerProjectionView views[2];
    for (unsigned i = 0; i < 2; i++) {
        views[i] = gviews[i];
        views[i].next = NULL;
        oxr_swapchain *sc = lookup_swapchain(views[i].subImage.swapchain);
        if (!sc) return XR_ERROR_HANDLE_INVALID;
        views[i].subImage.swapchain = sc->native;
    }
    XrCompositionLayerProjection proj = *gproj;
    proj.next = NULL;
    proj.layerFlags = 0;
    proj.views = views;
    const XrCompositionLayerBaseHeader *layers[1] = { (const XrCompositionLayerBaseHeader *)&proj };
    copy.layerCount = 1;
    copy.layers = layers;
    return g_kl.EndFrame(session, &copy);
}

static WINAPI XrResult oxr_LocateViews(XrSession session, const XrViewLocateInfo *info, XrViewState *state, uint32_t cap, uint32_t *cnt, XrView *views) {
    if (!g_kl.LocateViews) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_VIEW_LOCATE_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrViewLocateInfo icopy = *info; icopy.next = NULL;
    void *snext = state ? state->next : NULL;
    if (state) state->next = NULL;
    if (views && cap) for (uint32_t i = 0; i < cap; i++) views[i].next = NULL;
    XrResult r = g_kl.LocateViews(session, &icopy, state, cap, cnt, views);
    static int lv_logged;
    static XrSpace lv_last_space;
    if (XR_SUCCEEDED(r) && views && cap > 0 && (lv_logged < 5 || (info->space != lv_last_space && lv_logged < 32))) {
        lv_logged++;
        lv_last_space = info->space;
        XrReferenceSpaceType stype = 0;
        int known = lookup_ref_space(info->space, &stype, NULL);
        vx_log("openxr guest bridge: LocateViews[%d] space=%p (type=%d) flags=0x%llx eye0_pos=(%.3f,%.3f,%.3f)",
               lv_logged, (void *)info->space, known ? (int)stype : -1, (unsigned long long)(state ? state->viewStateFlags : 0),
               (double)views[0].pose.position.x, (double)views[0].pose.position.y, (double)views[0].pose.position.z);
    }
    if (state) state->next = snext;
    return r;
}

static WINAPI XrResult oxr_AttachSessionActionSets(XrSession session, const XrSessionActionSetsAttachInfo *info) {
    if (!g_kl.AttachSessionActionSets) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_SESSION_ACTION_SETS_ATTACH_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrSessionActionSetsAttachInfo copy = *info; copy.next = NULL;
    if (copy.countActionSets && copy.actionSets) copy.actionSets = (const XrActionSet *)VX_LOW(copy.actionSets);
    return g_kl.AttachSessionActionSets(session, &copy);
}

static WINAPI XrResult oxr_SyncActions(XrSession session, const XrActionsSyncInfo *info) {
    if (!g_kl.SyncActions) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_ACTIONS_SYNC_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrActionsSyncInfo copy = *info; copy.next = NULL;
    XrActiveActionSet local_sets[32];
    if (copy.countActiveActionSets && copy.activeActionSets) {
        const XrActiveActionSet *src = (const XrActiveActionSet *)VX_LOW(copy.activeActionSets);
        uint32_t out_n = 0;
        for (uint32_t i = 0; i < copy.countActiveActionSets && out_n < 32; i++) {
            XrActionSet aset = src[i].actionSet;
            int dup = 0;
            for (uint32_t j = 0; j < out_n; j++) if (local_sets[j].actionSet == aset) { dup = 1; break; }
            if (!dup) local_sets[out_n++] = (XrActiveActionSet){ .actionSet = aset, .subactionPath = XR_NULL_PATH };
        }
        copy.countActiveActionSets = out_n;
        copy.activeActionSets = local_sets;
    }
    return g_kl.SyncActions(session, &copy);
}

static WINAPI XrResult oxr_ApplyHapticFeedback(XrSession session, const XrHapticActionInfo *info, const XrHapticBaseHeader *fb) {
    if (!g_kl.ApplyHapticFeedback) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_HAPTIC_ACTION_INFO || !fb) return XR_ERROR_VALIDATION_FAILURE;
    XrHapticActionInfo icopy = *info; icopy.next = NULL;
    XrHapticVibration vcopy = *(const XrHapticVibration *)fb; vcopy.next = NULL;
    return g_kl.ApplyHapticFeedback(session, &icopy, (const XrHapticBaseHeader *)&vcopy);
}
static WINAPI XrResult oxr_StopHapticFeedback(XrSession session, const XrHapticActionInfo *info) {
    if (!g_kl.StopHapticFeedback) return XR_ERROR_FUNCTION_UNSUPPORTED;
    if (!info || info->type != XR_TYPE_HAPTIC_ACTION_INFO) return XR_ERROR_VALIDATION_FAILURE;
    XrHapticActionInfo icopy = *info; icopy.next = NULL;
    return g_kl.StopHapticFeedback(session, &icopy);
}
static WINAPI XrResult oxr_GetCurrentInteractionProfile(XrSession session, XrPath hand, XrInteractionProfileState *state) {
    return g_kl.GetCurrentInteractionProfile ? g_kl.GetCurrentInteractionProfile(session, hand, state) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_GetActionStateBoolean(XrSession session, const XrActionStateGetInfo *info, XrActionStateBoolean *state) {
    return g_kl.GetActionStateBoolean ? g_kl.GetActionStateBoolean(session, info, state) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_GetActionStateFloat(XrSession session, const XrActionStateGetInfo *info, XrActionStateFloat *state) {
    return g_kl.GetActionStateFloat ? g_kl.GetActionStateFloat(session, info, state) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_GetActionStateVector2f(XrSession session, const XrActionStateGetInfo *info, XrActionStateVector2f *state) {
    return g_kl.GetActionStateVector2f ? g_kl.GetActionStateVector2f(session, info, state) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_GetActionStatePose(XrSession session, const XrActionStateGetInfo *info, XrActionStatePose *state) {
    return g_kl.GetActionStatePose ? g_kl.GetActionStatePose(session, info, state) : XR_ERROR_FUNCTION_UNSUPPORTED;
}
static WINAPI XrResult oxr_EnumerateBoundSourcesForAction(XrSession session, const XrBoundSourcesForActionEnumerateInfo *info,
                                                         uint32_t cap, uint32_t *cnt, XrPath *sources) {
    (void)session; (void)info; (void)cap; (void)sources;
    if (!cnt) return XR_ERROR_VALIDATION_FAILURE;
    *cnt = 0;
    return XR_SUCCESS;
}
static WINAPI XrResult oxr_GetInputSourceLocalizedName(XrSession session, const XrInputSourceLocalizedNameGetInfo *info,
                                                      uint32_t cap, uint32_t *cnt, char *buf) {
    if (!info || !cnt) return XR_ERROR_VALIDATION_FAILURE;
    char tmp[256] = "Controller";
    uint32_t len = 0;
    if (g_kl.PathToString && g_kl.instance) g_kl.PathToString(g_kl.instance, info->sourcePath, sizeof tmp, &len, tmp);
    uint32_t need = (uint32_t)strlen(tmp) + 1;
    *cnt = need;
    if (!cap) return XR_SUCCESS;
    if (cap < need) return XR_ERROR_SIZE_INSUFFICIENT;
    if (!buf) return XR_ERROR_VALIDATION_FAILURE;
    memcpy(buf, tmp, need);
    return XR_SUCCESS;
}
static WINAPI XrResult oxr_GetVisibilityMaskKHR(XrSession session, XrViewConfigurationType type, uint32_t view,
                                                XrVisibilityMaskTypeKHR mask_type, XrVisibilityMaskKHR *out) {
    return g_kl.GetVisibilityMaskKHR ? g_kl.GetVisibilityMaskKHR(session, type, view, mask_type, out) : XR_ERROR_FUNCTION_UNSUPPORTED;
}

static WINAPI XrResult oxr_GetInstanceProcAddr(XrInstance instance, const char *name, PFN_xrVoidFunction *fn) {
    if (!fn || !name) return XR_ERROR_VALIDATION_FAILURE;
    *fn = NULL;
    if (!g_oxr.configured) return XR_ERROR_RUNTIME_UNAVAILABLE;
#define MAP(n, f) if (!strcmp(name, n)) { *fn = (PFN_xrVoidFunction)(f); return XR_SUCCESS; }
    MAP("xrInitializeLoaderKHR", oxr_InitializeLoaderKHR)
    MAP("xrEnumerateApiLayerProperties", oxr_EnumerateApiLayerProperties)
    MAP("xrEnumerateInstanceExtensionProperties", oxr_EnumerateInstanceExtensionProperties)
    MAP("xrCreateInstance", oxr_CreateInstance)
    if (instance == XR_NULL_HANDLE) return XR_ERROR_HANDLE_INVALID;
    MAP("xrGetInstanceProcAddr", oxr_GetInstanceProcAddr)
    MAP("xrDestroyInstance", oxr_DestroyInstance)
    MAP("xrGetInstanceProperties", oxr_GetInstanceProperties)
    MAP("xrResultToString", oxr_ResultToString)
    MAP("xrStructureTypeToString", oxr_StructureTypeToString)
    MAP("xrGetSystem", oxr_GetSystem)
    MAP("xrGetSystemProperties", oxr_GetSystemProperties)
    MAP("xrGetD3D11GraphicsRequirementsKHR", oxr_GetD3D11GraphicsRequirementsKHR)
    MAP("xrStringToPath", oxr_StringToPath)
    MAP("xrPathToString", oxr_PathToString)
    MAP("xrCreateActionSet", oxr_CreateActionSet)
    MAP("xrDestroyActionSet", oxr_DestroyActionSet)
    MAP("xrCreateAction", oxr_CreateAction)
    MAP("xrDestroyAction", oxr_DestroyAction)
    MAP("xrSuggestInteractionProfileBindings", oxr_SuggestInteractionProfileBindings)
    MAP("xrEnumerateViewConfigurations", oxr_EnumerateViewConfigurations)
    MAP("xrGetViewConfigurationProperties", oxr_GetViewConfigurationProperties)
    MAP("xrEnumerateViewConfigurationViews", oxr_EnumerateViewConfigurationViews)
    MAP("xrEnumerateEnvironmentBlendModes", oxr_EnumerateEnvironmentBlendModes)
    MAP("xrCreateSession", oxr_CreateSession)
    MAP("xrDestroySession", oxr_DestroySession)
    MAP("xrBeginSession", oxr_BeginSession)
    MAP("xrEndSession", oxr_EndSession)
    MAP("xrRequestExitSession", oxr_RequestExitSession)
    MAP("xrPollEvent", oxr_PollEvent)
    MAP("xrEnumerateReferenceSpaces", oxr_EnumerateReferenceSpaces)
    MAP("xrCreateReferenceSpace", oxr_CreateReferenceSpace)
    MAP("xrCreateActionSpace", oxr_CreateActionSpace)
    MAP("xrDestroySpace", oxr_DestroySpace)
    MAP("xrLocateSpace", oxr_LocateSpace)
    MAP("xrGetReferenceSpaceBoundsRect", oxr_GetReferenceSpaceBoundsRect)
    MAP("xrEnumerateSwapchainFormats", oxr_EnumerateSwapchainFormats)
    MAP("xrCreateSwapchain", oxr_CreateSwapchain)
    MAP("xrDestroySwapchain", oxr_DestroySwapchain)
    MAP("xrEnumerateSwapchainImages", oxr_EnumerateSwapchainImages)
    MAP("xrAcquireSwapchainImage", oxr_AcquireSwapchainImage)
    MAP("xrWaitSwapchainImage", oxr_WaitSwapchainImage)
    MAP("xrReleaseSwapchainImage", oxr_ReleaseSwapchainImage)
    MAP("xrWaitFrame", oxr_WaitFrame)
    MAP("xrBeginFrame", oxr_BeginFrame)
    MAP("xrEndFrame", oxr_EndFrame)
    MAP("xrLocateViews", oxr_LocateViews)
    MAP("xrAttachSessionActionSets", oxr_AttachSessionActionSets)
    MAP("xrSyncActions", oxr_SyncActions)
    MAP("xrApplyHapticFeedback", oxr_ApplyHapticFeedback)
    MAP("xrStopHapticFeedback", oxr_StopHapticFeedback)
    MAP("xrGetCurrentInteractionProfile", oxr_GetCurrentInteractionProfile)
    MAP("xrGetActionStateBoolean", oxr_GetActionStateBoolean)
    MAP("xrGetActionStateFloat", oxr_GetActionStateFloat)
    MAP("xrGetActionStateVector2f", oxr_GetActionStateVector2f)
    MAP("xrGetActionStatePose", oxr_GetActionStatePose)
    MAP("xrEnumerateBoundSourcesForAction", oxr_EnumerateBoundSourcesForAction)
    MAP("xrGetInputSourceLocalizedName", oxr_GetInputSourceLocalizedName)
    MAP("xrGetVisibilityMaskKHR", oxr_GetVisibilityMaskKHR)
#undef MAP
    vx_log("openxr guest bridge: GetInstanceProcAddr(%p, %s) UNSUPPORTED", (void *)instance, name);
    return XR_ERROR_FUNCTION_UNSUPPORTED;
}

static const vx_export g_openxr_exports[] = {
    { "xrGetInstanceProcAddr", (void *)oxr_GetInstanceProcAddr },
    { "xrEnumerateApiLayerProperties", (void *)oxr_EnumerateApiLayerProperties },
    { "xrEnumerateInstanceExtensionProperties", (void *)oxr_EnumerateInstanceExtensionProperties },
    { "xrCreateInstance", (void *)oxr_CreateInstance },
    { "xrInitializeLoaderKHR", (void *)oxr_InitializeLoaderKHR },
};

const vx_export *vx_openxr_exports(size_t *count) {
    if (count) *count = sizeof g_openxr_exports / sizeof g_openxr_exports[0];
    return g_openxr_exports;
}

#ifdef __aarch64__
#include "thunks/openxr_guest_bridge.m.inc"
#endif
