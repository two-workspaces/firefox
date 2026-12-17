FROM linuxserver/firefox:1162.0.1build1-1xtradeb1.2404.1-ls145

# Firefox runs on Xwayland instead of as a Wayland client. The Selkies 2.3.0 compositor doesn't keep a
# Wayland client's popups on the screen (selkies-project/selkies#721): a context menu near the right
# edge opened off-screen. An X11 Firefox places its own menus. Ubuntu's /usr/bin/firefox exports
# MOZ_ENABLE_WAYLAND=1 in every Wayland session; it now keeps a MOZ_ENABLE_WAYLAND the service sets
# and defaults to 0, so MOZ_ENABLE_WAYLAND=1 switches back. The build fails if the base drops the line.
RUN grep -q '^    export MOZ_ENABLE_WAYLAND=1$' /usr/bin/firefox \
 && sed -i 's/^    export MOZ_ENABLE_WAYLAND=1$/    export MOZ_ENABLE_WAYLAND="${MOZ_ENABLE_WAYLAND:-0}"/' /usr/bin/firefox \
 && grep -q 'MOZ_ENABLE_WAYLAND:-0' /usr/bin/firefox

# MAX_RES capped the Xvfb screen on older X11 bases; this Wayland base ignores it.
# 15-small-plan-resolution locks the desktop at 1920x1080 instead: on every plan, since
# Railway's 61 MiB /dev/shm can't hold a 4K screen's buffers (black page, 2 GB too).
ENV MAX_RES=3840x2160 RESOLUTION_LOCK_BELOW_MIB=always

# Everything starting at once can get Firefox OOM-killed during boot on a 1 GB plan, leaving an
# empty desktop while Railway says SUCCESS and /healthcheck says 200. A second start fits, so
# let the base image's watchdog bring it back.
ENV RESTART_APP=true

# The Selkies 2.3 base (ls143+) has no nginx: Selkies serves the desktop itself, asking for
# CUSTOM_USER / PASSWORD (basic auth) on everything but its own GET /api/health, the template's
# healthcheck path. It listens on loopback :3002 here, behind railway-proxy on Railway's port, which
# relays it untouched and keeps answering the old /healthcheck path that services deployed from
# this repo still probe after an update.
ENV CUSTOM_PORT=3002 SELKIES_ADDR=127.0.0.1
COPY root/ /
RUN chmod +x /railway-gate.sh /custom-cont-init.d/10-clear-lock /custom-cont-init.d/15-small-plan-resolution /custom-services.d/drop-file-cache /custom-services.d/railway-proxy /usr/local/bin/drop-file-cache /usr/local/bin/railway-gate-server /usr/local/bin/railway-proxy

# Free plan (0.5 GB): serve a "needs 1 GB" page instead of starting the desktop (see railway-gate.sh).
ENTRYPOINT ["/railway-gate.sh"]
