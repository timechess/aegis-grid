"""Editor selection and isolated user directories for Godot subprocesses."""
import os
import sys

DEFAULT_ENGINE = os.environ.get("GODOT") or ("Godot_v4.8-stable_win64_console.exe" if os.name == "nt" else "godot")


def profile_env(profile):
    directory = str(profile)
    env = dict(os.environ, APPDATA=directory, XDG_DATA_HOME=directory,
               XDG_CONFIG_HOME=directory, XDG_CACHE_HOME=directory)
    if sys.platform == "darwin":
        env["HOME"] = directory
    return env
