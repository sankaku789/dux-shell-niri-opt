#!/usr/bin/env python3
"""Manual Niri startup benchmark (requires sway, niri, grim, magick, dbus-daemon).

Run with a QTBASE=1 build. Each invocation uses a fresh profile, not a cold
kernel page cache. Niri launch stands in for login; PAM is not exercised.
"""

import argparse
from contextlib import ExitStack
import json
import os
from pathlib import Path
import socket
import subprocess
import sys
from tempfile import TemporaryDirectory
import threading
import time


def wait_for(probe, timeout=10):
    deadline = time.monotonic() + timeout
    while time.monotonic() < deadline:
        if result := probe():
            return result
        time.sleep(0.02)
    raise TimeoutError("session startup timed out")


def stop(process):
    if process.poll() is None:
        process.terminate()
        try:
            process.wait(timeout=3)
        except subprocess.TimeoutExpired:
            process.kill()
            process.wait()


def has_wallpaper(frame):
    magic, size, depth, pixels = frame.split(b"\n", 3)
    width, height = map(int, size.split())
    if magic != b"P6" or depth != b"255" or len(pixels) != width * height * 3:
        raise ValueError("unexpected PPM format")
    for x in (width // 4, width * 3 // 4):
        i = ((height // 2) * width + x) * 3
        r, g, b = pixels[i:i + 3]
        if not (r > 170 and g < 75 and b > 120):
            return False
    return True


def has_bar(frame):
    _, size, _, pixels = frame.split(b"\n", 3)
    width, height = map(int, size.split())
    # A default horizontal bar changes a band near the top of the known wallpaper.
    return any(
        sum(1 for i in range(y * width * 3, (y + 1) * width * 3, 3)
            if pixels[i] < 170 or pixels[i + 1] >= 75 or pixels[i + 2] <= 120) > width // 20
        for y in range(max(1, height // 25))
    )


def make_dirs_writable(path):
    # The embedded shell tree is extracted read-only.
    for directory, _, _ in os.walk(path):
        os.chmod(directory, 0o700)


def run(args):
    with ExitStack() as stack:
        tmp = Path(stack.enter_context(TemporaryDirectory(prefix="dms-visual-")))
        stack.callback(make_dirs_writable, tmp)
        config, state, cache, runtime = (tmp / name for name in ("config", "state", "cache", "run"))
        for directory in (config / "dms", state / "dms", cache, runtime):
            directory.mkdir(mode=0o700, parents=True)
        wallpaper = tmp / "wallpaper.png"
        subprocess.run(["magick", "-size", "1920x1080", "xc:#d421ab", str(wallpaper)], check=True)
        (config / "dms/settings.json").write_text(json.dumps({"blurredWallpaperLayer": True, "showSeconds": True}))
        (state / "dms/session.json").write_text(json.dumps({"firstLaunchCompleted": True, "locale": "ja", "wallpaperPath": str(wallpaper)}))
        env = dict(os.environ, HOME=str(tmp), XDG_CONFIG_HOME=str(config), XDG_STATE_HOME=str(state),
                   XDG_CACHE_HOME=str(cache), XDG_DATA_HOME=str(tmp / "data"), XDG_RUNTIME_DIR=str(runtime),
                   WLR_BACKENDS="headless",
                   WLR_LIBINPUT_NO_DEVICES="1", WLR_RENDERER="gles2" if args.drm_device else "pixman",
                   QT_QPA_PLATFORM="wayland", LC_ALL="C.UTF-8")
        for key in ("DISPLAY", "WAYLAND_DISPLAY", "NIRI_SOCKET", "SWAYSOCK", "NOTIFY_SOCKET"):
            env.pop(key, None)
        if args.drm_device:
            env["WLR_RENDER_DRM_DEVICE"] = args.drm_device
            env.pop("LIBGL_ALWAYS_SOFTWARE", None)
        else:
            env["LIBGL_ALWAYS_SOFTWARE"] = "1"
        log = stack.enter_context(args.log.open("w"))

        def start(argv, command_env=env, stdout=log):
            process = subprocess.Popen(argv, env=command_env, stdout=stdout, stderr=log)
            stack.callback(stop, process)
            return process

        bus = start(["dbus-daemon", "--session", "--nofork", "--print-address=1"], stdout=subprocess.PIPE)
        env["DBUS_SESSION_BUS_ADDRESS"] = bus.stdout.readline().decode().strip()
        bus.stdout.close()
        if not env["DBUS_SESSION_BUS_ADDRESS"]:
            raise RuntimeError("session bus failed to start")
        start(["sway", "-c", "/dev/null"])
        env["WAYLAND_DISPLAY"] = wait_for(lambda: next((p.name for p in runtime.glob("wayland-*") if p.is_socket()), None))
        sway_socket = wait_for(lambda: next(runtime.glob("sway-ipc.*.sock"), None))
        subprocess.run(["swaymsg", "-s", str(sway_socket), "output", "HEADLESS-1", "resolution", "1920x1080"], env=env, check=True, stdout=log)
        niri_config = tmp / "niri.kdl"
        niri_config.write_text("hotkey-overlay {\n    skip-at-startup\n}\n")
        session_env = tmp / "session.json"
        write_env = 'import json,os,sys; f=sys.argv[1]; open(f+".tmp","w").write(json.dumps(dict(os.environ))); os.replace(f+".tmp",f)'
        origin = time.monotonic()
        start([args.niri, "-c", str(niri_config), "--", sys.executable, "-c", write_env, str(session_env)])
        wait_for(session_env.is_file)
        env = json.loads(session_env.read_text())
        env["XDG_CURRENT_DESKTOP"] = "niri"
        notify = stack.enter_context(socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM))
        notify.bind(str(runtime / "notify.sock"))
        notify.settimeout(10)
        env["NOTIFY_SOCKET"] = str(runtime / "notify.sock")
        command = [str(args.dms.resolve()), "run"]
        command += ["-c", str(args.shell.resolve())] if args.shell else ["--session"]
        ready = {}

        def receive_ready():
            try:
                while True:
                    message = notify.recv(4096).decode()
                    if "READY=1" in message.splitlines():
                        ready.update(ms=(time.monotonic() - origin) * 1000, message=message)
                        return
            except TimeoutError:
                pass

        listener = threading.Thread(target=receive_ready, daemon=True)
        listener.start()
        dms_start = time.monotonic()
        start(command, env)

        def capture():
            frame = subprocess.check_output(["grim", "-s", "0.25", "-t", "ppm", "-"], env=env, timeout=3)
            captured = time.monotonic()
            if not has_wallpaper(frame) or not has_bar(frame):
                return None
            layers = json.loads(subprocess.check_output([args.niri, "msg", "-j", "layers"], env=env, timeout=3))
            if any(layer.get("namespace") == "dms:bar" for layer in layers):
                return captured, frame
            return None

        captured, frame = wait_for(capture)
        args.capture.write_bytes(frame)
        listener.join(timeout=3)
        if not ready or "STATUS=" in ready["message"]:
            raise RuntimeError(f"no clean DMS readiness notification: {ready}")
        print(f"Niri launch → DMS start: {(dms_start - origin) * 1000:.1f} ms")
        print(f"Niri launch → READY=1: {ready['ms']:.1f} ms")
        print(f"Niri launch → bar and wallpaper captured: {(captured - origin) * 1000:.1f} ms")
        print(f"DMS start → bar and wallpaper captured: {(captured - dms_start) * 1000:.1f} ms")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dms", type=Path, default=Path("core/bin/dms"))
    parser.add_argument("--niri", default="niri")
    parser.add_argument("--shell", type=Path, help="use source QML instead of the embedded shell")
    parser.add_argument("--drm-device", help="use GLES2 with this render device instead of the software backend")
    parser.add_argument("--capture", type=Path, required=True, help="output PPM path")
    parser.add_argument("--log", type=Path, required=True, help="combined process log path")
    run(parser.parse_args())
