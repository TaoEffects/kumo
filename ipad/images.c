// Vidéo sur iPad : Firefox passe ses images d'un processus à l'autre par leur numéro (IOSurfaceLookup), ce que le noyau d'iPadOS refuse.
// Ici, chaque image est aussi envoyée par un port Mach, le chemin normal d'Apple ; le numéro ne sert plus qu'à la retrouver.
// Plus strict que le réglage du noyau qui rouvre les numéros à tous les programmes : seuls les processus de ce Kumo connaissent le port.
#include <CoreFoundation/CoreFoundation.h>
#include <IOSurface/IOSurface.h>
#include <mach/mach.h>
#include <mach-o/dyld.h>
#include <pthread.h>
#include <servers/bootstrap.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <errno.h>
#define NB 192
typedef struct { mach_msg_header_t h; mach_msg_body_t b; mach_msg_port_descriptor_t p; uint32_t id; } Envoi;
typedef struct { Envoi e; mach_msg_trailer_t t; } Recu;
static mach_port_t service;
static int parent;
static struct { uint32_t id; IOSurfaceRef s; unsigned long vu; } table[NB];
static unsigned long horloge;
static pthread_mutex_t verrou = PTHREAD_MUTEX_INITIALIZER;
static pthread_cond_t arrive = PTHREAD_COND_INITIALIZER;

static void ranger(uint32_t id, IOSurfaceRef s) {
  pthread_mutex_lock(&verrou);
  int i, v = 0;
  for (i = 0; i < NB; i++) { if (table[i].s && table[i].id == id) { v = i; break; } if (table[i].vu < table[v].vu) v = i; }
  IOSurfaceRef vieux = table[v].s;
  table[v].id = id; table[v].s = s; table[v].vu = ++horloge;
  pthread_cond_broadcast(&arrive);
  pthread_mutex_unlock(&verrou);
  if (vieux) CFRelease(vieux);
}
static void *ecouter(void *x) {
  for (;;) {
    Recu m;
    if (mach_msg(&m.e.h, MACH_RCV_MSG, 0, sizeof m, service, MACH_MSG_TIMEOUT_NONE, MACH_PORT_NULL)) continue;
    if (!(m.e.h.msgh_bits & MACH_MSGH_BITS_COMPLEX) || m.e.b.msgh_descriptor_count != 1 || m.e.h.msgh_size != sizeof(Envoi)) { mach_msg_destroy(&m.e.h); continue; }
    IOSurfaceRef s = IOSurfaceLookupFromMachPort(m.e.p.name);
    mach_port_deallocate(mach_task_self(), m.e.p.name);
    // Le numéro annoncé doit être le vrai : un processus ne peut pas se faire passer pour l'image d'un autre.
    if (s && IOSurfaceGetID(s) == m.e.id) ranger(m.e.id, s); else if (s) CFRelease(s);
  }
  return 0;
}
static IOSurfaceID k_id(IOSurfaceRef s) {
  IOSurfaceID id = IOSurfaceGetID(s);
  if (parent || !service || !s) return id;
  CFTypeRef deja = IOSurfaceCopyValue(s, CFSTR("kumo"));
  if (deja) { CFRelease(deja); return id; }
  mach_port_t p = IOSurfaceCreateMachPort(s);
  if (!p) return id;
  Envoi m = { .h = { .msgh_bits = MACH_MSGH_BITS_SET(MACH_MSG_TYPE_COPY_SEND, 0, 0, MACH_MSGH_BITS_COMPLEX), .msgh_size = sizeof m, .msgh_remote_port = service }, .b = { 1 },
              .p = { .name = p, .disposition = MACH_MSG_TYPE_MOVE_SEND, .type = MACH_MSG_PORT_DESCRIPTOR }, .id = id };
  if (mach_msg(&m.h, MACH_SEND_MSG | MACH_SEND_TIMEOUT, sizeof m, 0, MACH_PORT_NULL, 20, MACH_PORT_NULL)) mach_port_deallocate(mach_task_self(), p);
  else IOSurfaceSetValue(s, CFSTR("kumo"), kCFBooleanTrue);
  return id;
}
static IOSurfaceRef k_lookup(IOSurfaceID id) {
  IOSurfaceRef s = IOSurfaceLookup(id);
  if (s || !parent) return s;
  struct timespec fin; clock_gettime(CLOCK_REALTIME, &fin); fin.tv_nsec += 40000000; if (fin.tv_nsec >= 1000000000) { fin.tv_sec++; fin.tv_nsec -= 1000000000; }
  pthread_mutex_lock(&verrou);
  for (int encore = 1; ; ) {
    for (int i = 0; i < NB; i++) if (table[i].s && table[i].id == id) { table[i].vu = ++horloge; s = (IOSurfaceRef)CFRetain(table[i].s); break; }
    if (s || !encore) break;
    if (pthread_cond_timedwait(&arrive, &verrou, &fin) == ETIMEDOUT) encore = 0;
  }
  pthread_mutex_unlock(&verrou);
  return s;
}
// Les vraies fonctions restent celles appelées ici : dyld ne remplace que dans les autres bibliothèques.
__attribute__((used, section("__DATA,__interpose"))) static struct { const void *a, *b; } echange[] = { { k_id, IOSurfaceGetID }, { k_lookup, IOSurfaceLookup } };

__attribute__((constructor)) static void debut(void) {
  char ou[4096]; uint32_t n = sizeof ou;
  if (_NSGetExecutablePath(ou, &n)) return;
  const char *nom = strrchr(ou, '/');
  parent = nom && !strcmp(nom, "/firefox");
  if (parent) {
    char c[64]; snprintf(c, sizeof c, "local.kumo.images.%d.%08x", getpid(), arc4random());
    if (mach_port_allocate(mach_task_self(), MACH_PORT_RIGHT_RECEIVE, &service) || mach_port_insert_right(mach_task_self(), service, service, MACH_MSG_TYPE_MAKE_SEND)) { service = 0; return; }
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    if (bootstrap_register(bootstrap_port, c, service)) { service = 0; return; }
    setenv("KUMO_IMAGES", c, 1);
    pthread_t t; pthread_create(&t, 0, ecouter, 0); pthread_detach(t);
  } else {
    const char *c = getenv("KUMO_IMAGES"); // pris avant que Firefox n'enferme le processus
    if (c) bootstrap_look_up(bootstrap_port, c, &service);
  }
}
