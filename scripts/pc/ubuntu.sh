#!/usr/bin/env bash
# Installs Claude Code and the "agents" command in Ubuntu on WSL. Safe to run again.
set -euo pipefail
if [ "$(id -u)" = 0 ]; then echo "Run this as your normal user, not root."; exit 1; fi

echo "== Tools"
sudo apt-get update -qq
sudo apt-get install -y -qq curl git tmux python3 bubblewrap socat
mkdir -p ~/projects ~/.local/bin
if [ ! -x ~/.local/bin/claude ]; then curl -fsSL https://claude.ai/install.sh | bash; fi
install -m 755 "$(dirname "$0")/agents" ~/.local/bin/agents
grep -qs '\.local/bin' ~/.profile || echo 'PATH="$HOME/.local/bin:$PATH"' >> ~/.profile

echo "== Keep agents out of Windows files"
# This prevents accidents. It isn't a wall: anything that can use Docker here can undo it.
sudo python3 - <<'P'
import configparser
conf = configparser.ConfigParser()
conf.optionxform = str
conf.read("/etc/wsl.conf")
# Without appendWindowsPath, Ubuntu warns about every Windows program folder each time it opens.
for section, key, value in [("boot", "systemd", "true"), ("automount", "enabled", "false"),
                            ("interop", "enabled", "false"), ("interop", "appendWindowsPath", "false")]:
    if not conf.has_section(section):
        conf.add_section(section)
    conf[section][key] = value
with open("/etc/wsl.conf", "w") as f:
    conf.write(f)
P

echo
echo "Done. Run 'wsl --shutdown' in PowerShell, open Ubuntu again, then run: claude"
