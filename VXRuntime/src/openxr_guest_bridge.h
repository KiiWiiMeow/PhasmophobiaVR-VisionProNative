#ifndef VX_OPENXR_GUEST_BRIDGE_H
#define VX_OPENXR_GUEST_BRIDGE_H

#include <stddef.h>
#include <stdint.h>
#include "vx.h"
#include <openxr/openxr.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef int (*vx_openxr_record_fn)(void *context, void *texture, void *command_buffer);

int vx_openxr_enabled(void);
int vx_openxr_configure(PFN_xrGetInstanceProcAddr provider, void *device, void *queue,
                        vx_openxr_record_fn record, void *record_context);
const vx_export *vx_openxr_exports(size_t *count);

#ifdef __cplusplus
}
#endif

#endif
