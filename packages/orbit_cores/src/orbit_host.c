#include "orbit_host.h"

#include <stdarg.h>
#include <stdatomic.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "libretro.h"
#include "orbit_cheevos.h"
#include "rc_libretro.h"

#if defined(__APPLE__)
#include <AudioToolbox/AudioToolbox.h>
#include <TargetConditionals.h>
#include <objc/message.h>
#include <objc/runtime.h>
#if TARGET_OS_IPHONE
#define GLES_SILENCE_DEPRECATION 1
#include <OpenGLES/ES3/gl.h>
#include <dlfcn.h>
#define ORBIT_HW_RENDER 1
#endif
#endif

static bool g_inited = false;
static bool g_loaded = false;
static bool g_ran = false;
static enum retro_pixel_format g_format = RETRO_PIXEL_FORMAT_0RGB1555;
static struct retro_system_av_info g_av;
static uint32_t g_pad = 0;
#define ORBIT_PORTS 4
static uint32_t g_port_pad[ORBIT_PORTS];
static int16_t g_port_analog[ORBIT_PORTS][2][2];
static int16_t g_ptr_x = 0, g_ptr_y = 0;
static bool g_ptr_down = false;
static int16_t g_analog[2][2];

#define MAX_OPTIONS 256
static char g_opt_key[MAX_OPTIONS][64];
static char g_opt_val[MAX_OPTIONS][64];
static int g_opt_count = 0;
static bool g_opt_dirty = false;

static const char *option_get(const char *key) {
  for (int i = 0; i < g_opt_count; i++)
    if (strcmp(g_opt_key[i], key) == 0) return g_opt_val[i];
  return NULL;
}
static const char *g_system_dir = NULL;
static char g_system_dir_buf[1024];

static uint8_t *g_rgba = NULL;
static size_t g_rgba_cap = 0;
static int g_width = 0;
static int g_height = 0;

#define RING_FRAMES (1 << 14)
static int16_t g_ring[RING_FRAMES * 2];
static atomic_uint g_read = 0;
static atomic_uint g_write = 0;
static atomic_bool g_muted = false;
static atomic_bool g_audio_enabled = true;
static double g_speed = 1;
static bool g_playing = false;

#define MIC_RING 8192
static int16_t g_mic_ring[MIC_RING];
static atomic_uint g_mic_w = 0;
static atomic_uint g_mic_r = 0;
static atomic_bool g_mic_enabled = false;
static atomic_bool g_mic_blow = false;
static void mic_close(void);

static void ring_push(const int16_t *data, size_t frames) {
  if (!atomic_load(&g_audio_enabled)) return;
  unsigned w = atomic_load_explicit(&g_write, memory_order_relaxed);
  unsigned r = atomic_load_explicit(&g_read, memory_order_acquire);
  size_t free_frames = RING_FRAMES - 1 - ((w - r) & (RING_FRAMES - 1));
  if (frames > free_frames) frames = free_frames;
  for (size_t i = 0; i < frames; i++) {
    unsigned idx = (w + i) & (RING_FRAMES - 1);
    g_ring[idx * 2] = data[i * 2];
    g_ring[idx * 2 + 1] = data[i * 2 + 1];
  }
  atomic_store_explicit(&g_write, (w + frames) & (RING_FRAMES - 1), memory_order_release);
}

#if defined(__APPLE__)
#define AQ_BUFFERS 3
#define AQ_FRAMES 1024
static AudioQueueRef g_queue = NULL;

static void aq_callback(void *user, AudioQueueRef queue, AudioQueueBufferRef buffer) {
  (void)user;
  int16_t *out = (int16_t *)buffer->mAudioData;
  unsigned r = atomic_load_explicit(&g_read, memory_order_relaxed);
  unsigned w = atomic_load_explicit(&g_write, memory_order_acquire);
  size_t avail = (w - r) & (RING_FRAMES - 1);
  size_t n = avail < AQ_FRAMES ? avail : AQ_FRAMES;
  bool muted = atomic_load(&g_muted);
  for (size_t i = 0; i < n; i++) {
    unsigned idx = (r + i) & (RING_FRAMES - 1);
    out[i * 2] = muted ? 0 : g_ring[idx * 2];
    out[i * 2 + 1] = muted ? 0 : g_ring[idx * 2 + 1];
  }
  memset(out + n * 2, 0, (AQ_FRAMES - n) * 4);
  atomic_store_explicit(&g_read, (r + n) & (RING_FRAMES - 1), memory_order_release);
  buffer->mAudioDataByteSize = AQ_FRAMES * 4;
  AudioQueueEnqueueBuffer(queue, buffer, 0, NULL);
}

static void audio_open(double rate) {
  if (g_queue || rate <= 0) return;
  AudioStreamBasicDescription f = {0};
  f.mSampleRate = rate;
  f.mFormatID = kAudioFormatLinearPCM;
  f.mFormatFlags = kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked;
  f.mChannelsPerFrame = 2;
  f.mBitsPerChannel = 16;
  f.mBytesPerFrame = 4;
  f.mFramesPerPacket = 1;
  f.mBytesPerPacket = 4;
  if (AudioQueueNewOutput(&f, aq_callback, NULL, NULL, NULL, 0, &g_queue) != noErr) {
    g_queue = NULL;
    return;
  }
  if (g_speed != 1) {
    // Slower without sounding lower. Has to be set before the queue starts.
    UInt32 on = 1, how = kAudioQueueTimePitchAlgorithm_Spectral;
    AudioQueueSetProperty(g_queue, kAudioQueueProperty_EnableTimePitch, &on, sizeof(on));
    AudioQueueSetProperty(g_queue, kAudioQueueProperty_TimePitchAlgorithm, &how, sizeof(how));
    AudioQueueSetParameter(g_queue, kAudioQueueParam_PlayRate, (float)g_speed);
  }
  for (int i = 0; i < AQ_BUFFERS; i++) {
    AudioQueueBufferRef b;
    if (AudioQueueAllocateBuffer(g_queue, AQ_FRAMES * 4, &b) == noErr) {
      memset(b->mAudioData, 0, AQ_FRAMES * 4);
      b->mAudioDataByteSize = AQ_FRAMES * 4;
      AudioQueueEnqueueBuffer(g_queue, b, 0, NULL);
    }
  }
}

static void audio_close(void) {
  if (!g_queue) return;
  AudioQueueStop(g_queue, true);
  AudioQueueDispose(g_queue, true);
  g_queue = NULL;
}
#else
static void audio_open(double rate) { (void)rate; }
static void audio_close(void) {}
#endif

static void cb_video(const void *data, unsigned width, unsigned height, size_t pitch);

#if ORBIT_HW_RENDER
static struct retro_hw_render_callback g_hw;
static bool g_hw_on = false;
static id g_gl = NULL;
static GLuint g_fbo = 0, g_color = 0, g_depth = 0;
static unsigned g_fbo_w = 0, g_fbo_h = 0;

static void gl_make_current(void) {
  if (!g_gl) return;
  Class cls = objc_getClass("EAGLContext");
  ((BOOL(*)(Class, SEL, id))objc_msgSend)(cls, sel_registerName("setCurrentContext:"), g_gl);
}

static uintptr_t hw_get_framebuffer(void) { return g_fbo; }

static retro_proc_address_t hw_get_proc(const char *sym) {
  return (retro_proc_address_t)dlsym(RTLD_DEFAULT, sym);
}

static bool hw_create(unsigned width, unsigned height) {
  Class cls = objc_getClass("EAGLContext");
  if (!cls) return false;
  id ctx = ((id(*)(Class, SEL))objc_msgSend)(cls, sel_registerName("alloc"));
  ctx = ((id(*)(id, SEL, unsigned long))objc_msgSend)(ctx, sel_registerName("initWithAPI:"), 3 );
  if (!ctx) return false;
  g_gl = ctx;
  gl_make_current();
  g_fbo_w = width;
  g_fbo_h = height;
  glGenFramebuffers(1, &g_fbo);
  glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
  glGenRenderbuffers(1, &g_color);
  glBindRenderbuffer(GL_RENDERBUFFER, g_color);
  glRenderbufferStorage(GL_RENDERBUFFER, GL_RGBA8, width, height);
  glFramebufferRenderbuffer(GL_FRAMEBUFFER, GL_COLOR_ATTACHMENT0, GL_RENDERBUFFER, g_color);
  if (g_hw.depth) {
    glGenRenderbuffers(1, &g_depth);
    glBindRenderbuffer(GL_RENDERBUFFER, g_depth);
    glRenderbufferStorage(GL_RENDERBUFFER, g_hw.stencil ? GL_DEPTH24_STENCIL8 : GL_DEPTH_COMPONENT24, width, height);
    glFramebufferRenderbuffer(GL_FRAMEBUFFER, g_hw.stencil ? GL_DEPTH_STENCIL_ATTACHMENT : GL_DEPTH_ATTACHMENT,
                              GL_RENDERBUFFER, g_depth);
  }
  return glCheckFramebufferStatus(GL_FRAMEBUFFER) == GL_FRAMEBUFFER_COMPLETE;
}

static void hw_destroy(void) {
  if (!g_gl) return;
  gl_make_current();
  if (g_hw.context_destroy) g_hw.context_destroy();
  if (g_depth) glDeleteRenderbuffers(1, &g_depth);
  if (g_color) glDeleteRenderbuffers(1, &g_color);
  if (g_fbo) glDeleteFramebuffers(1, &g_fbo);
  g_fbo = g_color = g_depth = 0;
  Class cls = objc_getClass("EAGLContext");
  ((BOOL(*)(Class, SEL, id))objc_msgSend)(cls, sel_registerName("setCurrentContext:"), (id)NULL);
  ((void (*)(id, SEL))objc_msgSend)(g_gl, sel_registerName("release"));
  g_gl = NULL;
  g_hw_on = false;
}

static void hw_readback(unsigned width, unsigned height) {
  size_t need = (size_t)width * height * 4;
  if (need > g_rgba_cap) {
    uint8_t *grown = realloc(g_rgba, need);
    if (!grown) return;
    g_rgba = grown;
    g_rgba_cap = need;
  }
  g_width = (int)width;
  g_height = (int)height;
  GLint pack_buffer = 0, row_length = 0, skip_rows = 0, skip_pixels = 0, alignment = 4, read_fb = 0;
  glGetIntegerv(GL_PIXEL_PACK_BUFFER_BINDING, &pack_buffer);
  glGetIntegerv(GL_PACK_ROW_LENGTH, &row_length);
  glGetIntegerv(GL_PACK_SKIP_ROWS, &skip_rows);
  glGetIntegerv(GL_PACK_SKIP_PIXELS, &skip_pixels);
  glGetIntegerv(GL_PACK_ALIGNMENT, &alignment);
  glGetIntegerv(GL_READ_FRAMEBUFFER_BINDING, &read_fb);
  glBindBuffer(GL_PIXEL_PACK_BUFFER, 0);
  glPixelStorei(GL_PACK_ROW_LENGTH, 0);
  glPixelStorei(GL_PACK_SKIP_ROWS, 0);
  glPixelStorei(GL_PACK_SKIP_PIXELS, 0);
  glPixelStorei(GL_PACK_ALIGNMENT, 4);
  glBindFramebuffer(GL_READ_FRAMEBUFFER, g_fbo);
  glReadPixels(0, 0, (GLsizei)width, (GLsizei)height, GL_RGBA, GL_UNSIGNED_BYTE, g_rgba);
  glBindFramebuffer(GL_READ_FRAMEBUFFER, (GLuint)read_fb);
  glBindBuffer(GL_PIXEL_PACK_BUFFER, (GLuint)pack_buffer);
  glPixelStorei(GL_PACK_ROW_LENGTH, row_length);
  glPixelStorei(GL_PACK_SKIP_ROWS, skip_rows);
  glPixelStorei(GL_PACK_SKIP_PIXELS, skip_pixels);
  glPixelStorei(GL_PACK_ALIGNMENT, alignment);
  if (g_hw.bottom_left_origin) {
    size_t row = (size_t)width * 4;
    uint8_t tmp[4096 * 4];
    if (row <= sizeof(tmp)) {
      for (unsigned y = 0; y < height / 2; y++) {
        uint8_t *a = g_rgba + y * row, *b = g_rgba + (height - 1 - y) * row;
        memcpy(tmp, a, row);
        memcpy(a, b, row);
        memcpy(b, tmp, row);
      }
    }
  }
  for (size_t i = 3; i < need; i += 4) g_rgba[i] = 0xFF;
}
#endif

// A broken game can log on every instruction, which slows it to a crawl.
static int g_log_left;

static void cb_log(enum retro_log_level level, const char *fmt, ...) {
  if (level < RETRO_LOG_WARN || g_log_left <= 0) return;
  g_log_left--;
  va_list args;
  va_start(args, fmt);
  vfprintf(stderr, fmt, args);
  va_end(args);
}

static struct retro_memory_descriptor *g_descs;
static struct retro_memory_map g_mmap;
static rc_libretro_memory_regions_t g_regions;

static void keep_memory_map(const struct retro_memory_map *m) {
  free(g_descs);
  g_descs = calloc(m->num_descriptors ? m->num_descriptors : 1, sizeof *g_descs);
  memcpy(g_descs, m->descriptors, m->num_descriptors * sizeof *g_descs);
  g_mmap.descriptors = g_descs;
  g_mmap.num_descriptors = m->num_descriptors;
}

static void core_memory_info(uint32_t id, rc_libretro_core_memory_info_t *info) {
  info->data = retro_get_memory_data(id);
  info->size = retro_get_memory_size(id);
}

static uint32_t read_core_memory(uint32_t address, uint8_t *buffer, uint32_t size) {
  return rc_libretro_memory_read(&g_regions, address, buffer, size);
}

bool orbit_ra_begin(uint32_t console_id, const char *path, const uint8_t *data, size_t size) {
  if (!g_loaded) return false;
  rc_libretro_memory_destroy(&g_regions);
  if (!rc_libretro_memory_init(&g_regions, g_descs ? &g_mmap : NULL, core_memory_info, console_id)) return false;
  orbit_ra_set_reader(read_core_memory);
  orbit_ra_load_game(console_id, path, data, size);
  return true;
}

static void option_default(const char *key, const char *value) {
  if (!key || !value) return;
  for (int i = 0; i < g_opt_count; i++)
    if (strcmp(g_opt_key[i], key) == 0) return;
  if (g_opt_count == MAX_OPTIONS) return;
  snprintf(g_opt_key[g_opt_count], sizeof g_opt_key[0], "%s", key);
  snprintf(g_opt_val[g_opt_count], sizeof g_opt_val[0], "%s", value);
  g_opt_count++;
}

static void variables_defaults(const struct retro_variable *v) {
  for (; v && v->key; v++) {
    const char *list = v->value ? strstr(v->value, "; ") : NULL;
    if (!list) continue;
    list += 2;
    char first[64];
    size_t n = strcspn(list, "|");
    if (n >= sizeof first) n = sizeof first - 1;
    memcpy(first, list, n);
    first[n] = 0;
    option_default(v->key, first);
  }
}

static void options_v1_defaults(const struct retro_core_option_definition *d) {
  for (; d && d->key; d++) option_default(d->key, d->default_value ? d->default_value : d->values[0].value);
}

static void options_v2_defaults(const struct retro_core_options_v2 *o) {
  if (!o) return;
  for (const struct retro_core_option_v2_definition *d = o->definitions; d && d->key; d++)
    option_default(d->key, d->default_value ? d->default_value : d->values[0].value);
}

static bool cb_environment(unsigned cmd, void *data) {
  switch (cmd) {
  case RETRO_ENVIRONMENT_SET_VARIABLES:
    variables_defaults((const struct retro_variable *)data);
    return true;
  case RETRO_ENVIRONMENT_SET_CORE_OPTIONS:
    options_v1_defaults((const struct retro_core_option_definition *)data);
    return true;
  case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_INTL:
    options_v1_defaults(((const struct retro_core_options_intl *)data)->us);
    return true;
  case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_V2:
    options_v2_defaults((const struct retro_core_options_v2 *)data);
    return true;
  case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_V2_INTL:
    options_v2_defaults(((const struct retro_core_options_v2_intl *)data)->us);
    return true;
  case RETRO_ENVIRONMENT_SET_MEMORY_MAPS:
    keep_memory_map((const struct retro_memory_map *)data);
    return true;
  case RETRO_ENVIRONMENT_SET_PIXEL_FORMAT: {
    enum retro_pixel_format f = *(const enum retro_pixel_format *)data;
    if (f > RETRO_PIXEL_FORMAT_RGB565) return false;
    g_format = f;
    return true;
  }
  case RETRO_ENVIRONMENT_GET_SYSTEM_DIRECTORY:
  case RETRO_ENVIRONMENT_GET_SAVE_DIRECTORY:
    *(const char **)data = g_system_dir ? g_system_dir : getenv("TMPDIR");
    return *(const char **)data != NULL;
#if ORBIT_HW_RENDER
  case RETRO_ENVIRONMENT_SET_HW_RENDER: {
    struct retro_hw_render_callback *cb = data;
    if (cb->context_type != RETRO_HW_CONTEXT_OPENGLES3 && cb->context_type != RETRO_HW_CONTEXT_OPENGLES2 &&
        cb->context_type != RETRO_HW_CONTEXT_OPENGLES_VERSION)
      return false;
    cb->get_current_framebuffer = hw_get_framebuffer;
    cb->get_proc_address = hw_get_proc;
    g_hw = *cb;
    g_hw_on = true;
    return true;
  }
  case RETRO_ENVIRONMENT_GET_PREFERRED_HW_RENDER:
    *(unsigned *)data = RETRO_HW_CONTEXT_OPENGLES3;
    return true;
#endif
  case RETRO_ENVIRONMENT_GET_INPUT_BITMASKS:
    return true;
  case RETRO_ENVIRONMENT_GET_LOG_INTERFACE:
    ((struct retro_log_callback *)data)->log = cb_log;
    return true;
  case RETRO_ENVIRONMENT_GET_CAN_DUPE:
    *(bool *)data = true;
    return true;
  case RETRO_ENVIRONMENT_SET_INPUT_DESCRIPTORS:
  case RETRO_ENVIRONMENT_SET_SUPPORT_ACHIEVEMENTS:
  case RETRO_ENVIRONMENT_SET_CORE_OPTIONS_DISPLAY:
  case RETRO_ENVIRONMENT_SET_SUPPORT_NO_GAME:
  case RETRO_ENVIRONMENT_SET_CONTROLLER_INFO:
    return true;
  case RETRO_ENVIRONMENT_GET_CORE_OPTIONS_VERSION:
    *(unsigned *)data = 0;
    return true;
  case RETRO_ENVIRONMENT_GET_VARIABLE_UPDATE:
    *(bool *)data = g_opt_dirty;
    g_opt_dirty = false;
    return true;
  case RETRO_ENVIRONMENT_GET_VARIABLE: {
    struct retro_variable *var = data;
    var->value = var->key ? option_get(var->key) : NULL;
    return var->value != NULL;
  }
  case RETRO_ENVIRONMENT_SET_GEOMETRY: {
    const struct retro_game_geometry *g = data;
    g_av.geometry = *g;
    return true;
  }
  case RETRO_ENVIRONMENT_SET_SYSTEM_AV_INFO:
    g_av = *(const struct retro_system_av_info *)data;
    return true;
  default:
    return false;
  }
}

static inline void put(uint8_t *o, uint8_t r, uint8_t g, uint8_t b) {
  o[0] = r;
  o[1] = g;
  o[2] = b;
  o[3] = 0xFF;
}

static void cb_video(const void *data, unsigned width, unsigned height, size_t pitch) {
  if (!data) return;
#if ORBIT_HW_RENDER
  if (data == RETRO_HW_FRAME_BUFFER_VALID) {
    hw_readback(width, height);
    return;
  }
#endif
  size_t need = (size_t)width * height * 4;
  if (need > g_rgba_cap) {
    uint8_t *grown = realloc(g_rgba, need);
    if (!grown) return;
    g_rgba = grown;
    g_rgba_cap = need;
  }
  g_width = (int)width;
  g_height = (int)height;
  uint8_t *o = g_rgba;
  for (unsigned y = 0; y < height; y++) {
    const uint8_t *row = (const uint8_t *)data + y * pitch;
    switch (g_format) {
    case RETRO_PIXEL_FORMAT_RGB565:
      for (unsigned x = 0; x < width; x++, o += 4) {
        uint16_t p = ((const uint16_t *)row)[x];
        uint8_t r = (p >> 11) & 0x1F, g = (p >> 5) & 0x3F, b = p & 0x1F;
        put(o, (r << 3) | (r >> 2), (g << 2) | (g >> 4), (b << 3) | (b >> 2));
      }
      break;
    case RETRO_PIXEL_FORMAT_0RGB1555:
      for (unsigned x = 0; x < width; x++, o += 4) {
        uint16_t p = ((const uint16_t *)row)[x];
        uint8_t r = (p >> 10) & 0x1F, g = (p >> 5) & 0x1F, b = p & 0x1F;
        put(o, (r << 3) | (r >> 2), (g << 3) | (g >> 2), (b << 3) | (b >> 2));
      }
      break;
    case RETRO_PIXEL_FORMAT_XRGB8888:
    default:
      for (unsigned x = 0; x < width; x++, o += 4) {
        uint32_t p = ((const uint32_t *)row)[x];
        put(o, (p >> 16) & 0xFF, (p >> 8) & 0xFF, p & 0xFF);
      }
      break;
    }
  }
}

__attribute__((weak)) void orbit_core_after_load(void) {}

static int16_t *g_capture;
static size_t g_capture_frames, g_capture_cap;
static bool g_capturing;

static void capture_push(const int16_t *data, size_t frames) {
  if (g_capture_frames + frames > g_capture_cap) {
    size_t cap = g_capture_cap ? g_capture_cap * 2 : 48000;
    while (cap < g_capture_frames + frames) cap *= 2;
    int16_t *grown = realloc(g_capture, cap * 2 * sizeof(int16_t));
    if (!grown) return;
    g_capture = grown;
    g_capture_cap = cap;
  }
  memcpy(g_capture + g_capture_frames * 2, data, frames * 2 * sizeof(int16_t));
  g_capture_frames += frames;
}

void orbit_audio_capture(bool on) {
  g_capturing = on;
  if (on) g_capture_frames = 0;
}
const int16_t *orbit_audio_capture_data(void) { return g_capture; }
size_t orbit_audio_capture_frames(void) { return g_capture_frames; }
void orbit_audio_capture_free(void) {
  free(g_capture);
  g_capture = NULL;
  g_capture_frames = g_capture_cap = 0;
}

static void cb_audio_sample(int16_t left, int16_t right) {
  int16_t s[2] = {left, right};
  if (g_capturing) capture_push(s, 1);
  else ring_push(s, 1);
}

static size_t cb_audio_batch(const int16_t *data, size_t frames) {
  if (g_capturing) capture_push(data, frames);
  else ring_push(data, frames);
  return frames;
}

static void cb_input_poll(void) {}

static int16_t cb_input_state(unsigned port, unsigned device, unsigned index, unsigned id) {
  (void)index;
  if (port >= ORBIT_PORTS) return 0;
  if (port != 0) {
    if (device == RETRO_DEVICE_ANALOG) {
      if (index > RETRO_DEVICE_INDEX_ANALOG_RIGHT || id > RETRO_DEVICE_ID_ANALOG_Y) return 0;
      return g_port_analog[port][index][id];
    }
    if (device != RETRO_DEVICE_JOYPAD) return 0;
    if (id == RETRO_DEVICE_ID_JOYPAD_MASK) return (int16_t)g_port_pad[port];
    return (g_port_pad[port] >> id) & 1;
  }
  if (device == RETRO_DEVICE_POINTER) {
    switch (id) {
    case RETRO_DEVICE_ID_POINTER_X: return g_ptr_x;
    case RETRO_DEVICE_ID_POINTER_Y: return g_ptr_y;
    case RETRO_DEVICE_ID_POINTER_PRESSED: return g_ptr_down;
    case RETRO_DEVICE_ID_POINTER_COUNT: return g_ptr_down ? 1 : 0;
    default: return 0;
    }
  }
  if (device == RETRO_DEVICE_ANALOG) {
    if (index > RETRO_DEVICE_INDEX_ANALOG_RIGHT || id > RETRO_DEVICE_ID_ANALOG_Y) return 0;
    return g_analog[index][id];
  }
  if (device != RETRO_DEVICE_JOYPAD) return 0;
  if (id == RETRO_DEVICE_ID_JOYPAD_MASK) return (int16_t)g_pad;
  return (g_pad >> id) & 1;
}

void orbit_set_system_dir(const char *path) {
  if (!path) {
    g_system_dir = NULL;
    return;
  }
  strncpy(g_system_dir_buf, path, sizeof(g_system_dir_buf) - 1);
  g_system_dir_buf[sizeof(g_system_dir_buf) - 1] = '\0';
  g_system_dir = g_system_dir_buf;
}

static bool load_game(const struct retro_game_info *info, size_t count);

bool orbit_load(const uint8_t *rom, size_t size, const char *path) {
  struct retro_game_info info = {.path = path, .data = rom, .size = size, .meta = NULL};
  return load_game(&info, 1);
}

bool orbit_load_slot2(const uint8_t *rom, size_t size, const char *path,
                      const uint8_t *rom2, size_t size2, const char *path2) {
  struct retro_game_info info[2] = {
    {.path = path, .data = rom, .size = size, .meta = NULL},
    {.path = path2, .data = rom2, .size = size2, .meta = NULL},
  };
  return load_game(info, 2);
}

static bool load_game(const struct retro_game_info *games, size_t count) {
  orbit_unload();
  g_log_left = 200;
  retro_set_environment(cb_environment);
  retro_set_video_refresh(cb_video);
  retro_set_audio_sample(cb_audio_sample);
  retro_set_audio_sample_batch(cb_audio_batch);
  retro_set_input_poll(cb_input_poll);
  retro_set_input_state(cb_input_state);
  if (!g_inited) {
    retro_init();
    g_inited = true;
  }
  if (count > 1 ? !retro_load_game_special(1, games, count) : !retro_load_game(games)) return false;
  orbit_core_after_load();
  retro_get_system_av_info(&g_av);
  g_width = (int)g_av.geometry.base_width;
  g_height = (int)g_av.geometry.base_height;
  size_t need = (size_t)g_av.geometry.max_width * g_av.geometry.max_height * 4;
  if (need > g_rgba_cap) {
    free(g_rgba);
    g_rgba = calloc(1, need);
    g_rgba_cap = g_rgba ? need : 0;
  }
  atomic_store(&g_read, 0);
  atomic_store(&g_write, 0);
#if ORBIT_HW_RENDER
  if (g_hw_on) {
    unsigned w = g_av.geometry.max_width ? g_av.geometry.max_width : 640;
    unsigned h = g_av.geometry.max_height ? g_av.geometry.max_height : 480;
    if (!hw_create(w, h)) {
      hw_destroy();
      retro_unload_game();
      return false;
    }
    if (g_hw.context_reset) g_hw.context_reset();
  }
#endif
  g_loaded = true;
  g_ran = false;
  return true;
}

void orbit_unload(void) {
#if ORBIT_HW_RENDER
  // The N64 core can only be stopped once it has started.
  if (g_loaded && g_hw_on && !g_ran) orbit_run_frame();
#endif
  g_playing = false;
  audio_close();
  mic_close();
  atomic_store(&g_mic_enabled, false);
  atomic_store(&g_mic_blow, false);
#if ORBIT_HW_RENDER
  gl_make_current();
#endif
  orbit_ra_unload_game();
  rc_libretro_memory_destroy(&g_regions);
  if (g_loaded) {
    retro_unload_game();
    g_loaded = false;
#if ORBIT_HW_RENDER
    // The N64 core stops the game and lets go of it only here; without this
    // the next N64 game is refused.
    if (g_hw_on) {
      retro_deinit();
      g_inited = false;
    }
#endif
  }
  free(g_descs);
  g_descs = NULL;
#if ORBIT_HW_RENDER
  hw_destroy();
#endif
  g_pad = 0;
  memset(g_port_pad, 0, sizeof(g_port_pad));
  memset(g_port_analog, 0, sizeof(g_port_analog));
}

void orbit_reset(void) {
  if (g_loaded) retro_reset();
}

void orbit_set_pad(uint32_t mask) { g_pad = mask; }

void orbit_set_pointer(int16_t x, int16_t y, bool down) {
  g_ptr_x = x;
  g_ptr_y = y;
  g_ptr_down = down;
}

void orbit_set_analog(unsigned stick, int16_t x, int16_t y) {
  if (stick > 1) return;
  g_analog[stick][0] = x;
  g_analog[stick][1] = y;
}

void orbit_set_port_pad(unsigned port, uint32_t mask) {
  if (port == 0) g_pad = mask;
  else if (port < ORBIT_PORTS) g_port_pad[port] = mask;
}

void orbit_set_port_analog(unsigned port, unsigned stick, int16_t x, int16_t y) {
  if (stick > 1) return;
  if (port == 0) { g_analog[stick][0] = x; g_analog[stick][1] = y; }
  else if (port < ORBIT_PORTS) { g_port_analog[port][stick][0] = x; g_port_analog[port][stick][1] = y; }
}

static volatile int32_t g_wfc_state = 0;
int32_t orbit_wfc_state(void) { return g_wfc_state; }
void orbit_host_set_wfc(int32_t state) { g_wfc_state = state; }

void orbit_set_option(const char *key, const char *value) {
  if (!key || !value) return;
  for (int i = 0; i < g_opt_count; i++) {
    if (strcmp(g_opt_key[i], key) == 0) {
      strncpy(g_opt_val[i], value, sizeof(g_opt_val[i]) - 1);
      g_opt_dirty = true;
      return;
    }
  }
  if (g_opt_count == MAX_OPTIONS) return;
  strncpy(g_opt_key[g_opt_count], key, sizeof(g_opt_key[0]) - 1);
  strncpy(g_opt_val[g_opt_count], value, sizeof(g_opt_val[0]) - 1);
  g_opt_count++;
  g_opt_dirty = true;
}

void orbit_run_frame(void) {
  if (!g_loaded) return;
#if ORBIT_HW_RENDER
  if (g_hw_on) {
    gl_make_current();
    glBindFramebuffer(GL_FRAMEBUFFER, g_fbo);
  }
#endif
  retro_run();
  g_ran = true;
  orbit_ra_do_frame();
}

const uint8_t *orbit_frame(void) { return g_rgba; }
int orbit_frame_width(void) { return g_width; }
int orbit_frame_height(void) { return g_height; }
double orbit_fps(void) { return g_av.timing.fps; }
double orbit_sample_rate(void) { return g_av.timing.sample_rate; }

#if defined(__APPLE__)
static AudioQueueRef g_mic_queue = NULL;

static void mic_callback(void *user, AudioQueueRef queue, AudioQueueBufferRef buffer,
                         const AudioTimeStamp *time, UInt32 packets,
                         const AudioStreamPacketDescription *desc) {
  (void)user; (void)time; (void)packets; (void)desc;
  const int16_t *in = (const int16_t *)buffer->mAudioData;
  size_t count = buffer->mAudioDataByteSize / 2;
  unsigned w = atomic_load_explicit(&g_mic_w, memory_order_relaxed);
  for (size_t i = 0; i < count; i++) g_mic_ring[(w + i) & (MIC_RING - 1)] = in[i];
  atomic_store_explicit(&g_mic_w, (w + count) & (MIC_RING - 1), memory_order_release);
  AudioQueueEnqueueBuffer(queue, buffer, 0, NULL);
}

static void mic_open(void) {
  if (g_mic_queue) return;
  AudioStreamBasicDescription f = {0};
  f.mSampleRate = 44100;
  f.mFormatID = kAudioFormatLinearPCM;
  f.mFormatFlags = kLinearPCMFormatFlagIsSignedInteger | kLinearPCMFormatFlagIsPacked;
  f.mChannelsPerFrame = 1;
  f.mBitsPerChannel = 16;
  f.mBytesPerFrame = 2;
  f.mFramesPerPacket = 1;
  f.mBytesPerPacket = 2;
  if (AudioQueueNewInput(&f, mic_callback, NULL, NULL, NULL, 0, &g_mic_queue) != noErr) {
    g_mic_queue = NULL;
    return;
  }
  for (int i = 0; i < 3; i++) {
    AudioQueueBufferRef b;
    if (AudioQueueAllocateBuffer(g_mic_queue, 735 * 2, &b) == noErr) {
      AudioQueueEnqueueBuffer(g_mic_queue, b, 0, NULL);
    }
  }
  if (AudioQueueStart(g_mic_queue, NULL) != noErr) {
    AudioQueueDispose(g_mic_queue, true);
    g_mic_queue = NULL;
  }
}

static void mic_close(void) {
  if (!g_mic_queue) return;
  AudioQueueStop(g_mic_queue, true);
  AudioQueueDispose(g_mic_queue, true);
  g_mic_queue = NULL;
  atomic_store(&g_mic_r, atomic_load(&g_mic_w));
}
#else
static void mic_open(void) {}
static void mic_close(void) {}
#endif

void orbit_set_microphone(bool enabled) {
  atomic_store(&g_mic_enabled, enabled);
  if (!enabled) mic_close();
}

void orbit_mic_push(const int16_t *samples, size_t count) {
  unsigned w = atomic_load_explicit(&g_mic_w, memory_order_relaxed);
  for (size_t i = 0; i < count; i++) g_mic_ring[(w + i) & (MIC_RING - 1)] = samples[i];
  atomic_store_explicit(&g_mic_w, (w + count) & (MIC_RING - 1), memory_order_release);
}

void orbit_mic_blow(bool blowing) { atomic_store(&g_mic_blow, blowing); }
bool orbit_mic_blowing(void) { return atomic_load(&g_mic_blow); }

size_t orbit_mic_read(int16_t *out, size_t n) {
  static int16_t last[1024];
  static size_t last_n = 0;
  static bool primed = false;
  if (!atomic_load(&g_mic_enabled) || n == 0 || n > 1024) return 0;
  unsigned w = atomic_load_explicit(&g_mic_w, memory_order_acquire);
  unsigned r = atomic_load_explicit(&g_mic_r, memory_order_relaxed);
  size_t avail = (w - r) & (MIC_RING - 1);
  if (!primed) {
    if (avail < n * 2) {
      memcpy(out, last, last_n * sizeof(int16_t));
      return last_n;
    }
    primed = true;
  }
  if (avail > n * 4) {
    r = (w - n * 2) & (MIC_RING - 1);
    avail = n * 2;
  }
  if (avail < n) {
    primed = false;
    memcpy(out, last, last_n * sizeof(int16_t));
    return last_n;
  }
  for (size_t i = 0; i < n; i++) out[i] = g_mic_ring[(r + i) & (MIC_RING - 1)];
  atomic_store_explicit(&g_mic_r, (r + n) & (MIC_RING - 1), memory_order_relaxed);
  memcpy(last, out, n * sizeof(int16_t));
  last_n = n;
  return n;
}

void orbit_audio_start(void) {
  if (!g_loaded) return;
  audio_open(g_av.timing.sample_rate);
#if defined(__APPLE__)
  if (g_queue) AudioQueueStart(g_queue, NULL);
#endif
  g_playing = true;
  if (atomic_load(&g_mic_enabled)) mic_open();
}

void orbit_audio_pause(void) {
  g_playing = false;
  mic_close();
#if defined(__APPLE__)
  if (g_queue) AudioQueuePause(g_queue);
#endif
  atomic_store(&g_read, atomic_load(&g_write));
}

void orbit_audio_set_muted(bool muted) { atomic_store(&g_muted, muted); }

void orbit_audio_set_volume(float volume) {
#if defined(__APPLE__)
  if (g_queue) AudioQueueSetParameter(g_queue, kAudioQueueParam_Volume, volume);
#else
  (void)volume;
#endif
}

void orbit_audio_set_speed(double speed) {
  if (speed < 0.5) speed = 0.5;
  if (speed > 1) speed = 1;
  if (speed == g_speed) return;
  g_speed = speed;
  audio_close();
  if (g_playing) orbit_audio_start();
}

void orbit_audio_session(bool respect_silent, bool mix, bool pause_others) {
#if defined(__APPLE__) && TARGET_OS_IPHONE
  Class cls = objc_getClass("AVAudioSession");
  if (!cls) return;
  id session = ((id(*)(Class, SEL))objc_msgSend)(cls, sel_registerName("sharedInstance"));
  CFStringRef category;
  unsigned long options = 0;
  if (atomic_load(&g_mic_enabled)) {
    category = CFSTR("AVAudioSessionCategoryPlayAndRecord");
    options = 0x8 | 0x20;
    if (mix) options |= 0x1;
    else if (!pause_others) options |= 0x1 | 0x2;
  } else if (respect_silent) {
    category = pause_others && !mix ? CFSTR("AVAudioSessionCategorySoloAmbient") : CFSTR("AVAudioSessionCategoryAmbient");
  } else {
    category = CFSTR("AVAudioSessionCategoryPlayback");
    if (mix) options = 0x1;
    else if (!pause_others) options = 0x1 | 0x2;
  }
  ((BOOL(*)(id, SEL, id, unsigned long, id *))objc_msgSend)(
      session, sel_registerName("setCategory:withOptions:error:"), (id)category, options, NULL);
  ((BOOL(*)(id, SEL, BOOL, id *))objc_msgSend)(session, sel_registerName("setActive:error:"), YES, NULL);
#else
  (void)respect_silent; (void)mix; (void)pause_others;
#endif
}

void orbit_audio_respect_silent_mode(bool respect) { orbit_audio_session(respect, false, true); }

size_t orbit_state_size(void) { return g_loaded ? retro_serialize_size() : 0; }
bool orbit_state_save(uint8_t *out, size_t size) { return g_loaded && retro_serialize(out, size); }
bool orbit_state_load(const uint8_t *data, size_t size) { return g_loaded && retro_unserialize(data, size); }

uint8_t *orbit_save_ram(void) { return g_loaded ? retro_get_memory_data(RETRO_MEMORY_SAVE_RAM) : NULL; }
size_t orbit_save_ram_size(void) { return g_loaded ? retro_get_memory_size(RETRO_MEMORY_SAVE_RAM) : 0; }
uint8_t *orbit_system_ram(void) { return g_loaded ? retro_get_memory_data(RETRO_MEMORY_SYSTEM_RAM) : NULL; }
size_t orbit_system_ram_size(void) { return g_loaded ? retro_get_memory_size(RETRO_MEMORY_SYSTEM_RAM) : 0; }
uint8_t *orbit_rtc(void) { return g_loaded ? retro_get_memory_data(RETRO_MEMORY_RTC) : NULL; }
size_t orbit_rtc_size(void) { return g_loaded ? retro_get_memory_size(RETRO_MEMORY_RTC) : 0; }

void orbit_cheats_reset(void) {
  if (g_loaded) retro_cheat_reset();
}

void orbit_cheat_add(unsigned index, const char *code) {
  if (g_loaded) retro_cheat_set(index, true, code);
}
