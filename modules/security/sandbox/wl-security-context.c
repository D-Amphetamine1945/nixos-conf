// wl-security-context SOCKET APP-ID -- PROGRAMM [ARGUMENTE …]
//
// Legt beim Compositor (Hyprland) einen Wayland-Sicherheitskontext an
// (Protokoll wp_security_context_v1) und startet dann PROGRAMM. Wer sich über SOCKET
// verbindet, gilt für den Compositor als Sandbox-Client und sieht nur die Grundprotokolle:
// kein Bildschirm abgreifen (screencopy), keine Zwischenablage im Hintergrund
// (data-control), keine virtuelle Tastatur, keine Fensterliste, keine Overlays.
//
// Der Kontext lebt, solange PROGRAMM (oder einer seiner Kindprozesse) das Schreibende
// der Pipe offen hält; danach nimmt der Compositor keine neuen Verbindungen mehr an.
// Fehlt dem Compositor das Protokoll, bricht das Programm ab, statt ungeschützt zu starten.
#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <unistd.h>
#include <wayland-client.h>

#include "security-context-v1-client-protocol.h"

static struct wp_security_context_manager_v1 *manager;

static void global_add(void *data, struct wl_registry *registry, uint32_t name,
                       const char *interface, uint32_t version) {
  (void)data;
  (void)version;
  if (strcmp(interface, wp_security_context_manager_v1_interface.name) == 0)
    manager = wl_registry_bind(registry, name, &wp_security_context_manager_v1_interface, 1);
}

static void global_remove(void *data, struct wl_registry *registry, uint32_t name) {
  (void)data;
  (void)registry;
  (void)name;
}

static const struct wl_registry_listener registry_listener = {
    .global = global_add,
    .global_remove = global_remove,
};

static int fail(const char *what) {
  fprintf(stderr, "wl-security-context: %s: %s\n", what, strerror(errno));
  return 1;
}

int main(int argc, char **argv) {
  if (argc < 5 || strcmp(argv[3], "--") != 0) {
    fprintf(stderr, "Aufruf: %s SOCKET APP-ID -- PROGRAMM [ARGUMENTE …]\n", argv[0]);
    return 2;
  }
  const char *path = argv[1];
  const char *app_id = argv[2];

  struct sockaddr_un addr = {.sun_family = AF_UNIX};
  if (strlen(path) >= sizeof(addr.sun_path)) {
    fprintf(stderr, "wl-security-context: Socket-Pfad zu lang: %s\n", path);
    return 1;
  }
  strcpy(addr.sun_path, path);

  struct wl_display *display = wl_display_connect(NULL);
  if (!display) {
    fprintf(stderr, "wl-security-context: keine Verbindung zum Wayland-Compositor (WAYLAND_DISPLAY?)\n");
    return 1;
  }
  struct wl_registry *registry = wl_display_get_registry(display);
  wl_registry_add_listener(registry, &registry_listener, NULL);
  if (wl_display_roundtrip(display) < 0)
    return fail("Wayland");
  if (!manager) {
    fprintf(stderr, "wl-security-context: Der Compositor kennt wp_security_context_v1 nicht; "
                    "starte nicht ohne Schutz.\n");
    return 1;
  }

  int listen_fd = socket(AF_UNIX, SOCK_STREAM | SOCK_CLOEXEC, 0);
  if (listen_fd < 0)
    return fail("socket");
  unlink(path); // Rest eines früheren Laufs
  if (bind(listen_fd, (struct sockaddr *)&addr, sizeof(addr)) < 0)
    return fail(path);
  if (listen(listen_fd, 64) < 0)
    return fail("listen");

  // close_fds[0] bekommt der Compositor, close_fds[1] erbt PROGRAMM (ohne CLOEXEC)
  int close_fds[2];
  if (pipe2(close_fds, O_CLOEXEC) < 0)
    return fail("pipe");

  struct wp_security_context_v1 *context =
      wp_security_context_manager_v1_create_listener(manager, listen_fd, close_fds[0]);
  wp_security_context_v1_set_sandbox_engine(context, "org.nixos.bubblewrap");
  wp_security_context_v1_set_app_id(context, app_id);
  char instance[32];
  snprintf(instance, sizeof(instance), "%ld", (long)getpid());
  wp_security_context_v1_set_instance_id(context, instance);
  wp_security_context_v1_commit(context);
  wp_security_context_v1_destroy(context);
  if (wl_display_roundtrip(display) < 0)
    return fail("Sicherheitskontext");
  wl_display_disconnect(display); // der Kontext bleibt bis zum Schließen von close_fds[1]

  close(listen_fd);
  close(close_fds[0]);
  int flags = fcntl(close_fds[1], F_GETFD);
  if (flags < 0 || fcntl(close_fds[1], F_SETFD, flags & ~FD_CLOEXEC) < 0)
    return fail("fcntl");

  execvp(argv[4], &argv[4]);
  return fail(argv[4]);
}
