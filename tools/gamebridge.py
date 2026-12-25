#!/usr/bin/env python3
"""Types test chat lines into a running WoW client and captures its window.

A development aid for in-game checks on KDE Plasma under Wayland, for a
session the player starts and watches. It needs no install beyond Python 3
with python3-dbus and gi, libX11, Spectacle, wl-clipboard and luac-5.1.

  gamebridge.py start          open a session (KDE asks the player to Allow)
  gamebridge.py send LINE      type one filtered line, print its capture path
  gamebridge.py stop           close the session and write a transcript
  gamebridge.py status         print the session's state
  gamebridge.py check LINE     run only the line filter

Keys come from the desktop's RemoteDesktop portal, keyboard device only,
and only Return, Control and v are ever pressed; there is no pointer. A
watch on the game's Xwayland display ends the session at once on any other
key, a pointer move or button over the game window, or when the game
loses the keyboard.

Environment:
  GAMEBRIDGE_STATE  folder of the session's socket and status (default:
                    gamebridge under XDG_RUNTIME_DIR)
  GAMEBRIDGE_OUT    folder of captures and transcripts (default: out
                    beside the session's socket)
  KK_LUAC           the Lua 5.1 compiler (default: luac-5.1)
"""
import ctypes
import ctypes.util
import json
import os
import re
import socket
import subprocess
import sys
import threading
import time

MAX_LINE = 250
SETTLE_SECONDS = 3.0
SETTLE_LIMIT = 30.0
ALLOW_LIMIT = 120.0
IDLE_LIMIT = 120.0
TOTAL_LIMIT = 600.0
POLL_SECONDS = 0.010
OWN_PRESS_GRACE = 0.150
KEY_GAP = 0.080
CAPTURE_WAIT = 0.4
RELOAD_WAIT = 15.0
GAME_TITLE = "World of Warcraft"
GAME_PROCESS = "Wow.exe"

# persist_mode 0: the portal asks the player to Allow at every session and
# remembers nothing, so no saved permission can start a session; 2 would
# keep a restore token.
PERSIST_MODE = 0
KEYBOARD_DEVICE = 1

KEYSYM_RETURN = 0xFF0D
KEYSYM_CONTROL_L = 0xFFE3
KEYSYM_V = 0x76

FIRST_WORDS = ("/run", "/script", "/dump", "/kk", "/reload")

# Identifiers (and so any word of the line) containing one of these are
# refused, matched case-insensitively. Strict on purpose: a refused harmless
# line costs a rewrite, a typed harmful one costs the account. Three groups:
# the reset/default and speak-or-act calls; the indirection that would build
# a name the first group refuses; and protected calls. Every typed line runs
# untrusted, so any protected call opens the client's blocked-action popup;
# the last group holds only those seen or likely in test lines, and no list
# can hold them all.
DENIED_WORDS = (
    "reset", "default", "consoleexec", "binding",
    "chat", "editbox", "slashcmd", "bnsend", "mail", "trade",
    "item", "container", "merchant", "repair", "guild", "group", "invite",
    "logout", "quit", "delete", "destroy", "abandon", "leave",
    "kick", "disband", "castspell", "useaction", "runmacro",
    "doemote", "randomroll", "repopme",
    "getfenv", "setfenv", "loadstring", "runscript", "securecall",
    "rawget", "rawset", "getmetatable", "setmetatable",
    "getglobal", "getclickframe",
    "copytoclipboard", "targetunit", "assistunit", "focusunit",
    "startattack", "petattack", "jumporascendstart",
)
# Words too short to refuse as a part of a longer name.
DENIED_EXACT = ("_g", "_env", "load", "dofile", "require")
ALLOWED_WORDS = ("getcvardefault",)
WORD_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")


def filter_line(line):
    """Returns None when the line may be typed, else the reason it may not."""
    if not isinstance(line, str):
        return "the line is not text"
    if line == "":
        return "the line is empty"
    # The chat box cuts at 255 bytes, so bytes are counted, not characters.
    if len(line.encode("utf-8")) > MAX_LINE:
        return "the line is longer than %d bytes" % MAX_LINE
    if any(ord(c) < 32 or ord(c) == 127 for c in line):
        return "the line holds a control character or a line break"
    if line != line.strip():
        return "the line starts or ends with a space"
    words = line.split()
    first = words[0].lower()
    if first == "/console":
        if len(words) < 2 or words[1].lower() != "scripterrors":
            return "only /console scriptErrors is allowed"
        if len(words) > 3 or (len(words) == 3 and words[2] not in ("0", "1")):
            return "/console scriptErrors takes only 0 or 1"
        return None
    if first not in FIRST_WORDS:
        return "the first word must be one of %s or /console scriptErrors" % (
            ", ".join(FIRST_WORDS))
    if "\\" in line:
        return "a backslash can spell a name the filter cannot see"
    for word in WORD_RE.findall(line):
        low = word.lower()
        if low in ALLOWED_WORDS:
            continue
        if low in DENIED_EXACT or any(d in low for d in DENIED_WORDS):
            return "the line uses %r, which the filter refuses" % word
    body = line[len(words[0]):].strip()
    if first in ("/run", "/script"):
        code = body
    elif first == "/dump":
        code = "return " + body
    else:
        return None
    if body == "":
        return "the line has no body"
    return compile_error(code)


def compile_error(code):
    luac = os.environ.get("KK_LUAC") or "luac-5.1"
    try:
        done = subprocess.run([luac, "-p", "-"], input=code.encode(),
                              capture_output=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired) as err:
        return "%s could not check the line: %s" % (luac, err)
    if done.returncode != 0:
        return "%s -p refuses it: %s" % (luac, done.stderr.decode(
            errors="replace").strip())
    return None


def judge(prev, cur, own_keycodes):
    """The reason to end the session given two readings, or None.

    A reading is (keymap bits as a 32-byte string, pointer x, pointer y,
    button bits, focus window). own_keycodes are the keys the bridge itself
    holds or released within the grace period."""
    if not cur[4]:
        return "the game lost the keyboard"
    for index in range(32):
        diff = prev[0][index] ^ cur[0][index]
        for bit in range(8):
            if diff >> bit & 1 and index * 8 + bit not in own_keycodes:
                return "key %d changed state" % (index * 8 + bit)
    if prev[1:3] != cur[1:3]:
        return "the pointer moved"
    if prev[3] != cur[3]:
        return "a pointer button changed state"
    return None


def find_game_process(proc="/proc"):
    """(pid, environ dict) of the running Wow.exe, or None. Wine sets the
    command line to a Windows path, so the executable is its last part."""
    try:
        pids = [p for p in os.listdir(proc) if p.isdigit()]
    except OSError:
        return None
    for pid in sorted(pids, key=int):
        try:
            with open(os.path.join(proc, pid, "cmdline"), "rb") as f:
                argv = f.read().split(b"\0")
            exe = re.split(r"[\\/]", argv[0].decode(errors="replace"))[-1]
            if exe.lower() != GAME_PROCESS.lower():
                continue
            with open(os.path.join(proc, pid, "environ"), "rb") as f:
                env = dict(
                    e.decode(errors="replace").split("=", 1)
                    for e in f.read().split(b"\0") if b"=" in e)
            return int(pid), env
        except OSError:
            continue
    return None


def desktop_env(game_env):
    """The environment of the real desktop, never the shell's own display:
    a shell may run on a private one."""
    uid = os.getuid()
    run = os.environ.get("XDG_RUNTIME_DIR") or "/run/user/%d" % uid
    env = dict(os.environ)
    env["XDG_RUNTIME_DIR"] = run
    env["DBUS_SESSION_BUS_ADDRESS"] = "unix:path=%s/bus" % run
    sockets = sorted(n for n in os.listdir(run)
                     if re.fullmatch(r"wayland-\d+", n))
    if sockets:
        env["WAYLAND_DISPLAY"] = sockets[0]
    env.pop("XAUTHORITY", None)
    if game_env.get("DISPLAY"):
        env["DISPLAY"] = game_env["DISPLAY"]
    else:
        env.pop("DISPLAY", None)
    # A game in a sandbox names a cookie file that only exists inside it;
    # the host's Xwayland was started with its own.
    auth = game_env.get("XAUTHORITY")
    if not (auth and os.path.exists(auth)) and env.get("DISPLAY"):
        auth = find_xwayland_auth(env["DISPLAY"])
    if auth and os.path.exists(auth):
        env["XAUTHORITY"] = auth
    return env


def find_xwayland_auth(display, proc="/proc"):
    """The -auth file of the Xwayland server that serves the display."""
    try:
        pids = [p for p in os.listdir(proc) if p.isdigit()]
    except OSError:
        return None
    for pid in pids:
        try:
            with open(os.path.join(proc, pid, "cmdline"), "rb") as f:
                argv = [a.decode(errors="replace")
                        for a in f.read().split(b"\0")]
        except OSError:
            continue
        if (argv and os.path.basename(argv[0]) == "Xwayland"
                and display in argv and "-auth" in argv[:-1]):
            return argv[argv.index("-auth") + 1]
    return None


_HANDLER_TYPE = ctypes.CFUNCTYPE(
    ctypes.c_int, ctypes.c_void_p, ctypes.c_void_p)
_ERROR_HANDLER = None


class X11:
    """A few Xlib calls through ctypes on one display connection."""

    def __init__(self, display, xauthority=None):
        if xauthority:
            os.environ["XAUTHORITY"] = xauthority
        name = ctypes.util.find_library("X11") or "libX11.so.6"
        self.lib = lib = ctypes.CDLL(name)
        # Xlib's default handler exits the process on a window that closed
        # mid-call; a failed call is enough here.
        global _ERROR_HANDLER
        _ERROR_HANDLER = _HANDLER_TYPE(lambda dpy, event: 0)
        lib.XSetErrorHandler(_ERROR_HANDLER)
        lib.XOpenDisplay.restype = ctypes.c_void_p
        lib.XOpenDisplay.argtypes = [ctypes.c_char_p]
        lib.XDefaultRootWindow.restype = ctypes.c_ulong
        lib.XDefaultRootWindow.argtypes = [ctypes.c_void_p]
        lib.XQueryTree.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_ulong),
            ctypes.POINTER(ctypes.c_ulong),
            ctypes.POINTER(ctypes.POINTER(ctypes.c_ulong)),
            ctypes.POINTER(ctypes.c_uint)]
        lib.XFetchName.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong,
            ctypes.POINTER(ctypes.c_char_p)]
        lib.XFree.argtypes = [ctypes.c_void_p]
        lib.XGetInputFocus.argtypes = [
            ctypes.c_void_p, ctypes.POINTER(ctypes.c_ulong),
            ctypes.POINTER(ctypes.c_int)]
        lib.XQueryKeymap.argtypes = [ctypes.c_void_p, ctypes.c_char_p]
        lib.XQueryPointer.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong, ctypes.POINTER(ctypes.c_ulong),
            ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_int),
            ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_int),
            ctypes.POINTER(ctypes.c_int), ctypes.POINTER(ctypes.c_uint)]
        lib.XKeysymToKeycode.restype = ctypes.c_ubyte
        lib.XKeysymToKeycode.argtypes = [ctypes.c_void_p, ctypes.c_ulong]
        lib.XInternAtom.restype = ctypes.c_ulong
        lib.XInternAtom.argtypes = [
            ctypes.c_void_p, ctypes.c_char_p, ctypes.c_int]
        lib.XGetWindowProperty.argtypes = [
            ctypes.c_void_p, ctypes.c_ulong, ctypes.c_ulong, ctypes.c_long,
            ctypes.c_long, ctypes.c_int, ctypes.c_ulong,
            ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_int),
            ctypes.POINTER(ctypes.c_ulong), ctypes.POINTER(ctypes.c_ulong),
            ctypes.POINTER(ctypes.POINTER(ctypes.c_ubyte))]
        self.dpy = lib.XOpenDisplay(display.encode())
        if not self.dpy:
            raise RuntimeError("cannot open the game's display %s" % display)
        self.root = lib.XDefaultRootWindow(self.dpy)
        self.net_wm_name = lib.XInternAtom(self.dpy, b"_NET_WM_NAME", 0)
        self.utf8 = lib.XInternAtom(self.dpy, b"UTF8_STRING", 0)

    def tree(self, window):
        root, parent = ctypes.c_ulong(), ctypes.c_ulong()
        kids = ctypes.POINTER(ctypes.c_ulong)()
        n = ctypes.c_uint()
        if not self.lib.XQueryTree(self.dpy, window, ctypes.byref(root),
                                   ctypes.byref(parent), ctypes.byref(kids),
                                   ctypes.byref(n)):
            return 0, []
        children = [kids[i] for i in range(n.value)]
        if kids:
            self.lib.XFree(kids)
        return parent.value, children

    def title(self, window):
        name = ctypes.c_char_p()
        if self.lib.XFetchName(self.dpy, window, ctypes.byref(name)) and name:
            text = name.value.decode(errors="replace")
            self.lib.XFree(name)
            return text
        actual, fmt = ctypes.c_ulong(), ctypes.c_int()
        count, after = ctypes.c_ulong(), ctypes.c_ulong()
        data = ctypes.POINTER(ctypes.c_ubyte)()
        status = self.lib.XGetWindowProperty(
            self.dpy, window, self.net_wm_name, 0, 256, 0, self.utf8,
            ctypes.byref(actual), ctypes.byref(fmt), ctypes.byref(count),
            ctypes.byref(after), ctypes.byref(data))
        if status == 0 and data:
            text = bytes(data[:count.value]).decode(errors="replace")
            self.lib.XFree(data)
            return text
        return ""

    def game_windows(self):
        """Every window in the tree whose title is the game's."""
        found, stack = [], [self.root]
        while stack:
            _, kids = self.tree(stack.pop())
            for kid in kids:
                if self.title(kid) == GAME_TITLE:
                    found.append(kid)
                stack.append(kid)
        return found

    def holds_focus(self, games):
        """True when the keyboard focus is a game window or inside one."""
        focus, revert = ctypes.c_ulong(), ctypes.c_int()
        self.lib.XGetInputFocus(self.dpy, ctypes.byref(focus),
                                ctypes.byref(revert))
        window = focus.value
        while window > 1:
            if window in games:
                return True
            window = self.tree(window)[0]
        return False

    def keycode(self, keysym):
        return self.lib.XKeysymToKeycode(self.dpy, keysym)

    def reading(self, games):
        keys = ctypes.create_string_buffer(32)
        self.lib.XQueryKeymap(self.dpy, keys)
        root, child = ctypes.c_ulong(), ctypes.c_ulong()
        rx, ry, wx, wy = (ctypes.c_int() for _ in range(4))
        mask = ctypes.c_uint()
        self.lib.XQueryPointer(
            self.dpy, self.root, ctypes.byref(root), ctypes.byref(child),
            ctypes.byref(rx), ctypes.byref(ry), ctypes.byref(wx),
            ctypes.byref(wy), ctypes.byref(mask))
        return (keys.raw, rx.value, ry.value, mask.value & 0x1F00,
                self.holds_focus(games))


class Session:
    """The live session: portal, watch, clipboard, captures, transcript."""

    def __init__(self, state, out, game_env):
        self.state_dir = state
        self.out = out
        self.game_env = game_env
        self.started = time.time()
        self.last_use = time.monotonic()
        self.begun = time.monotonic()
        self.ended = threading.Event()
        self.reason = None
        self.lock = threading.Lock()
        self.entries = []
        self.saved_clip = None
        self.clip_touched = False
        self.portal = None
        self.session_path = None
        self.own = {}
        self.settling = True
        self.input_seen = threading.Event()
        self.captures = 0

    # --- end of session -------------------------------------------------
    def end(self, reason):
        with self.lock:
            if self.ended.is_set():
                return
            self.reason = reason
            self.ended.set()

    def status(self, state, extra=None):
        data = {"state": state, "reason": self.reason, "time": time.time(),
                "pid": os.getpid()}
        data.update(extra or {})
        path = os.path.join(self.state_dir, "status.json")
        with open(path + ".tmp", "w") as f:
            json.dump(data, f)
        os.replace(path + ".tmp", path)

    # --- own key bookkeeping -------------------------------------------
    def own_keycodes(self):
        now = time.monotonic()
        with self.lock:
            return {kc for kc, until in self.own.items() if until > now}

    def press(self, keysym, keycode, down):
        """Presses one key, refusing any key but the three allowed."""
        assert down
        if keysym not in (KEYSYM_RETURN, KEYSYM_CONTROL_L, KEYSYM_V):
            raise RuntimeError("refusing to press keysym %#x" % keysym)
        if self.ended.is_set():
            raise SessionEnded(self.reason)
        with self.lock:
            self.own[keycode] = float("inf")
        self.portal.NotifyKeyboardKeysym(self.session_path, {}, keysym, 1)

    def release(self, keysym):
        """Releases a key even after the session ended, so none stays down."""
        if keysym in (KEYSYM_RETURN, KEYSYM_CONTROL_L, KEYSYM_V):
            self.portal.NotifyKeyboardKeysym(self.session_path, {}, keysym, 0)

    def tap(self, keysym, keycode, on_down=None):
        self.press(keysym, keycode, True)
        if on_down:
            on_down()
        try:
            self.pause(KEY_GAP)
        finally:
            self.release(keysym)
            with self.lock:
                self.own[keycode] = time.monotonic() + OWN_PRESS_GRACE

    def pause(self, seconds):
        if self.ended.wait(seconds):
            raise SessionEnded(self.reason)


class SessionEnded(Exception):
    pass


def clip_read():
    done = subprocess.run(["wl-paste", "--no-newline", "--type", "text"],
                          capture_output=True, timeout=5)
    if done.returncode != 0:
        return None
    return done.stdout.decode(errors="replace")


def clip_write(text):
    if text is None:
        subprocess.run(["wl-copy", "--clear"], timeout=5, check=True)
    else:
        subprocess.run(["wl-copy"], input=text.encode(), timeout=5,
                       check=True)


class Daemon:
    def __init__(self, state, out):
        self.state = state
        self.out = out

    def run(self):
        found = find_game_process()
        if not found:
            sys.exit("%s is not running" % GAME_PROCESS)
        _, game_env = found
        env = desktop_env(game_env)
        os.environ.update(env)
        s = self.session = Session(self.state, self.out, game_env)
        x_main = X11(env["DISPLAY"], env.get("XAUTHORITY"))
        s.games = set(x_main.game_windows())
        if not s.games:
            sys.exit("no window titled %r on %s" % (GAME_TITLE, env["DISPLAY"]))
        s.x = x_main
        s.keycodes = {KEYSYM_RETURN: x_main.keycode(KEYSYM_RETURN),
                      KEYSYM_CONTROL_L: x_main.keycode(KEYSYM_CONTROL_L),
                      KEYSYM_V: x_main.keycode(KEYSYM_V)}
        try:
            self.clip_save()
            self.open_portal()
            self.start_watch(env)
            self.raise_game()
            self.settle()
            self.serve(self.capture("start"))
        except SessionEnded:
            pass
        except Exception as err:
            s.end("error: %r" % err)
        finally:
            self.finish()

    # --- clipboard -------------------------------------------------------
    def clip_save(self):
        s = self.session
        try:
            s.saved_clip = clip_read()
        except (OSError, subprocess.TimeoutExpired):
            s.saved_clip = None

    # --- portal ----------------------------------------------------------
    def open_portal(self):
        import dbus
        import dbus.mainloop.glib
        from gi.repository import GLib
        dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
        dbus.mainloop.glib.threads_init()
        s = self.session
        self.dbus = dbus
        self.loop = GLib.MainLoop()
        threading.Thread(target=self.loop.run, daemon=True).start()
        self.bus = dbus.SessionBus()
        obj = self.bus.get_object("org.freedesktop.portal.Desktop",
                                  "/org/freedesktop/portal/desktop")
        s.portal = dbus.Interface(obj, "org.freedesktop.portal.RemoteDesktop")
        s.status("allow-pending")
        created = self.request(
            lambda opts: s.portal.CreateSession(opts),
            {"session_handle_token": "kkbridge%d" % os.getpid()}, 30)
        s.session_path = str(created["session_handle"])
        self.request(
            lambda opts: s.portal.SelectDevices(s.session_path, opts),
            {"types": dbus.UInt32(KEYBOARD_DEVICE),
             "persist_mode": dbus.UInt32(PERSIST_MODE)}, 30)
        started = self.request(
            lambda opts: s.portal.Start(s.session_path, "", opts), {},
            ALLOW_LIMIT)
        if not int(started.get("devices", 0)) & KEYBOARD_DEVICE:
            raise RuntimeError("the portal gave no keyboard")

    def request(self, call, options, limit):
        dbus = self.dbus
        token = "kk%d_%d" % (os.getpid(), int(time.time() * 1000) % 10**9)
        sender = self.bus.get_unique_name()[1:].replace(".", "_")
        path = "/org/freedesktop/portal/desktop/request/%s/%s" % (
            sender, token)
        done, answer = threading.Event(), {}

        def on_response(code, results):
            answer["code"], answer["results"] = int(code), results
            done.set()

        match = self.bus.add_signal_receiver(
            on_response, "Response", "org.freedesktop.portal.Request",
            path=path)
        try:
            opts = {"handle_token": token}
            opts.update(options)
            call(dbus.Dictionary(opts, signature="sv"))
            if not done.wait(limit):
                raise RuntimeError("the portal gave no answer in %d s" % limit)
        finally:
            match.remove()
        if answer["code"] != 0:
            raise RuntimeError("the portal refused (response %d)" %
                               answer["code"])
        return answer["results"]

    def raise_game(self):
        """Brings the game forward with a one-shot KWin script."""
        s = self.session
        script = os.path.join(self.state, "raise.js")
        with open(script, "w") as f:
            f.write('for (const w of workspace.windowList()) {\n'
                    '  if (w.caption === "%s") { workspace.activeWindow = w; }'
                    '\n}\n' % GAME_TITLE)
        name = "gamebridge%d" % os.getpid()
        kwin = self.bus.get_object("org.kde.KWin", "/Scripting")
        iface = self.dbus.Interface(kwin, "org.kde.kwin.Scripting")
        # KWin has two loadScript overloads; dbus-python needs the one it
        # is to call named by signature.
        number = int(iface.loadScript(script, name, signature="ss"))
        try:
            obj = self.bus.get_object("org.kde.KWin",
                                      "/Scripting/Script%d" % number)
            self.dbus.Interface(obj, "org.kde.kwin.Script").run()
            time.sleep(0.5)
        finally:
            iface.unloadScript(name)
            os.unlink(script)

    # --- stop watch ------------------------------------------------------
    def start_watch(self, env):
        s = self.session
        self.watch_x = X11(env["DISPLAY"], env.get("XAUTHORITY"))
        # The reading before any move, so that nothing the player already
        # holds or the pointer's place counts as a change.
        self.prev = self.watch_x.reading(s.games)
        threading.Thread(target=self.watch, daemon=True).start()

    def watch(self):
        s = self.session
        prev = self.prev
        while not s.ended.is_set():
            time.sleep(POLL_SECONDS)
            cur = self.watch_x.reading(s.games)
            reason = judge(prev, cur, s.own_keycodes())
            if reason:
                if s.settling:
                    if "game lost" not in reason:
                        s.input_seen.set()
                else:
                    s.end(reason)
                    return
            prev = cur
            now = time.monotonic()
            if now - s.last_use > IDLE_LIMIT:
                s.end("2 minutes with no line")
            elif now - s.begun > TOTAL_LIMIT:
                s.end("10 minutes in all")

    def settle(self):
        """Waits until nothing from the player for SETTLE_SECONDS, then
        arms the watch. Input in this stretch restarts the wait."""
        s = self.session
        s.status("hands-off")
        began = quiet = time.monotonic()
        while True:
            if time.monotonic() - began > SETTLE_LIMIT:
                s.end("the player's input did not stop in %d s" % SETTLE_LIMIT)
                raise SessionEnded(s.reason)
            if s.input_seen.is_set():
                s.input_seen.clear()
                quiet = time.monotonic()
            if time.monotonic() - quiet >= SETTLE_SECONDS:
                break
            time.sleep(0.05)
        if not s.x.holds_focus(s.games):
            s.end("the game did not take the keyboard")
            raise SessionEnded(s.reason)
        s.settling = False
        s.last_use = time.monotonic()

    # --- lines -----------------------------------------------------------
    def capture(self, label):
        s = self.session
        os.makedirs(s.out, exist_ok=True)
        s.captures += 1
        path = os.path.abspath(os.path.join(
            s.out, "%s-%02d-%s.png" % (
                time.strftime("%H%M%S", time.localtime(s.started)),
                s.captures, label)))
        subprocess.run(["spectacle", "-b", "-n", "-a", "-e", "-o", path],
                       check=True, timeout=30)
        return path

    def send(self, line):
        s = self.session
        refusal = filter_line(line)
        if refusal:
            return {"ok": False, "error": "refused: " + refusal}
        if s.ended.is_set():
            return {"ok": False, "error": "session ended: %s" % s.reason}
        if not s.x.holds_focus(s.games):
            s.end("the game lost the keyboard")
            return {"ok": False, "error": "session ended: %s" % s.reason}
        s.last_use = time.monotonic()
        s.clip_touched = True
        # A line that did not reach the clipboard would paste whatever the
        # clipboard held before, so nothing is pressed unless it reads back.
        try:
            clip_write(line)
            on_clipboard = clip_read()
        except (OSError, subprocess.TimeoutExpired,
                subprocess.CalledProcessError):
            on_clipboard = None
        if on_clipboard != line:
            s.end("the line did not reach the clipboard")
            return {"ok": False, "error": "session ended: %s" % s.reason}
        kc = s.keycodes
        entry = {"line": line, "time": time.time(), "capture": None}
        s.entries.append(entry)
        try:
            s.tap(KEYSYM_RETURN, kc[KEYSYM_RETURN])
            s.pause(KEY_GAP)
            s.press(KEYSYM_CONTROL_L, kc[KEYSYM_CONTROL_L], True)
            try:
                s.pause(KEY_GAP)
                s.tap(KEYSYM_V, kc[KEYSYM_V])
                s.pause(KEY_GAP)
            finally:
                s.release(KEYSYM_CONTROL_L)
                with s.lock:
                    s.own[kc[KEYSYM_CONTROL_L]] = (
                        time.monotonic() + OWN_PRESS_GRACE)
            s.pause(KEY_GAP)
            # The chat box sends the line when this key goes down, so the
            # line counts as typed from then on, not from the release.
            s.tap(KEYSYM_RETURN, kc[KEYSYM_RETURN],
                  lambda: entry.update(typed=True))
            wait = RELOAD_WAIT if line.split()[0].lower() == "/reload" \
                else CAPTURE_WAIT
            s.pause(wait)
            path = self.capture("line")
        except SessionEnded:
            entry["stopped"] = s.reason
            return {"ok": False, "error": "session ended: %s%s" % (
                s.reason, "; the line was typed" if entry.get("typed")
                else "")}
        except Exception as err:
            s.end("error: %r" % err)
            entry["stopped"] = s.reason
            return {"ok": False, "error": "session ended: %s%s" % (
                s.reason, "; the line was typed" if entry.get("typed")
                else "; the line may have been typed")}
        entry["capture"] = path
        reply = {"ok": True, "capture": path}
        s.last_use = time.monotonic()
        return reply

    # --- socket ----------------------------------------------------------
    def serve(self, first_capture):
        s = self.session
        path = os.path.join(self.state, "sock")
        if os.path.exists(path):
            os.unlink(path)
        srv = socket.socket(socket.AF_UNIX)
        srv.bind(path)
        os.chmod(path, 0o600)
        srv.listen(1)
        srv.settimeout(0.1)
        s.status("ready", {"capture": first_capture})
        while not s.ended.is_set():
            try:
                conn, _ = srv.accept()
            except socket.timeout:
                continue
            with conn:
                conn.settimeout(5)
                try:
                    request = json.loads(conn.makefile().readline())
                except (ValueError, OSError):
                    continue
                conn.settimeout(None)
                if request.get("cmd") == "send":
                    reply = self.send(request.get("line"))
                elif request.get("cmd") == "stop":
                    s.end("stopped by request")
                    reply = {"ok": True}
                else:
                    reply = {"ok": False, "error": "unknown command"}
                try:
                    conn.sendall((json.dumps(reply) + "\n").encode())
                except OSError:
                    pass
        srv.close()

    def finish(self):
        s = self.session
        if not s.ended.is_set():
            s.end("the session ended")
        try:
            if s.portal and s.session_path:
                self.dbus.Interface(
                    self.bus.get_object("org.freedesktop.portal.Desktop",
                                        s.session_path),
                    "org.freedesktop.portal.Session").Close()
        except Exception:
            pass
        try:
            if s.clip_touched:
                clip_write(s.saved_clip)
        except (OSError, subprocess.SubprocessError):
            pass
        transcript = os.path.join(s.out, "transcript-%s.json" % time.strftime(
            "%H%M%S", time.localtime(s.started)))
        try:
            os.makedirs(s.out, exist_ok=True)
            with open(transcript, "w") as f:
                json.dump({"started": s.started, "ended": time.time(),
                           "stop_reason": s.reason, "lines": s.entries},
                          f, indent=2)
        except OSError:
            transcript = None
        s.status("ended", {"transcript": transcript})
        try:
            os.unlink(os.path.join(self.state, "sock"))
        except OSError:
            pass


# --- client ---------------------------------------------------------------
def state_dir():
    # Never a shared folder such as /tmp: another user could plant the
    # socket or the status file there. The login session's runtime
    # folder is private to the user.
    path = os.environ.get("GAMEBRIDGE_STATE") or os.path.join(
        os.environ.get("XDG_RUNTIME_DIR") or "/run/user/%d" % os.getuid(),
        "gamebridge")
    os.makedirs(path, mode=0o700, exist_ok=True)
    if os.stat(path).st_uid != os.getuid():
        raise SystemExit("gamebridge: %s belongs to another user" % path)
    return path


def out_dir():
    # Outside any working copy: captures show the live game.
    return os.path.abspath(os.environ.get("GAMEBRIDGE_OUT") or
                           os.path.join(state_dir(), "out"))


def read_status(state):
    try:
        with open(os.path.join(state, "status.json")) as f:
            return json.load(f)
    except (OSError, ValueError):
        return None


def talk(state, request):
    path = os.path.join(state, "sock")
    conn = socket.socket(socket.AF_UNIX)
    try:
        conn.settimeout(60)
        conn.connect(path)
        conn.sendall((json.dumps(request) + "\n").encode())
        return json.loads(conn.makefile().readline())
    except (OSError, ValueError):
        return None
    finally:
        conn.close()


def alive(pid):
    try:
        os.kill(pid, 0)
        return True
    except OSError:
        return False


def preconditions():
    """(None, game_env) when a session may start, else (message, None)."""
    found = find_game_process()
    if not found:
        return "refused: %s is not running" % GAME_PROCESS, None
    env = found[1]
    if not env.get("DISPLAY"):
        return "refused: the game's process has no X display", None
    try:
        full = desktop_env(env)
        x = X11(full["DISPLAY"], full.get("XAUTHORITY"))
        if not x.game_windows():
            return "refused: no window titled %r on %s" % (
                GAME_TITLE, full["DISPLAY"]), None
    except (RuntimeError, OSError) as err:
        return "refused: %s" % err, None
    return None, env


def cmd_start():
    state = state_dir()
    current = read_status(state)
    if current and current["state"] != "ended" and alive(current["pid"]):
        print("a session is already open (%s)" % current["state"])
        return 1
    problem, _ = preconditions()
    if problem:
        print(problem)
        return 1
    for name in ("status.json", "sock"):
        try:
            os.unlink(os.path.join(state, name))
        except OSError:
            pass
    log = open(os.path.join(state, "daemon.log"), "w")
    env = dict(os.environ, GAMEBRIDGE_STATE=state, GAMEBRIDGE_OUT=out_dir())
    subprocess.Popen([sys.executable, os.path.abspath(__file__), "_daemon"],
                     stdout=log, stderr=log, stdin=subprocess.DEVNULL,
                     start_new_session=True, env=env)
    print("session starting: click Allow in KDE's dialog, then keep your "
          "hands off the keyboard and mouse", flush=True)
    deadline = time.time() + ALLOW_LIMIT + SETTLE_LIMIT + 40
    shown = None
    while time.time() < deadline:
        status = read_status(state)
        if status and status["state"] != shown:
            shown = status["state"]
            print("state: %s" % shown, flush=True)
        if status and status["state"] == "ready":
            print("ready; first capture: %s" % status.get("capture"))
            return 0
        if status and status["state"] == "ended":
            print("session ended: %s" % status.get("reason"))
            return 1
        time.sleep(0.2)
    print("session did not become ready; see %s" % os.path.join(
        state, "daemon.log"))
    return 1


def cmd_send(line):
    refusal = filter_line(line)
    if refusal:
        print("refused: " + refusal)
        return 1
    state = state_dir()
    reply = talk(state, {"cmd": "send", "line": line})
    if reply is None:
        status = read_status(state)
        print("no open session" + (
            " (ended: %s)" % status.get("reason") if status and
            status["state"] == "ended" else ""))
        return 1
    if not reply["ok"]:
        print(reply["error"])
        return 1
    print("capture: %s" % reply["capture"])
    return 0


def cmd_stop():
    state = state_dir()
    reply = talk(state, {"cmd": "stop"})
    if reply is None:
        status = read_status(state)
        if status and status["state"] == "ended":
            print("already ended: %s" % status.get("reason"))
            if status.get("transcript"):
                print("transcript: %s" % status["transcript"])
            return 0
        print("no open session")
        return 1
    for _ in range(100):
        status = read_status(state)
        if status and status["state"] == "ended":
            print("stopped; transcript: %s" % status.get("transcript"))
            return 0
        time.sleep(0.1)
    print("stop sent; the session has not finished closing")
    return 1


def cmd_status():
    status = read_status(state_dir())
    print(json.dumps(status) if status else "no session")
    return 0


def main(argv):
    if len(argv) >= 2 and argv[1] == "_daemon":
        Daemon(state_dir(), out_dir()).run()
        return 0
    if len(argv) == 2 and argv[1] == "start":
        return cmd_start()
    if len(argv) == 3 and argv[1] == "send":
        return cmd_send(argv[2])
    if len(argv) == 3 and argv[1] == "check":
        refusal = filter_line(argv[2])
        print("refused: " + refusal if refusal else "allowed")
        return 1 if refusal else 0
    if len(argv) == 2 and argv[1] == "stop":
        return cmd_stop()
    if len(argv) == 2 and argv[1] == "status":
        return cmd_status()
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv))
