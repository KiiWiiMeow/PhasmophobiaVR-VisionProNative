/* Integration of the xrizer host with the visionOS app's existing immersive compositor (simulator and device). */
#pragma once
#include <stdint.h>
#include "native_vr.h"
#ifdef __cplusplus
extern "C" {
#endif
int vx_xros_fixture_enabled(void);
/* VXRT_XRIZER_XROS_IMMERSIVE=1 (main.m: -xrizer -immersive): the host is the platform's (not the injected test's) and
 * the compositor shows the game's pairs: stereo into a two-view drawable, or, when the drawable has one view (the
 * simulator), side by side in it. Implies vx_xros_fixture_enabled. */
int vx_xros_immersive_enabled(void);
void vx_xros_immersive_set_mono(int mono);
/* JSON fields (no braces): fresh/repeated/stale/missing presentations, eyes drawn, the age (ms) of the pairs shown
 * (compositor presentation time minus the pose time of the pair); the interval counts restart on each call. */
int vx_xros_immersive_stats(char *buf, uint32_t len);
/* Mean age (seconds) of the fresh pairs shown: presentation time minus the pose time the game rendered for. */
double vx_xros_immersive_age_ema(void);
int vx_xros_fixture_start(void *device, void *queue);
/* Per-frame timing record (native_vr_present.m): sample (offer) time, game submit time, and the drain of the shown pairs. */
void vx_xros_timing_offer(uint64_t id, double predicted_display);
void vx_xros_timing_submit(uint64_t id);
int vx_xros_timing_submitted(void);
int vx_xros_load_stage(void);
void vx_xros_set_paused(int paused);   /* the app's layer is paused/invalidated: WaitFrame blocks for the whole pause and the audio output goes quiet (xrizer_xros_host.m) */
void vx_xros_set_gate_mode(int m);   /* 0 off, 1 one, 2 smart, -1 = the environment's value (xrizer_xros_host.m, live) */
void vx_xros_set_pairs_in_flight(int n);   /* (xrizer_xros_host.m: the latency gate, live; -1 = the VXRT_PAIRS_IN_FLIGHT value) */
int vx_xros_gate_json(char *buf, uint32_t len);
int vx_xros_timing_drain(char *buf, uint32_t len, double epoch, int stats, unsigned max_pairs, unsigned *left);
/* Drawables supply their actual optical transforms and tangents; prediction is
 * in the verified compositor/Mach seconds epoch. A null head is identity and
 * untracked. Tracked bits require the caller's observed device anchor. */
int vx_xros_fixture_offer(uint32_t width, uint32_t height, const float eyes[32],
                          const float tangents[8], double prediction, const float head[16], int tracked);
/* One-way surface loss; no restart or re-registration in this process. */
int vx_xros_fixture_surface_lost(void);
int vx_xros_fixture_wait_ready(void);
/* local_from_stage (x y z, quaternion x y z w) once calibrated from the first tracked head; 0 before. */
int vx_xros_fixture_stage(float out[7]);
/* Initial calibrated head origin (x y z at eye level, horizontal yaw quaternion x y z w); 0 before calibration. */
int vx_xros_fixture_head_origin(float out[7]);
/* Latest offered head pose (local_from_head), head flags, and stage pose (local_from_stage); 0 before first offer. */
int vx_xros_fixture_latest_poses(float head_out[7], uint64_t *head_flags_out, float stage_out[7], int *stage_valid_out);
int vx_xros_fixture_present_begin(double time);
int vx_xros_fixture_acquire(vx_native_vr_frame *frame);
int vx_xros_fixture_release(uint64_t lease);
/* VXRT_XRIZER_XROS_PRESENT=1 (with the offscreen producer): the simulator's
 * single-view drawable shows the acquired provider pair side by side, left eye
 * in the left half. This is an inspection layout for a mono simulator surface,
 * not stereo display. */
int vx_xros_fixture_present_enabled(void);
/* Encodes the side-by-side pair into `color` (view 0 only) and a readback of
 * each eye's 4x3 texel centres after it; returns 1 when encoded. */
int vx_xros_fixture_draw_inspection(void *cb, int view, void *color, void *depth);
/* Called from the drawable command buffer's completion with RGBA bytes
 * (2 eyes x 3 rows x 4 columns x 4), the drawable format and completion. */
void vx_xros_fixture_record_drawable(uint64_t frame_id, uint64_t pose_id, int completed, uint32_t format,
                                     const unsigned char samples[96]);
#ifdef __cplusplus
}
#endif
