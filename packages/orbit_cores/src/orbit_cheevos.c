#include "orbit_cheevos.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "rc_client.h"
#include "rc_api_request.h"

static rc_client_t *g_client;
static orbit_ra_http_fn g_http;
static orbit_ra_reader_fn g_reader;

#define MAX_REQUESTS 32
typedef struct {
  int32_t id;
  char *url, *post, *type;
  rc_client_server_callback_t callback;
  void *data;
} request_t;
static request_t g_requests[MAX_REQUESTS];
static int32_t g_next_id = 1;

static request_t *find(int32_t id) {
  for (int i = 0; i < MAX_REQUESTS; i++)
    if (g_requests[i].id == id) return &g_requests[i];
  return NULL;
}

static char *dup(const char *s) { return s ? strdup(s) : NULL; }

static void server_call(const rc_api_request_t *req, rc_client_server_callback_t cb, void *data, rc_client_t *c) {
  (void)c;
  request_t *slot = find(0);
  if (!slot || !g_http) {
    rc_api_server_response_t r = {"", 0, RC_API_SERVER_RESPONSE_RETRYABLE_CLIENT_ERROR};
    cb(&r, data);
    return;
  }
  *slot = (request_t){g_next_id++, dup(req->url), dup(req->post_data), dup(req->content_type), cb, data};
  g_http(slot->id);
}

const char *orbit_ra_request_url(int32_t id) { request_t *r = find(id); return r ? r->url : NULL; }
const char *orbit_ra_request_post(int32_t id) { request_t *r = find(id); return r ? r->post : NULL; }
const char *orbit_ra_request_content_type(int32_t id) { request_t *r = find(id); return r ? r->type : NULL; }

void orbit_ra_http_done(int32_t id, const char *body, size_t length, int status) {
  request_t *r = find(id);
  if (!r) return;
  request_t done = *r;
  *r = (request_t){0};
  rc_api_server_response_t resp = {body ? body : "", body ? length : 0, status};
  done.callback(&resp, done.data);
  free(done.url);
  free(done.post);
  free(done.type);
}

#define MAX_EVENTS 64
static char *g_events[MAX_EVENTS];
static int g_head, g_count;
static char *g_current;

static void clean(char *s) {
  for (; *s; s++)
    if (*s == '\t' || *s == '\n' || *s == '\r') *s = ' ';
}

static void push(const char *kind, const char *a, const char *b, const char *c, const char *d, const char *e) {
  const char *f[] = {a, b, c, d, e};
  size_t n = strlen(kind) + 1;
  for (int i = 0; i < 5; i++) n += (f[i] ? strlen(f[i]) : 0) + 1;
  char *line = malloc(n);
  strcpy(line, kind);
  for (int i = 0; i < 5 && f[i]; i++) {
    char *at = line + strlen(line);
    *at++ = '\t';
    strcpy(at, f[i]);
    clean(at);
  }
  if (g_count == MAX_EVENTS) {
    free(g_events[g_head]);
    g_head = (g_head + 1) % MAX_EVENTS;
    g_count--;
  }
  g_events[(g_head + g_count++) % MAX_EVENTS] = line;
}

const char *orbit_ra_next_event(void) {
  free(g_current);
  g_current = NULL;
  if (!g_count) return NULL;
  g_current = g_events[g_head];
  g_head = (g_head + 1) % MAX_EVENTS;
  g_count--;
  return g_current;
}

static void on_event(const rc_client_event_t *e, rc_client_t *c) {
  (void)c;
  char id[16], points[16];
  switch (e->type) {
    case RC_CLIENT_EVENT_ACHIEVEMENT_TRIGGERED:
      snprintf(id, sizeof id, "%u", e->achievement->id);
      snprintf(points, sizeof points, "%u", e->achievement->points);
      push("unlock", id, e->achievement->title, e->achievement->description, points,
           e->achievement->badge_url ? e->achievement->badge_url : "");
      break;
    case RC_CLIENT_EVENT_GAME_COMPLETED: {
      const rc_client_game_t *g = rc_client_get_game_info(g_client);
      push("completed", g ? g->title : "", NULL, NULL, NULL, NULL);
      break;
    }
    case RC_CLIENT_EVENT_SERVER_ERROR:
      push("error", e->server_error->error_message, NULL, NULL, NULL, NULL);
      break;
    case RC_CLIENT_EVENT_RESET:
      push("reset", NULL, NULL, NULL, NULL, NULL);
      break;
    default:
      break;
  }
}

static uint32_t read_memory(uint32_t address, uint8_t *buffer, uint32_t size, rc_client_t *c) {
  (void)c;
  return g_reader ? g_reader(address, buffer, size) : 0;
}

void orbit_ra_init(orbit_ra_http_fn http) {
  g_http = http;
  if (g_client) return;
  g_client = rc_client_create(read_memory, server_call);
  rc_client_set_event_handler(g_client, on_event);
  rc_client_set_hardcore_enabled(g_client, 0);
}

const char *orbit_ra_user_agent_clause(void) {
  static char clause[64];
  if (g_client) rc_client_get_user_agent_clause(g_client, clause, sizeof clause);
  return clause;
}

static void on_login(int result, const char *error, rc_client_t *c, void *u) {
  (void)u;
  if (result != RC_OK) {
    push("login_fail", error ? error : rc_error_str(result), NULL, NULL, NULL, NULL);
    return;
  }
  const rc_client_user_t *user = rc_client_get_user_info(c);
  char score[16];
  snprintf(score, sizeof score, "%u", user->score_casual);
  push("login_ok", user->username, user->token, user->display_name, score, NULL);
}

void orbit_ra_login_password(const char *user, const char *password) {
  if (g_client) rc_client_begin_login_with_password(g_client, user, password, on_login, NULL);
}

void orbit_ra_login_token(const char *user, const char *token) {
  if (g_client) rc_client_begin_login_with_token(g_client, user, token, on_login, NULL);
}

void orbit_ra_logout(void) {
  if (g_client) rc_client_logout(g_client);
}

void orbit_ra_set_hardcore(bool enabled) {
  if (g_client) rc_client_set_hardcore_enabled(g_client, enabled);
}

void orbit_ra_set_reader(orbit_ra_reader_fn reader) { g_reader = reader; }

static void on_game(int result, const char *error, rc_client_t *c, void *u) {
  (void)u;
  if (result != RC_OK) {
    push("game_fail", error ? error : rc_error_str(result), NULL, NULL, NULL, NULL);
    return;
  }
  const rc_client_game_t *g = rc_client_get_game_info(c);
  rc_client_user_game_summary_t s;
  rc_client_get_user_game_summary(c, &s);
  char unlocked[16], total[16];
  snprintf(unlocked, sizeof unlocked, "%u", s.num_unlocked_achievements);
  snprintf(total, sizeof total, "%u", s.num_promoted_achievements);
  push("game_ok", g ? g->title : "", unlocked, total, NULL, NULL);
}

void orbit_ra_load_game(uint32_t console_id, const char *path, const uint8_t *data, size_t size) {
  if (!g_client) return;
  rc_client_begin_identify_and_load_game(g_client, console_id, path, data, size, on_game, NULL);
}

void orbit_ra_unload_game(void) {
  if (g_client) rc_client_unload_game(g_client);
  g_reader = NULL;
}

void orbit_ra_do_frame(void) {
  if (g_client && g_reader) rc_client_do_frame(g_client);
}

void orbit_ra_idle(void) {
  if (g_client) rc_client_idle(g_client);
}

void orbit_ra_reset(void) {
  if (g_client) rc_client_reset(g_client);
}

const char *orbit_ra_achievements(void) {
  static char *text;
  free(text);
  text = NULL;
  if (!g_client) return "";
  rc_client_achievement_list_t *list =
      rc_client_create_achievement_list(g_client, RC_CLIENT_ACHIEVEMENT_CATEGORY_PROMOTED, RC_CLIENT_ACHIEVEMENT_LIST_GROUPING_LOCK_STATE);
  if (!list) return "";
  size_t cap = 1024, len = 0;
  text = calloc(cap, 1);
  for (uint32_t b = 0; b < list->num_buckets; b++) {
    for (uint32_t i = 0; i < list->buckets[b].num_achievements; i++) {
      const rc_client_achievement_t *a = list->buckets[b].achievements[i];
      char title[256], desc[512];
      snprintf(title, sizeof title, "%s", a->title ? a->title : "");
      snprintf(desc, sizeof desc, "%s", a->description ? a->description : "");
      clean(title);
      clean(desc);
      const char *badge = a->unlocked ? a->badge_url : a->badge_locked_url;
      size_t need = strlen(title) + strlen(desc) + strlen(badge ? badge : "") + strlen(a->measured_progress) + 64;
      if (len + need >= cap) {
        while (len + need >= cap) cap *= 2;
        text = realloc(text, cap);
      }
      len += snprintf(text + len, cap - len, "%u\t%s\t%s\t%u\t%d\t%s\t%s\n", a->id, title, desc, a->points,
                      a->unlocked ? 1 : 0, badge ? badge : "", a->measured_progress);
    }
  }
  rc_client_destroy_achievement_list(list);
  return text;
}
