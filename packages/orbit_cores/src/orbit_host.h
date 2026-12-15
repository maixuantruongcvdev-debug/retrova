#ifndef ORBIT_HOST_H
#define ORBIT_HOST_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

void orbit_set_system_dir(const char *path);
bool orbit_load(const uint8_t *rom, size_t size, const char *path);
bool orbit_load_slot2(const uint8_t *rom, size_t size, const char *path,
                      const uint8_t *rom2, size_t size2, const char *path2);
void orbit_unload(void);
void orbit_reset(void);

void orbit_set_pad(uint32_t mask);
void orbit_set_port_pad(unsigned port, uint32_t mask);
void orbit_set_port_analog(unsigned port, unsigned stick, int16_t x, int16_t y);
void orbit_set_pointer(int16_t x, int16_t y, bool down);
void orbit_set_analog(unsigned stick, int16_t x, int16_t y);
void orbit_set_option(const char *key, const char *value);

int32_t orbit_wfc_state(void);
void orbit_host_set_wfc(int32_t state);
void orbit_run_frame(void);

const uint8_t *orbit_frame(void);
int orbit_frame_width(void);
int orbit_frame_height(void);
double orbit_fps(void);
double orbit_sample_rate(void);

void orbit_audio_start(void);
void orbit_audio_pause(void);
void orbit_audio_set_muted(bool muted);
void orbit_audio_set_volume(float volume);
void orbit_audio_set_speed(double speed);
void orbit_audio_respect_silent_mode(bool respect);
void orbit_audio_session(bool respect_silent, bool mix, bool pause_others);

void orbit_set_microphone(bool enabled);
void orbit_mic_push(const int16_t *samples, size_t count);
void orbit_mic_blow(bool blowing);
bool orbit_mic_blowing(void);
size_t orbit_mic_read(int16_t *out, size_t n);

size_t orbit_state_size(void);
bool orbit_state_save(uint8_t *out, size_t size);
bool orbit_state_load(const uint8_t *data, size_t size);

uint8_t *orbit_save_ram(void);
size_t orbit_save_ram_size(void);
uint8_t *orbit_rtc(void);
uint8_t *orbit_system_ram(void);
size_t orbit_system_ram_size(void);

#include "orbit_link.h"
void orbit_core_after_load(void);

void orbit_audio_capture(bool on);
const int16_t *orbit_audio_capture_data(void);
size_t orbit_audio_capture_frames(void);
void orbit_audio_capture_free(void);
size_t orbit_rtc_size(void);

void orbit_cheats_reset(void);
void orbit_cheat_add(unsigned index, const char *code);

bool orbit_ra_begin(uint32_t console_id, const char *path, const uint8_t *data, size_t size);

#include "orbit_cheevos.h"

#endif
