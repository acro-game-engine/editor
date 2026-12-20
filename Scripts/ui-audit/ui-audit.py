#!/usr/bin/env python3
"""Screenshots of every editor view, without and with state, for UI audits and before/after checks.

    Scripts/ui-audit/ui-audit.py --out /tmp/shots                 # everything (~140 shots, ~25 min)
    Scripts/ui-audit/ui-audit.py --out /tmp/shots --only builders  # one group: launcher, noproject,
                                                                   # empty, game, builders, dialogs
    Scripts/ui-audit/ui-audit.py --out /tmp/shots --filter strings # only shots whose name contains it

It builds nothing: it runs `.build/debug/Editor` (or --editor) in a scratch folder (projects are
created there, as the MCP sandbox only allows the folder the editor starts in), with its own prefs,
a 1600x1000 window and the Dark theme, and drives it over MCP HTTP. Shots are named
<group>-<view>.png at 1600 px; compare two runs with any image diff.
"""
import argparse, os, shutil, subprocess, sys, tempfile, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mcp_client import Editor, wait_for

DOCK = ["viewport", "game", "hierarchy", "inspector", "console", "stats", "profiler", "memory",
        "network", "assets", "activity", "scripts", "files"]
BUILDERS = {  # panel id -> tool prefix (<prefix>.new, <prefix>.open)
    "meshBuilder": "meshBuild", "vfxBuilder": "vfx", "soundBuilder": "sfx", "postFXBuilder": "postfx",
    "skyBuilder": "sky", "weatherBuilder": "weather", "waterBuilder": "water", "dataTable": "table",
    "terrainBuilder": "terrain", "spriteBuilder": "sprite", "tilemapBuilder": "tilemap",
    "gridMapBuilder": "gridMap", "pathBuilder": "path", "behaviorTree": "behavior", "uiBuilder": "uiLayout",
    "dialogue": "dialogue", "timeline": "timeline", "animationGraph": "animGraph",
    "characterBuilder": "character", "materialBuilder": "materialGraph", "visualScript": "vscript",
    "groomBuilder": "groom", "clothBuilder": "cloth", "musicBuilder": "music", "abilityBuilder": "ability",
    "weaponBuilder": "weapon", "brainBuilder": "brain", "strings": "strings",
}
GROUPS = ["launcher", "noproject", "empty", "builders", "game", "dialogs"]


class Audit:
    def __init__(self, e, out, name_filter):
        self.e, self.out, self.filter = e, out, name_filter

    def wanted(self, name):
        return not self.filter or self.filter in name

    def shot(self, name, **kw):
        if not self.wanted(name):
            return
        time.sleep(0.4)
        ok = self.e.shot(os.path.join(self.out, name + ".png"), maxSize=1600, **kw)
        print(("ok  " if ok else "ERR ") + name, flush=True)

    def escape(self):
        self.e.call("ui.key", {"keys": ["Escape"]}, quiet=True)
        time.sleep(0.3)

    def dock(self, prefix):
        for p in DOCK:
            if self.wanted(f"{prefix}-dock-{p}"):
                self.e.call("panel.open", {"panel": p}, quiet=True)
                self.shot(f"{prefix}-dock-{p}")

    def builders_empty(self, prefix):
        for p in BUILDERS:
            if not self.wanted(f"{prefix}-builder-{p}"):
                continue
            r = self.e.call("panel.open", {"panel": p})
            if r and "error" not in r:
                self.shot(f"{prefix}-builder-{p}")
                self.e.call("panel.close", {"panel": p}, quiet=True)

    def builders_with_assets(self, prefix):
        for p, tool in BUILDERS.items():
            if not self.wanted(f"{prefix}-builder-{p}"):
                continue
            r = self.e.result(f"{tool}.new", {"name": f"Audit{tool[0].upper()}{tool[1:]}"}) or {}
            path = r.get("path") if isinstance(r, dict) else None
            if not path:
                print(f"ERR {tool}.new: {str(r.get('error', r))[:200]}", flush=True)
                continue
            o = self.e.call(f"{tool}.open", {"path": path})
            if o and "error" in o:
                self.e.call("panel.open", {"panel": p}, quiet=True)
            self.shot(f"{prefix}-builder-{p}")
            self.e.call("panel.close", {"panel": p}, quiet=True)

    def new_project(self, root, template):
        self.e.call("launcher.show", {"confirm": True}, quiet=True)
        time.sleep(2)
        r = self.e.result("project.new", {"path": root, "template": template, "confirm": True})
        if not r or "error" in r:
            raise SystemExit(f"project.new {template} failed: {r}")
        for _ in range(180):  # game build + import
            time.sleep(3)
            a = self.e.result("assets.status", quiet=True) or {}
            g = self.e.result("game.status", quiet=True) or {}
            if not a.get("isLoading") and (template == "empty" or g.get("loaded") or g.get("module") or "error" in g):
                break
        self.e.call("layout.reset", {}, quiet=True)

    def entities(self):
        h = self.e.result("scene.hierarchy", {}) or {}
        found = []
        def walk(nodes):
            for n in nodes:
                found.append(n); walk(n.get("children", []))
        walk(h.get("entities") or h.get("roots") or [])
        return found


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", required=True)
    ap.add_argument("--only", choices=GROUPS, action="append")
    ap.add_argument("--filter", default="")
    ap.add_argument("--editor", default=os.path.join(os.path.dirname(__file__), "..", "..", ".build", "debug", "Editor"))
    ap.add_argument("--port", type=int, default=7471)
    ap.add_argument("--keep", action="store_true", help="keep the scratch folder and the editor running")
    args = ap.parse_args()
    groups = args.only or GROUPS
    out = os.path.abspath(args.out)
    os.makedirs(out, exist_ok=True)
    scratch = tempfile.mkdtemp(prefix="acro-ui-audit-")
    prefs = os.path.join(scratch, "prefs")
    os.makedirs(prefs)
    env = dict(os.environ, EDITOR_PREFS=os.path.join(prefs, "prefs.json"), EDITOR_WINDOW_SIZE="1600x1000",
               EDITOR_THEME="Dark", EDITOR_UI_SCALE="1")
    editor = subprocess.Popen([os.path.abspath(args.editor), "--launcher", "--mcp-port", str(args.port)], cwd=scratch,
                              env=env, stdout=open(os.path.join(scratch, "editor.log"), "w"), stderr=subprocess.STDOUT)
    try:
        wait_for(os.path.join(prefs, "mcp.json"), 120)
        e = Editor(os.path.join(prefs, "mcp.json"))
        e.initialize()
        a = Audit(e, out, args.filter)

        if "launcher" in groups:
            a.shot("01-launcher")
        if "noproject" in groups or "launcher" in groups:
            e.call("launcher.dismiss", quiet=True)
            e.call("layout.reset", {}, quiet=True)
        if "noproject" in groups:
            a.shot("02-noproject-main")
            a.dock("02-noproject")
            a.builders_empty("02-noproject")
            e.call("scene.new", {"template": "starter", "confirm": True})
            a.shot("02-noproject-starter-scene")
        if "empty" in groups or "builders" in groups:
            a.new_project(os.path.join(scratch, "EmptyAudit"), "empty")
            if "empty" in groups:
                a.shot("03-empty-main")
                a.dock("03-empty")
                a.builders_empty("03-empty")
            if "builders" in groups:
                a.builders_with_assets("06-game")
        if "game" in groups or "dialogs" in groups:
            a.new_project(os.path.join(scratch, "GameAudit"), "game")
        if "game" in groups:
            a.shot("04-game-main")
            ents = a.entities()
            pick = next((n for n in ents if n.get("name") == "Floor"), ents[0] if ents else None)
            if pick:
                e.call("selection.set", {"entities": [pick["id"]]})
                a.shot("04-game-selected")
            a.dock("04-game")
            e.call("play.start", {}); time.sleep(3)
            a.shot("04-game-playing")
            e.call("panel.open", {"panel": "game"}); a.shot("04-game-playing-gameview")
            e.call("play.stop", {})
            e.call("panel.open", {"panel": "viewport"})
            for theme in ["Light", "High Contrast"]:
                e.call("view.appearance", {"theme": theme}); a.shot(f"05-theme-{theme.replace(' ', '')}")
            for scale in [1.5, 2]:
                e.call("view.appearance", {"theme": "Dark", "uiScale": scale}); a.shot(f"05-uiscale-{scale}")
            e.call("view.appearance", {"uiScale": 1})
        if "dialogs" in groups:
            for path, name in [("editorRoot/toolbar/view", "viewmenu"), ("editorRoot/toolbar/buildGame", "export"),
                               ("editorRoot/toolbar/network", "network"), ("editorRoot/toolbar/closeProject", "closeproject")]:
                if not a.wanted(f"07-dialog-{name}"):
                    continue
                r = e.call("ui.click", {"path": path})
                if r and "error" not in r:
                    a.shot(f"07-dialog-{name}")
                a.escape(); a.escape()
    finally:
        if args.keep:
            print(f"editor still running (pid {editor.pid}); scratch folder {scratch}")
        else:
            editor.terminate()
            try: editor.wait(10)
            except subprocess.TimeoutExpired: editor.kill()
            shutil.rmtree(scratch, ignore_errors=True)


if __name__ == "__main__":
    main()
