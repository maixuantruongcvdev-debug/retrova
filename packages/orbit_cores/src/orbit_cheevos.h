#ifndef ORBIT_CHEEVOS_H
#define ORBIT_CHEEVOS_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

typedef void (*orbit_ra_http_fn)(int32_t id);
typedef uint32_t (*orbit_ra_reader_fn)(uint32_t address, uint8_t *buffer, uint32_t size);

void orbit_ra_init(orbit_ra_http_fn http);
const char *orbit_ra_request_url(int32_t id);
const char *orbit_ra_request_post(int32_t id);
const char *orbit_ra_request_content_type(int32_t id);
void orbit_ra_http_done(int32_t id, const char *body, size_t length, int status);
const char *orbit_ra_user_agent_clause(void);

void orbit_ra_login_password(const char *user, const char *password);
void orbit_ra_login_token(const char *user, const char *token);
void orbit_ra_logout(void);
void orbit_ra_set_hardcore(bool enabled);

void orbit_ra_set_reader(orbit_ra_reader_fn reader);
void orbit_ra_load_game(uint32_t console_id, const char *path, const uint8_t *data, size_t size);
void orbit_ra_unload_game(void);
void orbit_ra_do_frame(void);
void orbit_ra_idle(void);
void orbit_ra_reset(void);

const char *orbit_ra_next_event(void);

const char *orbit_ra_achievements(void);

#endif
