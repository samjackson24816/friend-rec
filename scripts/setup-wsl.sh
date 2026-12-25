#!/usr/bin/env bash
# Sets up the website and test database on Ubuntu in WSL. Safe to run again.
set -euo pipefail

cd "$(dirname "$0")/.."
. /etc/os-release
if [ "$ID" != ubuntu ]; then echo "This script needs Ubuntu."; exit 1; fi
case "$PWD" in
  /mnt/*) echo "Clone the project into your Linux home folder instead. It is slow under /mnt."; exit 1 ;;
esac
if [ "$(id -u)" = 0 ]; then echo "Run this as your normal user, not root."; exit 1; fi

echo "== Basic tools"
sudo apt-get update -qq
sudo apt-get install -y -qq ca-certificates curl git gh
sudo install -m 0755 -d /etc/apt/keyrings

add_source() { # name, key address, repository address, suite, component
  sudo curl -fsSL "$2" -o "/etc/apt/keyrings/$1.asc"
  sudo chmod a+r "/etc/apt/keyrings/$1.asc"
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/$1.asc] $3 $4 $5" |
    sudo tee "/etc/apt/sources.list.d/$1.list" >/dev/null
  sudo apt-get update -qq
}

echo "== Node"
# A Windows copy of Node can show up here under /mnt. It doesn't work for this project.
node_path=$(command -v node || true)
if [ -z "$node_path" ] || [[ "$node_path" == /mnt/* ]] || [ "$(node -p 'parseInt(process.versions.node)')" -lt 24 ]; then
  add_source nodesource https://deb.nodesource.com/gpgkey/nodesource.gpg.key https://deb.nodesource.com/node_26.x nodistro main
  sudo apt-get install -y -qq nodejs
  hash -r
fi

echo "== Docker"
if ! command -v docker >/dev/null || [[ "$(command -v docker)" == /mnt/* ]]; then
  add_source docker https://download.docker.com/linux/ubuntu/gpg https://download.docker.com/linux/ubuntu "$VERSION_CODENAME" stable
  sudo apt-get install -y -qq docker-ce docker-ce-cli containerd.io
  sudo systemctl enable --now docker
fi
sudo groupadd -f docker
sudo usermod -aG docker "$(id -un)"

echo "== Website"
cd web
npm ci
npm run build

echo "== Test database (the first time downloads several GB)"
# Being added to the docker group only counts after signing in again, which sudo does here.
sudo -u "$(id -un)" npm run db:start
sudo -u "$(id -un)" npm run db:test

echo
echo "Ready. Close Ubuntu, run 'wsl --shutdown' in PowerShell, and open Ubuntu again."
