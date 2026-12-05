// Native stereo presentation, shared by the visionOS compositor and offscreen tests.
#import <Metal/Metal.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <pthread.h>
#include <time.h>
#include <string.h>
#include "xros_vr.h"
#include "xrizer_xros_optics.h"
void vx_log(const char *fmt, ...);
static void mul4(const float *a, const float *b, float *o) {
    for (int c=0; c<4; c++) for (int r=0; r<4; r++) {
        float v=0; for (int k=0; k<4; k++) v += a[k*4+r]*b[c*4+k];
        o[c*4+r]=v;
    }
}
// Native OpenVR eyes are already stereo. Rotate rays between the pose that produced each
// pair and the display pose; without scene depth translation cannot be reconstructed.
#include "native_vr.h"
#include "vismask_shape.h"
#include "native_openvr.h"
#ifdef VXRT_XRIZER_XROS_FIXTURE
#include "xrizer_xros_fixture.h"
static int g_fixture_held;
#endif
static vx_native_vr_frame g_native_frame;
static vx_native_vr *g_native_queue;
static int g_native_held;
static uint64_t g_native_pose_serial;

int vx_xros_native_enabled(void) { return vx_native_openvr_enabled(); }
int vx_xros_native_set_render_size(uint32_t w, uint32_t h) { return vx_native_openvr_set_render_size(w, h); }
int vx_xros_native_begin(const float head[16], const float eyes[32], const float frustums[8], double time, int valid, const vx_native_openvr_controller controllers[2]) {
    vx_native_vr_pose p = {0};
    p.frame_id = p.pose_id = ++g_native_pose_serial;
    p.pose_time = time; p.tracking_valid = valid != 0;
    memcpy(p.origin_from_head, head, sizeof p.origin_from_head);
    memcpy(p.head_from_eye, eyes, sizeof p.head_from_eye);
    memcpy(p.frustum, frustums, sizeof p.frustum);
    vx_native_openvr_controller state[2] = {0};
    if (controllers) memcpy(state, controllers, sizeof state);
    if (vx_native_openvr_set_state(&p, state) != 0) return 0;
    g_native_held = 0;
    g_native_queue = vx_native_openvr_queue();
    if (!valid || !g_native_queue) return 0;
    if (!vx_xros_native_acquire_succeeded(vx_native_vr_acquire(g_native_queue, &g_native_frame))) return 0;
    g_native_held = 1;
    // Do not keep showing a previously submitted frame indefinitely after loading or tracking loss.
    return vx_xros_pose_is_current(time, g_native_frame.pose.pose_time, g_native_frame.pose.tracking_valid);
}

/* Why an eye was not drawn from a game pair (per second, in the host log as gap_*): the eye pass returned 0. */
enum { GAP_NOT_HELD, GAP_UNTRACKED, GAP_BAD_EYE, GAP_TEXTURE, GAP_COLORSPACE, GAP_VIEW, GAP_FRUSTUM, GAP_SHADER, GAP_PIPELINE, GAP_ENCODER, GAP_N };
static unsigned long long g_gap[GAP_N], g_gap_i[GAP_N];
#define GAP(k) do { ++g_gap[k]; ++g_gap_i[k]; } while (0)
#ifdef VXRT_XRIZER_XROS_FIXTURE
/* What the compositor showed, per compositor frame (the compositor thread only). A pair is FRESH the first time its
 * provider frame id is presented and a REPEAT every later time (the game has not submitted a newer pair, the pose is
 * re-projected); a frame the game has not produced yet or whose pose is stale is counted apart, never as fresh. The
 * age is the compositor's presentation time minus the pose time the pair was rendered for (the xrWaitFrame prediction),
 * in the compositor/Mach seconds epoch. */
static struct { unsigned long long fresh, repeat, stale, none, eyes; uint64_t last_id; double age_sum, age_max, rep_age_max;
               unsigned long long i_fresh, i_repeat, i_stale, i_none; } g_imm;


/* Per-frame timing (the motion-to-photon record). For every pair the compositor shows for the first time: when its head pose was SAMPLED
 * (the compositor offered it to the game), the display time that pose was predicted for, when the game SUBMITTED the pair (xrEndFrame
 * reached the host), the compositor's presentation target for the frame that first shows it, and when that frame's GPU work ended
 * (the nearest observable to the actual presentation; a frame that ends after its target missed it). All on the Mach uptime clock
 * (CACurrentMediaTime), seconds. Also per compositor frame: the delay between commit and the GPU starting it (queue contention) and the
 * GPU time. Drained once a second by the compositor (vx_xros_timing_drain). */
#define TIMING_N 1024
static struct { uint64_t id; double sample, pose, submit; } g_tm[TIMING_N];
static pthread_mutex_t g_tm_lock = PTHREAD_MUTEX_INITIALIZER;
static struct { uint64_t id; double sample, pose, submit, target, gpu_end; } g_fq[64];
static unsigned g_fq_n;
static struct { unsigned long long frames, late; double wait_sum, wait_max, gpu_sum, gpu_max, slack_min; } g_cf;
static double vx_uptime(void) { return (double)clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1e9; }
void vx_xros_timing_offer(uint64_t id, double predicted) {
    pthread_mutex_lock(&g_tm_lock);
    g_tm[id % TIMING_N].id = id; g_tm[id % TIMING_N].sample = vx_uptime(); g_tm[id % TIMING_N].pose = predicted; g_tm[id % TIMING_N].submit = 0;
    pthread_mutex_unlock(&g_tm_lock);
}
static volatile int g_any_submit;
int vx_xros_timing_submitted(void) { return g_any_submit; }
void vx_xros_timing_submit(uint64_t id) {
    g_any_submit = 1;
    pthread_mutex_lock(&g_tm_lock);
    if (g_tm[id % TIMING_N].id == id) g_tm[id % TIMING_N].submit = vx_uptime();
    pthread_mutex_unlock(&g_tm_lock);
}
static void timing_fresh(uint64_t id, double target) {
    pthread_mutex_lock(&g_tm_lock);
    if (g_tm[id % TIMING_N].id == id && g_fq_n < 64) {
        g_fq[g_fq_n].id = id; g_fq[g_fq_n].sample = g_tm[id % TIMING_N].sample; g_fq[g_fq_n].pose = g_tm[id % TIMING_N].pose;
        g_fq[g_fq_n].submit = g_tm[id % TIMING_N].submit; g_fq[g_fq_n].target = target; g_fq[g_fq_n].gpu_end = 0; ++g_fq_n;
    }
    pthread_mutex_unlock(&g_tm_lock);
}
/* the compositor frame's command buffer finished: its queue wait, GPU time and slack against the presentation target */
static void timing_frame_done(id<MTLCommandBuffer> done, double commit_wall, uint64_t fresh_id, double target) {
    double gs = done.GPUStartTime, ge = done.GPUEndTime;
    pthread_mutex_lock(&g_tm_lock);
    if (gs > 0 && ge >= gs) {
        double wait = gs - commit_wall, gpu = ge - gs, slack = target - ge;
        ++g_cf.frames; g_cf.wait_sum += wait; if (wait > g_cf.wait_max) g_cf.wait_max = wait;
        g_cf.gpu_sum += gpu; if (gpu > g_cf.gpu_max) g_cf.gpu_max = gpu;
        if (slack < 0) ++g_cf.late;
        if (g_cf.frames == 1 || slack < g_cf.slack_min) g_cf.slack_min = slack;
        if (fresh_id) for (unsigned i = 0; i < g_fq_n; i++) if (g_fq[i].id == fresh_id) { g_fq[i].gpu_end = ge; break; }
    }
    pthread_mutex_unlock(&g_tm_lock);
}
/* JSON fields (no braces) for the host log. With `stats`: this interval's compositor-frame statistics (and the interval restarts). Always: up to
 * `max_pairs` per-pair records [id, sample, pose, submit, target, gpu_end] (seconds, uptime clock, minus `epoch` so the numbers stay short) of the
 * pairs first shown whose frame has finished on the GPU, popped. Returns the byte count; *left is the number of finished records still queued
 * (the log line is limited to 1.5 KB: the caller loops). */
int vx_xros_timing_drain(char *buf, uint32_t len, double epoch, int stats, unsigned max_pairs, unsigned *left) {
    pthread_mutex_lock(&g_tm_lock);
    int n = 0;
    if (stats) {
        double s2sub = 0, sub2t = 0, s2t = 0, s2end = 0, p2t = 0; unsigned done = 0, with_submit = 0;
        for (unsigned i = 0; i < g_fq_n; i++) if (g_fq[i].gpu_end) {
            ++done; s2t += g_fq[i].target - g_fq[i].sample; s2end += g_fq[i].gpu_end - g_fq[i].sample; p2t += g_fq[i].target - g_fq[i].pose;
            if (g_fq[i].submit) { ++with_submit; s2sub += g_fq[i].submit - g_fq[i].sample; sub2t += g_fq[i].target - g_fq[i].submit; }
        }
        n = snprintf(buf, len, "\"mtp_pairs\":%u,\"mtp_sample_to_submit_ms\":%.1f,\"mtp_submit_to_target_ms\":%.1f,\"mtp_sample_to_target_ms\":%.1f,\"mtp_sample_to_gpu_end_ms\":%.1f,\"mtp_pose_to_target_ms\":%.1f,"
            "\"cf_frames\":%llu,\"cf_gpu_wait_ms_mean\":%.2f,\"cf_gpu_wait_ms_max\":%.2f,\"cf_gpu_ms_mean\":%.2f,\"cf_gpu_ms_max\":%.2f,\"cf_late\":%llu,\"cf_slack_ms_min\":%.2f,",
            done, with_submit ? s2sub / with_submit * 1e3 : 0.0, with_submit ? sub2t / with_submit * 1e3 : 0.0, done ? s2t / done * 1e3 : 0.0, done ? s2end / done * 1e3 : 0.0, done ? p2t / done * 1e3 : 0.0,
            g_cf.frames, g_cf.frames ? g_cf.wait_sum / g_cf.frames * 1e3 : 0.0, g_cf.wait_max * 1e3, g_cf.frames ? g_cf.gpu_sum / g_cf.frames * 1e3 : 0.0, g_cf.gpu_max * 1e3,
            g_cf.late, g_cf.frames ? g_cf.slack_min * 1e3 : 0.0);
        memset(&g_cf, 0, sizeof g_cf);
    }
    if (n < 0 || (uint32_t)n >= len) n = 0;
    n += snprintf(buf + n, len - (uint32_t)n, "\"pairs\":[");
    unsigned keep = 0, taken = 0, remaining = 0; int first = 1;
    for (unsigned i = 0; i < g_fq_n; i++) {
        if (g_fq[i].gpu_end == 0) { g_fq[keep++] = g_fq[i]; continue; }   /* GPU not done yet: next time */
        if (taken >= max_pairs || (uint32_t)n + 120 >= len) { g_fq[keep++] = g_fq[i]; ++remaining; continue; }
        n += snprintf(buf + n, len - (uint32_t)n, "%s[%llu,%.4f,%.4f,%.4f,%.4f,%.4f]", first ? "" : ",", (unsigned long long)g_fq[i].id,
            g_fq[i].sample - epoch, g_fq[i].pose - epoch, g_fq[i].submit ? g_fq[i].submit - epoch : 0.0, g_fq[i].target - epoch, g_fq[i].gpu_end - epoch);
        first = 0; ++taken;
    }
    g_fq_n = keep;
    n += snprintf(buf + n, len - (uint32_t)n, "]");
    if (left) *left = remaining;
    pthread_mutex_unlock(&g_tm_lock);
    return n;
}
static uint64_t g_shown_fresh_id; static double g_shown_target;   /* compositor thread: this frame's fresh pair, if any */
static double g_age_ema; static int g_age_ema_set;
/* Exponential mean (seconds) of the age of fresh pairs: compositor presentation time minus the pair's pose time. */
double vx_xros_immersive_age_ema(void) { return g_age_ema_set ? g_age_ema : 0; }
int vx_xros_fixture_present_begin(double time) {
    g_native_held=0; g_fixture_held=0; g_shown_fresh_id=0; g_shown_target=time;
    if(vx_xros_fixture_acquire(&g_native_frame)) { ++g_imm.none; ++g_imm.i_none; return 0; }
    g_native_held=1;g_fixture_held=1;
    int current=vx_xros_pose_is_current(time, g_native_frame.pose.pose_time, g_native_frame.pose.tracking_valid);
    double age=time-g_native_frame.pose.pose_time;
    if(!current) {
        ++g_imm.stale; ++g_imm.i_stale;
        /* Recover over-predicted poses (age < -0.1) so horizon does not stay pinned at max. */
        static uint64_t g_overpred_ema_id;
        if (g_native_frame.pose.tracking_valid && g_native_frame.pose.frame_id > g_overpred_ema_id &&
            isfinite(age) && age >= -0.5 && age < -0.1) {
            g_overpred_ema_id = g_native_frame.pose.frame_id;
            if (g_age_ema_set) g_age_ema = g_age_ema * 0.9 + age * 0.1;
            else { g_age_ema = age; g_age_ema_set = 1; }
        }
    }
    else if(g_native_frame.pose.frame_id>g_imm.last_id) {
        g_imm.last_id=g_native_frame.pose.frame_id; ++g_imm.fresh; ++g_imm.i_fresh; g_imm.age_sum+=age;
        g_shown_fresh_id=g_native_frame.pose.frame_id; timing_fresh(g_shown_fresh_id, time);
        if(isfinite(age) && fabs(age)<0.2){ if(g_age_ema_set) g_age_ema=g_age_ema*0.9+age*0.1; else { g_age_ema=age; g_age_ema_set=1; } }
        if(age>g_imm.age_max)g_imm.age_max=age;
    } else { ++g_imm.repeat; ++g_imm.i_repeat; if(age>g_imm.rep_age_max)g_imm.rep_age_max=age; }
    /* A pair that is too old (a game hitch longer than a second) is counted stale but still shown, reprojected to the head: the last
     * picture is better than the placeholder (the wearer saw the blue and pink screen flicker in between). Only an untracked pair is not drawn. */
    (void)current;
    if (!g_native_frame.pose.tracking_valid) { GAP(GAP_UNTRACKED); return 0; }
    return 1;
}
/* JSON fields for the host log: totals and this interval's counts (the interval restarts here). */
int vx_xros_immersive_stats(char *buf, uint32_t len) {
    int n=snprintf(buf,len,"\"imm_fresh\":%llu,\"imm_repeat\":%llu,\"imm_stale\":%llu,\"imm_none\":%llu,\"imm_eyes_drawn\":%llu,"
        "\"imm_interval_fresh\":%llu,\"imm_interval_repeat\":%llu,\"imm_interval_stale\":%llu,\"imm_interval_none\":%llu,"
        "\"imm_age_ms_mean_fresh\":%.2f,\"imm_age_ms_max_fresh\":%.2f,\"imm_age_ms_max_repeat\":%.2f,\"imm_last_frame\":%llu,"
        "\"gap_not_held\":%llu,\"gap_untracked\":%llu,\"gap_texture\":%llu,\"gap_colorspace\":%llu,\"gap_view\":%llu,\"gap_frustum\":%llu,\"gap_shader\":%llu,\"gap_pipeline\":%llu,\"gap_encoder\":%llu",
        g_imm.fresh,g_imm.repeat,g_imm.stale,g_imm.none,g_imm.eyes,g_imm.i_fresh,g_imm.i_repeat,g_imm.i_stale,g_imm.i_none,
        g_imm.fresh ? g_imm.age_sum/g_imm.fresh*1e3 : 0.0,g_imm.age_max*1e3,g_imm.rep_age_max*1e3,(unsigned long long)g_imm.last_id,
        g_gap_i[GAP_NOT_HELD],g_gap_i[GAP_UNTRACKED],g_gap_i[GAP_TEXTURE],g_gap_i[GAP_COLORSPACE],g_gap_i[GAP_VIEW],g_gap_i[GAP_FRUSTUM],g_gap_i[GAP_SHADER],g_gap_i[GAP_PIPELINE],g_gap_i[GAP_ENCODER]);
    memset(g_gap_i,0,sizeof g_gap_i);
    g_imm.i_fresh=g_imm.i_repeat=g_imm.i_stale=g_imm.i_none=0;
    return n;
}
#endif

#include "sharpen_cas.h"
// float4-aligned layout matches the Metal shader's parameter structure.
typedef struct { float rot[12], src[4], dst[4], bounds[4], probe[4], maskins[4], maskrad[4]; } native_params;
static NSString *const g_native_shader = @
"#include <metal_stdlib>\nusing namespace metal;\n"
"struct P { float4 r[3]; float4 src; float4 dst; float4 bounds; float4 probe; float4 maskins; float4 maskrad; };\n"
"struct V { float4 position [[position]]; float2 uv; };\n"
"vertex V nv(uint i [[vertex_id]]) { float2 p=float2((i==1)?3:-1,(i==2)?3:-1); return {float4(p,0.05,1),float2((p.x+1)*.5,(1-p.y)*.5)}; }\n"
/* calibration probe (VXRT_VISMASK_PROBE): rulers in the drawable's own edge fractions, the mask outline in the game image's */
"float seg7(int d, float2 q) { int m=(d==0)?0x3F:(d==1)?0x06:(d==2)?0x5B:(d==3)?0x4F:(d==4)?0x66:(d==5)?0x6D:(d==6)?0x7D:(d==7)?0x07:(d==8)?0x7F:0x6F;\n"
" bool on=false;\n"
" if ((m&1)&&q.x>.1&&q.x<.9&&q.y>.88&&q.y<1.) on=true; if ((m&2)&&q.x>.78&&q.x<.9&&q.y>.5&&q.y<.94) on=true;\n"
" if ((m&4)&&q.x>.78&&q.x<.9&&q.y>.06&&q.y<.5) on=true; if ((m&8)&&q.x>.1&&q.x<.9&&q.y>0.&&q.y<.12) on=true;\n"
" if ((m&16)&&q.x>.1&&q.x<.22&&q.y>.06&&q.y<.5) on=true; if ((m&32)&&q.x>.1&&q.x<.22&&q.y>.5&&q.y<.94) on=true;\n"
" if ((m&64)&&q.x>.1&&q.x<.9&&q.y>.44&&q.y<.56) on=true; return on?1.:0.; }\n"
/* label n (1 or 2 digits) with its lower-left at o, char size cs: 0 outside, 1 background, 2 digit */
"int label(int n, float2 p, float2 o, float2 cs) { int nd=n>=10?2:1; float2 q=(p-o)/cs; if (q.y<-.15||q.y>1.15||q.x<-.15||q.x>float(nd)+.15) return 0;\n"
" if (q.y<0||q.y>1||q.x<0||q.x>float(nd)) return 1; int ci=int(floor(q.x)); int dg=nd==2?(ci==0?n/10:n%10):n; return seg7(dg,float2(fract(q.x),q.y))>.5?2:1; }\n"
"float3 probe(float2 t, float4 dst, float2 guv, float4 mi, float4 mr) {\n"
" float a=(t.x+dst.x)/(dst.x+dst.y), b=(t.y+dst.w)/(dst.z+dst.w); float3 c=float3(.05,.05,.07);\n"
" if (a<0||a>1||b<0||b>1) return float3(0);\n"
" float m=min(min(a,1-a),min(b,1-b)); int k=int(floor(m/.02+.5)); float dk=abs(m-float(k)*.02);\n"
" if (k>=0&&k<=15&&dk<.0016) c=(k%5==0)?float3(1):((k%2)==1?float3(0,.9,.9):float3(.95,.85,0));\n"
" float2 cs=float2(.012,.028); int L=0; int kk;\n"
" kk=int(floor((b-.30)/.055))+1; if (kk>=1&&kk<=7) { int k2=2*kk; int v=2*k2; int nd=v>=10?2:1; float fx=.02*float(k2)+.004; float rb=.30+.055*float(kk-1);\n"
"  L=max(L,label(v,float2(a,b),float2(fx,rb),cs)); L=max(L,label(v,float2(a,b),float2(1-fx-float(nd)*cs.x,rb),cs)); }\n"
" kk=int(floor((a-.30)/.055))+1; if (kk>=1&&kk<=7) { int k2=2*kk; int v=2*k2; int nd=v>=10?2:1; float fy=.02*float(k2)+.004; float ra=.30+.055*float(kk-1);\n"
"  L=max(L,label(v,float2(a,b),float2(ra,fy),cs)); L=max(L,label(v,float2(a,b),float2(ra,1-fy-cs.y),cs)); }\n"
/* corner labels (even k only), along the diagonals, so the corner reading is separate from the edge reading */
" for (int j=2;j<=10;j+=2) { float d=.02*float(j)+.006; int nd=(2*j)>=10?2:1; float w=float(nd)*cs.x;\n"
"  L=max(L,label(2*j,float2(a,b),float2(d,d),cs)); L=max(L,label(2*j,float2(a,b),float2(1-d-w,d),cs));\n"
"  L=max(L,label(2*j,float2(a,b),float2(d,1-d-cs.y),cs)); L=max(L,label(2*j,float2(a,b),float2(1-d-w,1-d-cs.y),cs)); }\n"
" if (L==1) c=float3(0); if (L==2) c=float3(1,1,.2);\n"
/* the mask outline in the game image: inset l/r/u/d (fractions of its width/height, top = row 0), corner radius */
" if (mr.y>.5) { float2 g=guv; float lx=mi.x, rx=1-mi.y, ty=mi.z, by=1-mi.w; float2 hc=float2((lx+rx)*.5,(ty+by)*.5), he=float2((rx-lx)*.5,(by-ty)*.5);\n"
"  float r=mr.x*min(he.x,he.y); float2 qq=abs(g-hc)-he+r; float sd=length(max(qq,0.))+min(max(qq.x,qq.y),0.)-r; if (abs(sd)<.0016) c=float3(1,0,1); }\n"
" return c; }\n"
/* VXRT_REPROJ_FILTER=bicubic (the default; =bilinear selects the plain filter): Catmull-Rom (the 5-tap form: four bilinear taps around the centre plus the centre) instead of bilinear. A bilinear
 * resample at a fractional offset low-passes the picture (a half-texel shift keeps about 56% of the fine-detail energy, a whole texel 100%), and the
 * reprojected repeats of a pair sit at a different fraction every compositor frame: the sharpness pulses, which reads as shimmer on foliage. */
"float4 catmull(texture2d<float> img, sampler smp, float2 uv) {\n"
" float2 sz=float2(img.get_width(),img.get_height()); float2 tc=uv*sz; float2 p1=floor(tc-.5)+.5; float2 f=tc-p1;\n"
" float2 w0=f*(-.5+f*(1.-.5*f)); float2 w1=1.+f*f*(-2.5+1.5*f); float2 w2=f*(.5+f*(2.-1.5*f)); float2 w3=f*f*(-.5+.5*f);\n"
" float2 w12=w1+w2; float2 p12=(p1+w2/w12)/sz; float2 p0=(p1-1.)/sz; float2 p3=(p1+2.)/sz;\n"
" float4 c=img.sample(smp,float2(p12.x,p0.y))*(w12.x*w0.y)+img.sample(smp,float2(p0.x,p12.y))*(w0.x*w12.y)+img.sample(smp,p12)*(w12.x*w12.y)\n"
"  +img.sample(smp,float2(p3.x,p12.y))*(w3.x*w12.y)+img.sample(smp,float2(p12.x,p3.y))*(w12.x*w3.y);\n"
" float wsum=w12.x*w0.y+w0.x*w12.y+w12.x*w12.y+w3.x*w12.y+w12.x*w3.y; return max(c/wsum,0.); }\n"
VX_CAS_MSL
"fragment float4 nf(V v [[stage_in]], texture2d<float> img [[texture(0)]], constant P &p [[buffer(0)]]) {\n"
" float2 t=float2(mix(-p.dst.x,p.dst.y,v.uv.x),mix(p.dst.z,-p.dst.w,v.uv.y));\n"
" float3 d=float3(t,-1); float3 s=float3(dot(p.r[0].xyz,d),dot(p.r[1].xyz,d),dot(p.r[2].xyz,d));\n"
" bool okd = s.z<-0.00001; float2 q=okd?float2(s.x/-s.z,-s.y/-s.z):float2(0);\n"
" float2 uv=float2((q.x-p.src.x)/(p.src.y-p.src.x),(q.y-p.src.z)/(p.src.w-p.src.z));\n"
" bool inside = okd && !(any(uv<0) || any(uv>1));\n"
" constexpr sampler smp(coord::normalized,filter::linear,address::clamp_to_edge);\n"
" float4 game = float4(0,0,0,1);\n"
" float2 tu=mix(p.bounds.xy,p.bounds.zw,uv); float2 tdx=dfdx(tu), tdy=dfdy(tu);\n"
" if (inside) {\n"
"  if (p.probe.y>.5) game=catmull(img,smp,tu); else game=img.sample(smp,tu);\n"
/* VXRT_SHARPEN=s (0..1, default 0 = off): CAS on the final resample. The five taps are bilinear at one drawable pixel around the sample (cheap); the CAS delta
 * (sharpened - unsharpened, taken in sqrt space) is added to the Catmull-Rom centre, so the filter that makes repeats stable is kept. */
"  if (p.probe.z>0.) { float3 c0=sqrt(max(img.sample(smp,tu).rgb,0.)); float3 cu=sqrt(max(img.sample(smp,tu-tdy).rgb,0.)), cd=sqrt(max(img.sample(smp,tu+tdy).rgb,0.));\n"
"   float3 cl=sqrt(max(img.sample(smp,tu-tdx).rgb,0.)), cr=sqrt(max(img.sample(smp,tu+tdx).rgb,0.)); float3 sh=vx_cas(c0,cu,cd,cl,cr,p.probe.z);\n"
"   game.rgb=max(game.rgb+(sh*sh-c0*c0),0.); } }\n"
" if (p.probe.x>.5) { float3 pc=probe(t,p.dst,uv,p.maskins,p.maskrad); if (p.probe.x>1.5) { bool ink=any(abs(pc-float3(.05,.05,.07))>.02); return ink?float4(pc,1):game; } return float4(pc,1); }\n"
" return game; }\n";

static id<MTLRasterizationRateMap> g_eye_rate_map[2];
static MTLViewport g_eye_viewport[2];
void vx_xros_native_set_eye_raster(int eye, void *rate_map, double x, double y, double width, double height) {
    if (eye < 0 || eye > 1) return;
    g_eye_rate_map[eye] = (__bridge id<MTLRasterizationRateMap>)rate_map;
    g_eye_viewport[eye] = (MTLViewport){x, y, width, height, 0, 1};
}
int vx_xros_native_draw_eye(void *cbp, int eye, const float view[16], const float tan[4], void *outp, void *depthp) {
    if (!g_native_held) { GAP(GAP_NOT_HELD); return 0; }
    if (!g_native_frame.pose.tracking_valid) { GAP(GAP_UNTRACKED); return 0; }
    if (eye < 0 || eye > 1) { GAP(GAP_BAD_EYE); return 0; }
    id<MTLCommandBuffer> cb = (__bridge id<MTLCommandBuffer>)cbp;
    id<MTLTexture> out = (__bridge id<MTLTexture>)outp;
    id<MTLTexture> depth = (__bridge id<MTLTexture>)depthp;
    vx_native_vr_eye *e = &g_native_frame.eye[eye];
    id<MTLTexture> tex = (__bridge id<MTLTexture>)e->resource;
    if (!cb || !out || !depth || !tex || tex.textureType != MTLTextureType2D || out.textureType != MTLTextureType2D ||
        depth.textureType != MTLTextureType2D || tex.sampleCount != 1 || tex.width != e->width || tex.height != e->height ||
        tex.pixelFormat != e->format || e->sample_count != 1 || (e->color_space != VX_NATIVE_VR_COLOR_LINEAR && e->color_space != VX_NATIVE_VR_COLOR_SRGB)) { GAP(GAP_TEXTURE); return 0; }
    MTLPixelFormat fmt = tex.pixelFormat, wanted = fmt;
    if (fmt == MTLPixelFormatRGBA8Unorm || fmt == MTLPixelFormatRGBA8Unorm_sRGB)
        wanted = e->color_space == VX_NATIVE_VR_COLOR_SRGB ? MTLPixelFormatRGBA8Unorm_sRGB : MTLPixelFormatRGBA8Unorm;
    else if (fmt == MTLPixelFormatBGRA8Unorm || fmt == MTLPixelFormatBGRA8Unorm_sRGB)
        wanted = e->color_space == VX_NATIVE_VR_COLOR_SRGB ? MTLPixelFormatBGRA8Unorm_sRGB : MTLPixelFormatBGRA8Unorm;
    else if (e->color_space != VX_NATIVE_VR_COLOR_LINEAR) { GAP(GAP_COLORSPACE); return 0; }
    if (wanted != fmt) { tex = [tex newTextureViewWithPixelFormat:wanted]; if (!tex) { GAP(GAP_VIEW); return 0; } }
    /* Once about every second per eye: what the game's pair contains. A 3x3 grid of single pixels of the source texture is copied to a
     * shared buffer on the GPU, and the completion handler logs the mean colour (device run 6: the user saw nothing in the space while the
     * counters said frames were presented: black pairs, or pairs not on screen?). */
    {
        static unsigned long long counter[2];
        static id<MTLBuffer> probe[2];
        if ((counter[eye]++ % 90) == 1 && tex.width >= 3 && tex.height >= 3 && (tex.pixelFormat == MTLPixelFormatRGBA8Unorm || tex.pixelFormat == MTLPixelFormatBGRA8Unorm ||
            tex.pixelFormat == MTLPixelFormatRGBA8Unorm_sRGB || tex.pixelFormat == MTLPixelFormatBGRA8Unorm_sRGB)) {
            if (!probe[eye]) probe[eye] = [cb.device newBufferWithLength:9 * 4 options:MTLResourceStorageModeShared];
            id<MTLBlitCommandEncoder> blit = [cb blitCommandEncoder];
            for (unsigned i = 0; i < 9; i++) {
                NSUInteger x = (tex.width - 1) * (1 + i % 3) / 4, y = (tex.height - 1) * (1 + i / 3) / 4;
                [blit copyFromTexture:tex sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(x, y, 0) sourceSize:MTLSizeMake(1, 1, 1)
                             toBuffer:probe[eye] destinationOffset:i * 4 destinationBytesPerRow:4 destinationBytesPerImage:4];
            }
            [blit endEncoding];
            id<MTLBuffer> buf = probe[eye]; int e2 = eye; BOOL bgra = tex.pixelFormat == MTLPixelFormatBGRA8Unorm || tex.pixelFormat == MTLPixelFormatBGRA8Unorm_sRGB;
            NSUInteger w = tex.width, h = tex.height;
            struct { float s[4], d[4]; } fr; memcpy(fr.s, g_native_frame.pose.frustum[eye], sizeof fr.s); memcpy(fr.d, tan, sizeof fr.d);
            [cb addCompletedHandler:^(id<MTLCommandBuffer> done) {
                (void)done;
                const uint8_t *b = buf.contents; unsigned sum[3] = {0,0,0}, mx = 0;
                for (unsigned i = 0; i < 9; i++) { unsigned r = b[i*4 + (bgra ? 2 : 0)], g = b[i*4 + 1], bl = b[i*4 + (bgra ? 0 : 2)];
                    sum[0] += r; sum[1] += g; sum[2] += bl; if (r > mx) mx = r; if (g > mx) mx = g; if (bl > mx) mx = bl; }
                vx_log("native VR pair probe: eye %d %lux%lu mean rgb %u %u %u of 255, brightest sample channel %u (9 points); game tan l/r/t/b %.4f %.4f %.4f %.4f, drawable tan %.4f %.4f %.4f %.4f", e2, (unsigned long)w, (unsigned long)h, sum[0]/9, sum[1]/9, sum[2]/9, mx,
                       (double)fr.s[0], (double)fr.s[1], (double)fr.s[2], (double)fr.s[3], (double)fr.d[0], (double)fr.d[1], (double)fr.d[2], (double)fr.d[3]);
            }];
        }
    }
    native_params p = {0};
    float source[16]; mul4(g_native_frame.pose.origin_from_head, g_native_frame.pose.head_from_eye[eye], source);
    // view is current eye-from-origin. Its transposed rotation is origin-from-current-eye.
    for (int r=0; r<3; r++) for (int c=0; c<3; c++)
        for (int k=0; k<3; k++) p.rot[r*4+c] += source[r*4+k] * view[k*4+c];
    memcpy(p.src, g_native_frame.pose.frustum[eye], sizeof p.src);
    memcpy(p.dst, tan, sizeof p.dst);
    {   static int bicubic = -1;                 // VXRT_REPROJ_FILTER=bicubic|bilinear (default bicubic)
        if (bicubic < 0) { const char *f = getenv("VXRT_REPROJ_FILTER"); bicubic = !(f && !strcmp(f, "bilinear")); if (bicubic) vx_log("reprojection filter: Catmull-Rom (the default; VXRT_REPROJ_FILTER=bilinear selects bilinear)"); }
        p.probe[1] = bicubic ? 1.f : 0.f;
    }
    {   static float sharpen = -1;               // VXRT_SHARPEN=0..1 (default 0: off), contrast-adaptive sharpening of the final resample
        if (sharpen < 0) { const char *e = getenv("VXRT_SHARPEN"); char *end = NULL; float v = e && *e ? strtof(e, &end) : 0.f; sharpen = (e && *e && (!end || *end || v < 0.f || v > 1.f)) ? 0.f : v; if (sharpen > 0.f) vx_log("sharpen: CAS strength %.2f (VXRT_SHARPEN)", sharpen); }
        p.probe[2] = sharpen;
    }
    p.bounds[0]=e->u_min; p.bounds[1]=e->v_min; p.bounds[2]=e->u_max; p.bounds[3]=e->v_max;
    {   /* VXRT_VISMASK_PROBE: the calibration pattern (see vismask_shape.h) */
        static int mode = -1;
        if (mode < 0) { mode = vx_vismask_probe_mode(); if (mode) vx_log("vismask probe: mode %d (1 pattern only, 2 over the game image)", mode); }
        if (mode) {
            int on; float sh[5]; (void)vx_vismask_shape((unsigned)eye, &on, sh);
            p.probe[0] = (float)mode; memcpy(p.maskins, sh, 4 * sizeof(float)); p.maskrad[0] = sh[4]; p.maskrad[1] = 1.f;
        }
    }
    if (!(p.src[0] < p.src[1] && p.src[2] < p.src[3])) { GAP(GAP_FRUSTUM); return 0; }
    static id<MTLLibrary> lib;
    static id<MTLRenderPipelineState> pipeline;
    static MTLPixelFormat colorFormat, depthFormat;
    if (!lib) { NSError *err = nil; lib = [cb.device newLibraryWithSource:g_native_shader options:nil error:&err]; if (!lib) vx_log("native VR shader: %s", err.localizedDescription.UTF8String); }
    if (!lib) { GAP(GAP_SHADER); return 0; }
    if (!pipeline || colorFormat != out.pixelFormat || depthFormat != depth.pixelFormat) {
        MTLRenderPipelineDescriptor *pd = [MTLRenderPipelineDescriptor new];
        pd.vertexFunction = [lib newFunctionWithName:@"nv"]; pd.fragmentFunction = [lib newFunctionWithName:@"nf"];
        pd.colorAttachments[0].pixelFormat = out.pixelFormat; pd.depthAttachmentPixelFormat = depth.pixelFormat;
        NSError *err = nil; pipeline = [cb.device newRenderPipelineStateWithDescriptor:pd error:&err];
        colorFormat = out.pixelFormat; depthFormat = depth.pixelFormat;
        if (!pipeline) { vx_log("native VR pipeline: %s", err.localizedDescription.UTF8String); GAP(GAP_PIPELINE); return 0; }
    }
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = out; pass.colorAttachments[0].loadAction = MTLLoadActionClear;
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    pass.depthAttachment.texture = depth; pass.depthAttachment.loadAction = MTLLoadActionClear;
    pass.depthAttachment.clearDepth = 0; pass.depthAttachment.storeAction = MTLStoreActionStore;
    /* Foveation (vx_xros_native_set_eye_raster): the pass rasterizes through the drawable's rate map into the smaller physical texture, in the
     * viewport the drawable names for this eye (the map's screen size). */
    id<MTLRasterizationRateMap> rate_map = g_eye_rate_map[eye];
    if (rate_map) pass.rasterizationRateMap = rate_map;
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:pass];
    if (!enc) { GAP(GAP_ENCODER); return 0; }
    if (rate_map && g_eye_viewport[eye].width > 0 && g_eye_viewport[eye].height > 0) [enc setViewport:g_eye_viewport[eye]];
    /* DEPTH WRITES. visionOS reprojects the submitted frame with its depth buffer: a colour image over a depth of 0 (reverse-Z: infinitely
     * far everywhere) is composited as "nothing here at any finite distance" and is NOT SHOWN. Klepton measured it on the device
     * (KleptonCompositor.swift, overlay depth: "a fullscreen quad at reverse-Z 0 with writes off is invisible; the same quad at 0.05 (2 m)
     * with writes on appears"). Device runs 1 to 8 drew a correct picture (in-app capture: Skyrim's title screen) that the wearer never saw.
     * The quad is written at reverse-Z 0.05 (about 2 m for near 0.1). */
    static id<MTLDepthStencilState> depthWrite;
    if (!depthWrite) {
        MTLDepthStencilDescriptor *dd = [MTLDepthStencilDescriptor new];
        dd.depthCompareFunction = MTLCompareFunctionAlways; dd.depthWriteEnabled = YES;
        depthWrite = [cb.device newDepthStencilStateWithDescriptor:dd];
    }
    [enc setRenderPipelineState:pipeline]; if (depthWrite) [enc setDepthStencilState:depthWrite];
    [enc setFragmentTexture:tex atIndex:0]; [enc setFragmentBytes:&p length:sizeof p atIndex:0];
    [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3]; [enc endEncoding];
#ifdef VXRT_XRIZER_XROS_FIXTURE
    ++g_imm.eyes;
#endif
    return 1;
}
#ifdef VXRT_XRIZER_XROS_FIXTURE
// Simulator inspection of a mono drawable: each eye of the acquired provider pair
// fills its own half of view 0, texel for texel (nearest, no reprojection). The
// readback after it samples every 4x3 source texel centre in the drawable itself.
static NSString *const g_inspect_shader = @
"#include <metal_stdlib>\nusing namespace metal;\n"
"struct V { float4 position [[position]]; float2 uv; };\n"
"vertex V iv(uint i [[vertex_id]]) { float2 p=float2((i==1)?3:-1,(i==2)?3:-1); return {float4(p,0,1),float2((p.x+1)*.5,(1-p.y)*.5)}; }\n"
"fragment float4 inf(V v [[stage_in]], texture2d<float> img [[texture(0)]], constant float4 &b [[buffer(0)]]) {\n"
" constexpr sampler smp(coord::normalized,filter::nearest,address::clamp_to_edge);\n"
" return img.sample(smp,mix(b.xy,b.zw,v.uv)); }\n";
int vx_xros_fixture_draw_inspection(void *cbp, int view, void *outp, void *depthp) {
    if (!g_native_held || !g_fixture_held || view != 0 || !g_native_frame.pose.tracking_valid) return 0;
    id<MTLCommandBuffer> cb = (__bridge id<MTLCommandBuffer>)cbp;
    id<MTLTexture> out = (__bridge id<MTLTexture>)outp, depth = (__bridge id<MTLTexture>)depthp;
    static int refused;
    MTLPixelFormat of = out.pixelFormat;
    int bgra = of == MTLPixelFormatBGRA8Unorm || of == MTLPixelFormatBGRA8Unorm_sRGB;
    if (!cb || !out || !depth || out.textureType != MTLTextureType2D || out.width < 8 || out.height < 3 ||
        (!bgra && of != MTLPixelFormatRGBA8Unorm && of != MTLPixelFormatRGBA8Unorm_sRGB)) {
        if (!refused++) vx_log("xrizer xros fixture: drawable inspection refused (format %lu, %lux%lu)", (unsigned long)of,
                               (unsigned long)out.width, (unsigned long)out.height);
        return 0;
    }
    id<MTLTexture> eyes[2];
    for (int i = 0; i < 2; i++) {
        vx_native_vr_eye *e = &g_native_frame.eye[i];
        id<MTLTexture> tex = (__bridge id<MTLTexture>)e->resource;
        if (!tex || tex.textureType != MTLTextureType2D || tex.sampleCount != 1 || e->sample_count != 1 || tex.width != e->width ||
            tex.height != e->height || tex.pixelFormat != e->format || tex.device != cb.device ||
            (e->color_space != VX_NATIVE_VR_COLOR_LINEAR && e->color_space != VX_NATIVE_VR_COLOR_SRGB)) return 0;
        MTLPixelFormat f = tex.pixelFormat, want = f;
        if (f == MTLPixelFormatRGBA8Unorm || f == MTLPixelFormatRGBA8Unorm_sRGB)
            want = e->color_space == VX_NATIVE_VR_COLOR_SRGB ? MTLPixelFormatRGBA8Unorm_sRGB : MTLPixelFormatRGBA8Unorm;
        else if (f == MTLPixelFormatBGRA8Unorm || f == MTLPixelFormatBGRA8Unorm_sRGB)
            want = e->color_space == VX_NATIVE_VR_COLOR_SRGB ? MTLPixelFormatBGRA8Unorm_sRGB : MTLPixelFormatBGRA8Unorm;
        else if (e->color_space != VX_NATIVE_VR_COLOR_LINEAR) return 0;
        eyes[i] = want == f ? tex : [tex newTextureViewWithPixelFormat:want];
        if (!eyes[i]) return 0;
    }
    static id<MTLRenderPipelineState> pipeline;
    static MTLPixelFormat pc, pd;
    if (!pipeline || pc != of || pd != depth.pixelFormat) {
        NSError *err = nil;
        id<MTLLibrary> lib = [cb.device newLibraryWithSource:g_inspect_shader options:nil error:&err];
        if (!lib) { vx_log("xrizer xros fixture: inspection shader: %s", err.localizedDescription.UTF8String); return 0; }
        MTLRenderPipelineDescriptor *d = [MTLRenderPipelineDescriptor new];
        d.vertexFunction = [lib newFunctionWithName:@"iv"]; d.fragmentFunction = [lib newFunctionWithName:@"inf"];
        d.colorAttachments[0].pixelFormat = of; d.depthAttachmentPixelFormat = depth.pixelFormat;
        pipeline = [cb.device newRenderPipelineStateWithDescriptor:d error:&err];
        pc = of; pd = depth.pixelFormat;
        if (!pipeline) { vx_log("xrizer xros fixture: inspection pipeline: %s", err.localizedDescription.UTF8String); return 0; }
    }
    id<MTLBuffer> data = [cb.device newBufferWithLength:96 options:MTLResourceStorageModeShared];
    if (!data) return 0;
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = out; pass.colorAttachments[0].loadAction = MTLLoadActionClear;
    pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 1); pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    pass.depthAttachment.texture = depth; pass.depthAttachment.loadAction = MTLLoadActionClear;
    pass.depthAttachment.clearDepth = 0; pass.depthAttachment.storeAction = MTLStoreActionStore;
    id<MTLRenderCommandEncoder> enc = [cb renderCommandEncoderWithDescriptor:pass];
    if (!enc) return 0;
    NSUInteger half = out.width / 2, h = out.height;
    [enc setRenderPipelineState:pipeline];
    for (int i = 0; i < 2; i++) {
        vx_native_vr_eye *e = &g_native_frame.eye[i];
        float b[4] = {e->u_min, e->v_min, e->u_max, e->v_max};
        [enc setViewport:(MTLViewport){(double)(i * half), 0, (double)half, (double)h, 0, 1}];
        [enc setFragmentTexture:eyes[i] atIndex:0]; [enc setFragmentBytes:b length:sizeof b atIndex:0];
        [enc drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    }
    [enc endEncoding];
    g_imm.eyes += 2;
    // Texel centres of each eye's source bounds, in drawable pixels. Only the
    // 4x3 fixture eyes are sampled; other sizes are presented but not audited.
    int audit = g_native_frame.eye[0].width == 4 && g_native_frame.eye[0].height == 3 &&
                g_native_frame.eye[1].width == 4 && g_native_frame.eye[1].height == 3;
    if (audit) {
        id<MTLBlitCommandEncoder> blit = [cb blitCommandEncoder];
        if (!blit) return 1;
        for (int i = 0; i < 2; i++) for (int y = 0; y < 3; y++) for (int x = 0; x < 4; x++) {
            NSUInteger px = i * half + (NSUInteger)((x + 0.5) * half / 4), py = (NSUInteger)((y + 0.5) * h / 3);
            [blit copyFromTexture:out sourceSlice:0 sourceLevel:0 sourceOrigin:MTLOriginMake(px, py, 0) sourceSize:MTLSizeMake(1, 1, 1)
                         toBuffer:data destinationOffset:((i * 3 + y) * 4 + x) * 4 destinationBytesPerRow:4 destinationBytesPerImage:4];
        }
        [blit endEncoding];
        uint64_t frame_id = g_native_frame.pose.frame_id, pose_id = g_native_frame.pose.pose_id;
        uint32_t format = (uint32_t)of;
        [cb addCompletedHandler:^(id<MTLCommandBuffer> done) {
            unsigned char rgba[96]; const unsigned char *src = data.contents;
            for (int k = 0; k < 24; k++) {
                rgba[k * 4 + 0] = src[k * 4 + (bgra ? 2 : 0)]; rgba[k * 4 + 1] = src[k * 4 + 1];
                rgba[k * 4 + 2] = src[k * 4 + (bgra ? 0 : 2)]; rgba[k * 4 + 3] = src[k * 4 + 3];
            }
            vx_xros_fixture_record_drawable(frame_id, pose_id, done.status == MTLCommandBufferStatusCompleted && !done.error, format, rgba);
        }];
    }
    return 1;
}
#endif
void vx_xros_native_end(void *cbp) {
    if (!g_native_held) return;
    vx_native_vr *q = g_native_queue; uint64_t lease = g_native_frame.lease;
    g_native_held = 0;
    id<MTLCommandBuffer> cb = (__bridge id<MTLCommandBuffer>)cbp;
#ifdef VXRT_XRIZER_XROS_FIXTURE
    if(g_fixture_held) {
        g_fixture_held=0;
        if(!cb) { vx_xros_fixture_release(lease); return; }
        uint64_t frame_id=g_native_frame.pose.frame_id, pose_id=g_native_frame.pose.pose_id;
        uint64_t fresh_id=g_shown_fresh_id; double target=g_shown_target, commit_wall=vx_uptime();
        [cb addCompletedHandler:^(id<MTLCommandBuffer> done) {
            timing_frame_done(done, commit_wall, fresh_id, target);
            /* not per compositor frame (90 a second, a file write in a Metal callback): only a failure, and the first few */
            static unsigned logged;
            if ((done.status != MTLCommandBufferStatusCompleted || done.error || logged < 3) && logged < 200) { ++logged;
                vx_log("xrizer xros fixture: drawable command completion frame=%llu pose=%llu status=%lu error=%s",
                    (unsigned long long)frame_id,(unsigned long long)pose_id,(unsigned long)done.status,done.error ? "yes" : "no"); }
            vx_xros_fixture_release(lease);
        }];
        return;
    }
#endif
    if (!cb) { vx_native_vr_release(q, lease); return; }
    [cb addCompletedHandler:^(id<MTLCommandBuffer> done) { (void)done; vx_native_vr_release(q, lease); }];
}
