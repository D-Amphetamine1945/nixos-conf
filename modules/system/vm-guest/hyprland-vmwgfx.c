// Hyprland in VMware/VirtualBox (Grafiktreiber vmwgfx): GPU-Programme funktionieren wieder.
// Eingebunden in ../vm-guest.nix (nur in Hyprland geladen, per LD_PRELOAD).
//
// Fehler: Hyprland prüft jeden Grafikpuffer (dmabuf), den ein Programm schickt: Handle auf der
// Grafikkarte anlegen, gleich wieder freigeben (libdrm: drmCloseBufferHandle = GEM_CLOSE).
// vmwgfx legt dafür aber TTM-Surface-Handles an, keine GEM-Handles. GEM_CLOSE scheitert mit
// EINVAL, Hyprland hält den Puffer für unbrauchbar und wirft das Programm raus ("invalid
// arguments for wl_surface.attach", "Broken pipe"). Betroffen ist alles, was auf der GPU
// zeichnet: Ghostty, hyprpaper, Qt-Apps (AyuGram), Electron, mpv, Xwayland.
// https://github.com/hyprwm/aquamarine/issues/360
//
// Fix: drmCloseBufferHandle ersetzen. Scheitert GEM_CLOSE auf einem vmwgfx-Gerät, wird das
// Handle mit DRM_VMW_UNREF_SURFACE freigegeben. Sonst ändert sich nichts. Derselbe Fix als
// Hyprland-Patch: https://github.com/omacom/omarchy-pkgs/pull/1416. Als Bibliothek muss
// Hyprland nicht neu kompiliert werden und kommt weiter fertig aus dem Binary-Cache.
//
// Entfernen, sobald Hyprland den Fehler selbst behebt.
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <xf86drm.h>

#define SELF "libhyprland-vmwgfx.so"

#ifndef DRM_VMW_UNREF_SURFACE
#define DRM_VMW_UNREF_SURFACE 10 // vmwgfx_drm.h
#endif

struct vmw_surface_arg { // struct drm_vmw_surface_arg
	int32_t sid;
	uint32_t handle_type;
};

static int (*real_close)(int fd, uint32_t handle);

static int is_vmwgfx(int fd) {
	drmVersionPtr v = drmGetVersion(fd);
	if (!v)
		return 0;
	int ret = v->name && v->name_len == 6 && memcmp(v->name, "vmwgfx", 6) == 0;
	drmFreeVersion(v);
	return ret;
}

static int gem_close(int fd, uint32_t handle) {
	if (real_close)
		return real_close(fd, handle);
	struct drm_gem_close args = {.handle = handle}; // so macht es libdrm selbst
	return drmIoctl(fd, DRM_IOCTL_GEM_CLOSE, &args);
}

int drmCloseBufferHandle(int fd, uint32_t handle) {
	int ret = gem_close(fd, handle);
	if (ret == 0)
		return 0;

	int err = errno;
	if (is_vmwgfx(fd)) {
		struct vmw_surface_arg arg = {.sid = (int32_t)handle, .handle_type = 0};
		if (drmCommandWrite(fd, DRM_VMW_UNREF_SURFACE, &arg, sizeof(arg)) == 0)
			return 0;
	}
	errno = err;
	return ret;
}

// Läuft dieser Prozess das eigentliche Hyprland? nixpkgs benennt es in .Hyprland-wrapped um;
// bin/Hyprland ist dann nur ein Starter (setzt PATH und startet .Hyprland-wrapped).
static int is_hyprland(void) {
	char exe[4096];
	ssize_t n = readlink("/proc/self/exe", exe, sizeof(exe) - 32);
	if (n <= 0)
		return 0;
	exe[n] = '\0';
	char *slash = strrchr(exe, '/');
	if (!slash)
		return 0;
	if (strcmp(slash + 1, ".Hyprland-wrapped") == 0)
		return 1;
	if (strcmp(slash + 1, "Hyprland") != 0)
		return 0;
	strcpy(slash + 1, ".Hyprland-wrapped"); // daneben? Dann ist das hier der Starter
	return access(exe, F_OK) != 0;
}

// Nur Hyprland selbst soll die Bibliothek laden, nicht die Programme, die es startet: dort den
// eigenen Eintrag aus LD_PRELOAD nehmen, andere Einträge bleiben. In den Starter-Skripten davor
// bleibt er stehen, sonst käme er bei Hyprland nie an.
static void drop_self_from_ld_preload(void) {
	const char *old = getenv("LD_PRELOAD");
	if (!old)
		return;
	char *rest = malloc(strlen(old) + 1);
	if (!rest)
		return;
	rest[0] = '\0';

	for (const char *p = old + strspn(old, ": "); *p; p += strspn(p, ": ")) {
		size_t n = strcspn(p, ": ");
		const char *base = memrchr(p, '/', n);
		base = base ? base + 1 : p;
		size_t blen = n - (size_t)(base - p);
		if (!(blen == strlen(SELF) && memcmp(base, SELF, blen) == 0)) {
			if (rest[0])
				strcat(rest, ":");
			strncat(rest, p, n);
		}
		p += n;
	}

	if (rest[0])
		setenv("LD_PRELOAD", rest, 1);
	else
		unsetenv("LD_PRELOAD");
	free(rest);
}

__attribute__((constructor)) static void init(void) {
	real_close = (int (*)(int, uint32_t))dlsym(RTLD_NEXT, "drmCloseBufferHandle");
	if (is_hyprland())
		drop_self_from_ld_preload();
}
