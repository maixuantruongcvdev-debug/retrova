#include <mgba/core/core.h>
#include <mgba/core/timing.h>
#include <mgba/internal/gba/gba.h>
#include <mgba/internal/gba/io.h>
#include <mgba/internal/gba/sio.h>

#include "orbit_link.h"

struct mCore *orbit_mgba_core(void);

struct OrbitLinkDriver {
  struct GBASIODriver d;
  struct mTimingEvent poll;
  struct mTimingEvent finish;
  uint16_t recv[4];
};

static struct OrbitLinkDriver g_driver;

#define POLL_CYCLES 2048

static void complete(struct GBASIO *sio, const uint16_t recv[4], int id) {
  for (int i = 0; i < 4; i++) sio->p->memory.io[(REG_SIOMULTI0 >> 1) + i] = recv[i];
  sio->rcnt |= 1;
  sio->siocnt = GBASIOMultiplayerClearBusy(sio->siocnt);
  sio->siocnt = GBASIOMultiplayerSetId(sio->siocnt, id);
  sio->p->memory.io[REG_SIOCNT >> 1] = sio->siocnt;
  if (GBASIOMultiplayerIsIrq(sio->siocnt)) GBARaiseIRQ(sio->p, GBA_IRQ_SIO, 0);
}

static void link_flags(struct GBASIO *sio) {
  bool on = orbit_link_connected();
  sio->siocnt = GBASIOMultiplayerSetSlave(sio->siocnt, !(on && orbit_link_is_parent()));
  sio->siocnt = GBASIOMultiplayerSetReady(sio->siocnt, on);
  sio->siocnt = GBASIOMultiplayerSetError(sio->siocnt, false);
}

static void on_poll(struct mTiming *timing, void *ctx, uint32_t late) {
  struct OrbitLinkDriver *drv = ctx;
  struct GBASIO *sio = drv->d.p;
  uint16_t parent, mine;
  if (sio->mode == SIO_MULTI && orbit_link_take_incoming(&parent, &mine)) {
    uint16_t recv[4] = {parent, mine, 0xFFFF, 0xFFFF};
    complete(sio, recv, 1);
  }
  link_flags(sio);
  sio->p->memory.io[REG_SIOCNT >> 1] =
      (sio->p->memory.io[REG_SIOCNT >> 1] & ~0x7C) | (sio->siocnt & 0x7C);
  mTimingSchedule(timing, &drv->poll, POLL_CYCLES - (int32_t)late);
}

static void on_finish(struct mTiming *timing, void *ctx, uint32_t late) {
  (void)timing;
  (void)late;
  struct OrbitLinkDriver *drv = ctx;
  complete(drv->d.p, drv->recv, 0);
}

static bool load(struct GBASIODriver *d) {
  struct OrbitLinkDriver *drv = (struct OrbitLinkDriver *)d;
  struct mTiming *timing = &d->p->p->timing;
  if (!mTimingIsScheduled(timing, &drv->poll)) mTimingSchedule(timing, &drv->poll, POLL_CYCLES);
  return true;
}

static bool unload(struct GBASIODriver *d) {
  struct OrbitLinkDriver *drv = (struct OrbitLinkDriver *)d;
  struct mTiming *timing = &d->p->p->timing;
  mTimingDeschedule(timing, &drv->poll);
  mTimingDeschedule(timing, &drv->finish);
  return true;
}

static uint16_t write_register(struct GBASIODriver *d, uint32_t address, uint16_t value) {
  struct OrbitLinkDriver *drv = (struct OrbitLinkDriver *)d;
  struct GBASIO *sio = d->p;
  if (address == REG_SIOMLT_SEND) {
    orbit_link_set_child_send(value);
    return value;
  }
  if (address != REG_SIOCNT) return value;
  link_flags(sio);
  bool start = value & 0x0080;
  if (start && orbit_link_connected() && orbit_link_is_parent() &&
      !mTimingIsScheduled(&sio->p->timing, &drv->finish)) {
    uint16_t send = sio->p->memory.io[REG_SIOMLT_SEND >> 1];
    uint16_t theirs;
    orbit_link_transfer(send, &theirs, 250);
    drv->recv[0] = send;
    drv->recv[1] = theirs;
    drv->recv[2] = drv->recv[3] = 0xFFFF;
    sio->siocnt = GBASIOMultiplayerFillBusy(sio->siocnt);
    mTimingSchedule(&sio->p->timing, &drv->finish,
                    GBASIOCyclesPerTransfer[GBASIOMultiplayerGetBaud(value)][1]);
  } else if (start) {
    value &= ~0x0080;
  }
  value &= 0xFF83;
  value |= sio->siocnt & 0x00FC;
  return value;
}

void orbit_core_after_load(void) {
  struct mCore *core = orbit_mgba_core();
  if (!core || core->platform(core) != mPLATFORM_GBA) return;
  struct GBA *gba = core->board;
  memset(&g_driver, 0, sizeof g_driver);
  g_driver.d.load = load;
  g_driver.d.unload = unload;
  g_driver.d.writeRegister = write_register;
  g_driver.poll.context = &g_driver;
  g_driver.poll.name = "Orbit Link poll";
  g_driver.poll.callback = on_poll;
  g_driver.poll.priority = 0x80;
  g_driver.finish.context = &g_driver;
  g_driver.finish.name = "Orbit Link transfer";
  g_driver.finish.callback = on_finish;
  g_driver.finish.priority = 0x80;
  GBASIOSetDriver(&gba->sio, &g_driver.d, SIO_MULTI);
}
