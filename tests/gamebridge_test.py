"""Headless tests of tools/gamebridge.py: its line filter, its stop-watch
decision and its start precondition. Nothing here touches a desktop.

Run: python3 -m unittest tests/gamebridge_test.py
Intents: the design of the filter ("one line, at most 250 bytes,
first word /run /script /dump /kk /reload or /console scriptErrors, /run
bodies pass luac-5.1 -p, no reset or default call except GetCVarDefault,
no chat, mail, trade, item, group, guild, binding, logout or quit call"),
of the stop watch (any key, pointer move or button outside the bridge's own
presses, or the game losing the keyboard) and of start (refuse unless
Wow.exe runs).
"""
import importlib.util
import os
import subprocess
import sys
import tempfile
import unittest
from unittest import mock

HERE = os.path.dirname(os.path.abspath(__file__))
spec = importlib.util.spec_from_file_location(
    "gamebridge", os.path.join(HERE, "..", "tools", "gamebridge.py"))
gb = importlib.util.module_from_spec(spec)
spec.loader.exec_module(gb)


class FilterAccepts(unittest.TestCase):
    def test_probe_lines_of_the_first_go(self):
        for line in (
            "/console scriptErrors 1",
            '/run print("KKB1 bridge ok", GetTime())',
            "/dump select(4, GetBuildInfo()), WOW_PROJECT_ID",
            '/run print("KKB2", pcall(GetCVar, "scriptErrors"))',
            "/reload",
            "/kk state",
            "/script local a = 1 print(a)",
            "/RUN print(1)",
            '/run print(GetCVarDefault("scriptErrors"))',
        ):
            with self.subTest(line=line):
                self.assertIsNone(gb.filter_line(line))

    def test_line_of_exactly_250_characters(self):
        line = '/run print("' + "a" * (250 - len('/run print("') - 2) + '")'
        self.assertEqual(len(line), 250)
        self.assertIsNone(gb.filter_line(line))


class FilterRefuses(unittest.TestCase):
    def refused(self, line, why=None):
        got = gb.filter_line(line)
        self.assertIsNotNone(got, line)
        if why:
            self.assertIn(why, got)

    def test_shape(self):
        self.refused("", "empty")
        self.refused("/run print(1)\n/run print(2)", "line break")
        self.refused("/run print(1)\r", "line break")
        self.refused(" /run print(1)", "space")
        self.refused("/run print('" + "a" * 250 + "')", "longer")
        self.refused("print(1)", "first word")
        self.refused("/say hello", "first word")
        self.refused("/console cvar_default", "scriptErrors")
        self.refused("/console scriptErrors 5", "0 or 1")
        self.refused("/run", "no body")

    def test_length_is_counted_in_bytes(self):
        # 130 accented letters are 260 bytes: the chat box would cut them.
        self.refused('/run print("' + "é" * 130 + '")', "bytes")

    def test_account_calls_and_lookup_of_a_refused_name(self):
        for line, word in (
            ('/run GetClickFrame("x")', "GetClickFrame"),
            ('/run DoEmote("dance")', "DoEmote"),
            ("/run RandomRoll(1, 100)", "RandomRoll"),
            ("/run RepopMe()", "RepopMe"),
            ('/run getglobal("Qu".."it")()', "getglobal"),
        ):
            with self.subTest(line=line):
                self.refused(line, repr(word))

    def test_calls_the_client_restricts_to_its_own_ui(self):
        # In game, CopyToClipboard from a typed line opens a blocked-action
        # popup the player has to click away.
        for line, word in (
            ('/run print(pcall(CopyToClipboard, "a"))', "CopyToClipboard"),
            ('/run TargetUnit("player")', "TargetUnit"),
            ('/run AssistUnit("target")', "AssistUnit"),
            ('/run FocusUnit("target")', "FocusUnit"),
            ('/run StartAttack()', "StartAttack"),
            ('/run PetAttack()', "PetAttack"),
            ('/run JumpOrAscendStart()', "JumpOrAscendStart"),
        ):
            with self.subTest(line=line):
                self.refused(line, repr(word))

    def test_luac_syntax(self):
        self.refused("/run print(", "luac")
        self.refused("/dump 1 +", "luac")
        self.refused("/run if x then", "luac")

    def test_reset_and_default_calls(self):
        for line in (
            '/run ResetCVar("scriptErrors")',
            "/run RestoreDefaults()",
            "/run SetCVar_default()",
            "/run C_CVar.ResetCVar_x()",
            '/run ConsoleExec("cvar_reset")',
            "/run InterfaceOptionsFrame_SetAllToDefaults()",
            '/run SetBinding("A")',
            "/run SaveBindings(1)",
            "/run LoadBindings(1)",
            "/kk reset",
        ):
            with self.subTest(line=line):
                self.refused(line)

    def test_calls_that_speak_or_act_for_the_account(self):
        for line in (
            '/run SendChatMessage("hi", "SAY")',
            '/run BNSendWhisper(1, "hi")',
            '/run SendMail("a", "b", "c")',
            "/run C_Mail.SendMail()",
            "/run AcceptTrade()",
            "/run InitiateTrade('player')",
            "/run UseContainerItem(0, 1)",
            "/run PickupItem(1)",
            "/run C_Item.UseItem()",
            "/run BuyMerchantItem(1)",
            "/run RepairAllItems()",
            "/run GuildInvite('x')",
            "/run InviteUnit('x')",
            "/run LeaveParty()",
            "/run Logout()",
            "/run Quit()",
            "/run ForceQuit()",
        ):
            with self.subTest(line=line):
                self.refused(line)

    def test_names_built_at_run_time(self):
        # Each line is neutral but for the one word that builds a name, so
        # each fails when its own word leaves the list.
        for line, word in (
            ('/run getfenv(0)["Qu".."it"]()', "getfenv"),
            ('/run setfenv(1, {})', "setfenv"),
            ('/run loadstring("Qu".."it()")()', "loadstring"),
            ('/run load("a")()', "load"),
            ('/run RunScript("a")', "RunScript"),
            ('/run securecall("a")', "securecall"),
            ('/run print(_ENV["Qu".."it"])', "_ENV"),
            ('/run _G["Qu".."it"]()', "_G"),
            ('/run rawget(x, "a")', "rawget"),
            ('/run setmetatable(x, {})', "setmetatable"),
            ('/run print("\\81")', "backslash"),
        ):
            with self.subTest(line=line):
                self.refused(line, repr(word) if word != "backslash"
                             else word)


class WatchDecision(unittest.TestCase):
    """judge() on readings (keymap, pointer x, y, buttons, game has focus)."""

    def keymap(self, *down):
        bits = bytearray(32)
        for code in down:
            bits[code // 8] |= 1 << code % 8
        return bytes(bits)

    def test_quiet_readings_continue(self):
        a = (self.keymap(), 100, 200, 0, True)
        self.assertIsNone(gb.judge(a, a, set()))

    def test_shift_press_ends_the_session(self):
        shift_l = 50
        a = (self.keymap(), 100, 200, 0, True)
        b = (self.keymap(shift_l), 100, 200, 0, True)
        self.assertIn("key 50", gb.judge(a, b, {36, 37, 55}))

    def test_the_bridges_own_keys_are_ignored(self):
        a = (self.keymap(), 100, 200, 0, True)
        b = (self.keymap(36, 37, 55), 100, 200, 0, True)
        self.assertIsNone(gb.judge(a, b, {36, 37, 55}))

    def test_own_keys_do_not_hide_another_key(self):
        a = (self.keymap(), 100, 200, 0, True)
        b = (self.keymap(36, 50), 100, 200, 0, True)
        self.assertIn("key 50", gb.judge(a, b, {36}))

    def test_pointer_move_and_button(self):
        a = (self.keymap(), 100, 200, 0, True)
        self.assertIn("pointer moved",
                      gb.judge(a, (self.keymap(), 101, 200, 0, True), set()))
        self.assertIn("button",
                      gb.judge(a, (self.keymap(), 100, 200, 0x100, True), set()))

    def test_game_losing_the_keyboard(self):
        a = (self.keymap(), 100, 200, 0, True)
        b = (self.keymap(), 100, 200, 0, False)
        self.assertIn("lost the keyboard", gb.judge(a, b, set()))


class StartPrecondition(unittest.TestCase):
    """The command lines are those of the real client under Proton."""

    def proc(self, entries):
        root = tempfile.TemporaryDirectory()
        self.addCleanup(root.cleanup)
        for pid, argv, env in entries:
            d = os.path.join(root.name, str(pid))
            os.mkdir(d)
            with open(os.path.join(d, "cmdline"), "wb") as f:
                f.write("\0".join(argv).encode() + b"\0")
            with open(os.path.join(d, "environ"), "wb") as f:
                f.write("\0".join(env).encode() + b"\0")
        return root.name

    def test_no_game_process(self):
        root = self.proc([(10, ["./Utils/WowVoiceProxy.exe"], ["DISPLAY=:1"])])
        self.assertIsNone(gb.find_game_process(root))

    def test_game_process_found_with_its_display(self):
        root = self.proc([
            (10, ["./Utils/WowVoiceProxy.exe"], ["DISPLAY=:9"]),
            (20, ["Z:\\games\\World of Warcraft\\_forever_\\Wow.exe",
                  "-launcherlogin"], ["DISPLAY=:0", "XAUTHORITY=/x/auth"]),
        ])
        pid, env = gb.find_game_process(root)
        self.assertEqual(pid, 20)
        self.assertEqual(env["DISPLAY"], ":0")
        self.assertEqual(env["XAUTHORITY"], "/x/auth")

    def test_start_refuses_and_starts_nothing_without_the_game(self):
        with tempfile.TemporaryDirectory() as state, \
                mock.patch.dict(os.environ, {"GAMEBRIDGE_STATE": state}), \
                mock.patch.object(gb, "find_game_process", return_value=None), \
                mock.patch.object(gb.subprocess, "Popen") as popen:
            self.assertEqual(gb.cmd_start(), 1)
            popen.assert_not_called()
            self.assertEqual(os.listdir(state), [])


class FakeSession:
    """A session whose portal and desktop are stand-ins; the daemon's send
    is the code under test."""

    def __init__(self, out):
        self.session = gb.Session(out, out, {})
        s = self.session
        s.x = mock.Mock()
        s.x.holds_focus.return_value = True
        s.games = {1}
        s.keycodes = {gb.KEYSYM_RETURN: 36, gb.KEYSYM_CONTROL_L: 37,
                      gb.KEYSYM_V: 55}
        s.portal = mock.Mock()
        s.session_path = "/session"
        self.daemon = gb.Daemon(out, out)
        self.daemon.session = s


class SendOrder(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.fake = FakeSession(tmp.name)
        self.s = self.fake.session
        patches = [mock.patch.object(gb, "KEY_GAP", 0),
                   mock.patch.object(gb, "CAPTURE_WAIT", 0)]
        for p in patches:
            p.start()
            self.addCleanup(p.stop)

    def test_a_line_that_is_not_on_the_clipboard_presses_nothing(self):
        with mock.patch.object(gb, "clip_write"), \
                mock.patch.object(gb, "clip_read", return_value="old text"):
            reply = self.fake.daemon.send('/run print(1)')
        self.assertFalse(reply["ok"])
        self.s.portal.NotifyKeyboardKeysym.assert_not_called()
        self.assertTrue(self.s.ended.is_set())

    def test_a_failed_clipboard_write_presses_nothing(self):
        with mock.patch.object(gb, "clip_write", side_effect=subprocess.
                               CalledProcessError(1, "wl-copy")):
            reply = self.fake.daemon.send('/run print(1)')
        self.assertFalse(reply["ok"])
        self.s.portal.NotifyKeyboardKeysym.assert_not_called()

    def test_the_three_presses_in_order(self):
        line = '/run print(1)'
        with mock.patch.object(gb, "clip_write"), \
                mock.patch.object(gb, "clip_read", return_value=line), \
                mock.patch.object(self.fake.daemon, "capture",
                                  return_value="/x.png"):
            reply = self.fake.daemon.send(line)
        self.assertEqual(reply, {"ok": True, "capture": "/x.png"})
        calls = [c.args[2:] for c in
                 self.s.portal.NotifyKeyboardKeysym.call_args_list]
        R, C, V = gb.KEYSYM_RETURN, gb.KEYSYM_CONTROL_L, gb.KEYSYM_V
        self.assertEqual(calls, [(R, 1), (R, 0), (C, 1), (V, 1), (V, 0),
                                 (C, 0), (R, 1), (R, 0)])

    def test_a_typed_line_stays_in_the_transcript_when_the_capture_fails(self):
        line = '/run print(1)'
        with mock.patch.object(gb, "clip_write"), \
                mock.patch.object(gb, "clip_read", return_value=line), \
                mock.patch.object(self.fake.daemon, "capture",
                                  side_effect=OSError("no spectacle")):
            reply = self.fake.daemon.send(line)
        self.assertFalse(reply["ok"])
        self.assertIn("typed", reply["error"])
        self.assertEqual(self.s.entries[0]["line"], line)
        self.assertTrue(self.s.entries[0]["typed"])

    def test_a_stop_while_the_last_return_is_down_counts_as_typed(self):
        line = '/run print(1)'
        calls = []

        def pause(seconds):
            calls.append(seconds)
            # The seventh pause is the hold of the final Return.
            if len(calls) == 7:
                self.s.reason = "key 50 changed state"
                self.s.ended.set()
                raise gb.SessionEnded(self.s.reason)

        with mock.patch.object(gb, "clip_write"), \
                mock.patch.object(gb, "clip_read", return_value=line), \
                mock.patch.object(self.s, "pause", side_effect=pause):
            reply = self.fake.daemon.send(line)
        self.assertIn("the line was typed", reply["error"])
        self.assertTrue(self.s.entries[0]["typed"])

    def test_a_failed_clipboard_restore_still_writes_the_transcript(self):
        self.s.clip_touched = True
        self.s.saved_clip = "mine"
        self.s.portal = None
        with mock.patch.object(gb, "clip_write", side_effect=subprocess.
                               CalledProcessError(1, "wl-copy")):
            self.fake.daemon.finish()
        status = gb.read_status(self.s.state_dir)
        self.assertEqual(status["state"], "ended")
        self.assertTrue(os.path.exists(status["transcript"]))


class RaiseGame(unittest.TestCase):
    def test_kwin_load_script_is_called_by_its_two_argument_signature(self):
        # KWin has a one-argument and a two-argument loadScript; dbus-python
        # picks the first by default and raises TypeError on two arguments.
        with tempfile.TemporaryDirectory() as tmp:
            daemon = gb.Daemon(tmp, tmp)
            daemon.session = gb.Session(tmp, tmp, {})
            daemon.dbus = mock.Mock()
            daemon.bus = mock.Mock()
            iface = daemon.dbus.Interface.return_value
            iface.loadScript.return_value = 7
            with mock.patch.object(gb.time, "sleep"):
                daemon.raise_game()
        args, kwargs = iface.loadScript.call_args
        self.assertEqual(kwargs.get("signature"), "ss")
        iface.unloadScript.assert_called_once()


class Environment(unittest.TestCase):
    def test_xwayland_auth_file_is_read_from_its_command_line(self):
        with tempfile.TemporaryDirectory() as root:
            d = os.path.join(root, "5")
            os.mkdir(d)
            cookie = os.path.join(root, "xauth_abc")
            with open(os.path.join(d, "cmdline"), "wb") as f:
                f.write(b"\0".join([b"/usr/bin/Xwayland", b":0", b"-auth",
                                    cookie.encode(), b"-rootless"]) + b"\0")
            self.assertEqual(gb.find_xwayland_auth(":0", root), cookie)
            self.assertIsNone(gb.find_xwayland_auth(":1", root))

    def test_desktop_env_keeps_a_cookie_that_exists_else_uses_xwaylands(self):
        with tempfile.TemporaryDirectory() as run:
            host = os.path.join(run, "host_cookie")
            xwl = os.path.join(run, "xwayland_cookie")
            for path in (host, xwl):
                open(path, "w").close()
            with mock.patch.dict(os.environ, {"XDG_RUNTIME_DIR": run,
                                              "XAUTHORITY": "/private"}), \
                    mock.patch.object(gb, "find_xwayland_auth",
                                      return_value=xwl):
                kept = gb.desktop_env({"DISPLAY": ":0", "XAUTHORITY": host})
                sandbox = gb.desktop_env(
                    {"DISPLAY": ":0", "XAUTHORITY": "/run/flatpak/nothing"})
                none = gb.desktop_env({})
        self.assertEqual(kept["XAUTHORITY"], host)
        self.assertEqual(sandbox["XAUTHORITY"], xwl)
        self.assertEqual(sandbox["DISPLAY"], ":0")
        self.assertNotIn("XAUTHORITY", none)
        self.assertNotIn("DISPLAY", none)

    def test_default_output_folder_is_not_the_working_copy(self):
        with tempfile.TemporaryDirectory() as state, \
                mock.patch.dict(os.environ, {"GAMEBRIDGE_STATE": state}):
            os.environ.pop("GAMEBRIDGE_OUT", None)
            self.assertEqual(gb.out_dir(), os.path.join(state, "out"))


@unittest.skipUnless(os.environ.get("DISPLAY"), "needs an X display")
class StateFolder(unittest.TestCase):
    """Intent: the session's socket never sits in a shared folder; the
    README runs tools/gamebridge.py directly."""

    def test_default_is_private_under_the_runtime_folder(self):
        with tempfile.TemporaryDirectory() as run:
            env = {"XDG_RUNTIME_DIR": run}
            with mock.patch.dict(os.environ, env):
                os.environ.pop("GAMEBRIDGE_STATE", None)
                path = gb.state_dir()
        self.assertEqual(path, os.path.join(run, "gamebridge"))

    def test_folder_is_made_private(self):
        with tempfile.TemporaryDirectory() as run:
            path = os.path.join(run, "state")
            with mock.patch.dict(os.environ, {"GAMEBRIDGE_STATE": path}):
                gb.state_dir()
            self.assertEqual(os.stat(path).st_mode & 0o777, 0o700)

    def test_script_is_executable(self):
        self.assertTrue(os.access(gb.__file__, os.X_OK))


class XErrors(unittest.TestCase):
    def test_a_missing_window_does_not_end_the_process(self):
        code = ("import importlib.util as u, os;"
                "s=u.spec_from_file_location('g','%s');"
                "g=u.module_from_spec(s);s.loader.exec_module(g);"
                "x=g.X11(os.environ['DISPLAY']);"
                "x.tree(0x7ffffff0);x.title(0x7ffffff0);print('alive')"
                % gb.__file__)
        done = subprocess.run([sys.executable, "-c", code],
                              capture_output=True, text=True, timeout=30)
        self.assertEqual(done.stdout.strip(), "alive", done.stderr)


if __name__ == "__main__":
    unittest.main()
