#!/usr/bin/env python3

import os
import re
import sys
from pathlib import Path

CONF = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config")) / "rustdesk"


def toml_str(value):
    return "'" + value.replace("'", "") + "'"


def upsert(path, top=None, options=None):
    top, options = dict(top or {}), dict(options or {})
    lines = path.read_text().splitlines() if path.exists() else []
    out, section, seen_options = [], None, False
    key_re = re.compile(r"^\s*([A-Za-z0-9_-]+)\s*=")

    def flush_options():
        for k, v in options.items():
            out.append(f"{k} = {v}")
        options.clear()

    for line in lines:
        header = re.match(r"^\s*\[([^\]]+)\]\s*$", line)
        if header:
            if section is None:
                for k, v in top.items():
                    out.append(f"{k} = {v}")
                top.clear()
            if section == "options":
                flush_options()
            section = header.group(1)
            seen_options |= section == "options"
            out.append(line)
            continue
        m = key_re.match(line)
        if m and section is None and m.group(1) in top:
            out.append(f"{m.group(1)} = {top.pop(m.group(1))}")
            continue
        if m and section == "options" and m.group(1) in options:
            out.append(f"{m.group(1)} = {options.pop(m.group(1))}")
            continue
        out.append(line)
    if section is None:
        for k, v in top.items():
            out.append(f"{k} = {v}")
        top.clear()
    if section == "options":
        flush_options()
    if options:
        if not seen_options:
            out += ["", "[options]"]
        flush_options()
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(".tmp")
    tmp.write_text("\n".join(out) + "\n")
    os.chmod(tmp, 0o600)
    tmp.replace(path)


def add_favourites(ids):
    path = CONF / "RustDesk_local.toml"
    text = path.read_text() if path.exists() else ""
    m = re.search(r"^fav\s*=\s*\[(.*?)\]", text, re.M | re.S)
    current = re.findall(r"'([^']*)'|\"([^\"]*)\"", m.group(1)) if m else []
    favs = [a or b for a, b in current]
    favs += [i for i in ids if i not in favs]
    line = "fav = [" + ", ".join(toml_str(f) for f in favs) + "]"
    if m:
        text = text[: m.start()] + line + text[m.end():]
    else:
        text = line + "\n" + text
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)
    os.chmod(path, 0o600)


def main():
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    ip = Path(sys.argv[1]).read_text().strip()
    key = sys.argv[2]
    pairs = [a.split("=", 1) for a in sys.argv[3:]]
    upsert(
        CONF / "RustDesk2.toml",
        top={"rendezvous_server": toml_str(f"{ip}:21116")},
        options={
            "custom-rendezvous-server": toml_str(ip),
            "relay-server": toml_str(ip),
            "key": toml_str(key),
        },
    )
    for peer_id, alias in pairs:
        upsert(CONF / "peers" / f"{peer_id}.toml", options={"alias": toml_str(alias)})
    add_favourites([p for p, _ in pairs])
    print(f"rustdesk client -> srvcon300; favourites: {', '.join(a for _, a in pairs) or '-'}")


if __name__ == "__main__":
    main()
