#!/usr/bin/env bash
# Installs what a local model needs in Ubuntu on WSL, chosen to suit the graphics card.
set -euo pipefail
smi=$(command -v nvidia-smi || echo /usr/lib/wsl/lib/nvidia-smi)
if ! vram=$("$smi" --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | sort -n | tail -1) || [ -z "$vram" ]; then
  echo "No NVIDIA graphics card found, so local agents would be too slow here."; exit 1
fi
echo "Graphics memory: $(((vram + 512) / 1024)) GB"
# A little under the size on the box, because cards report slightly less.
if [ "$vram" -ge 23000 ]; then model=qwen3.8
elif [ "$vram" -ge 11500 ]; then model=nemotron-3.5-lightning
elif [ "$vram" -ge 7500 ]; then model=split
else echo "Coding agents need about 8 GB or more. Stay with cloud models on this computer."; exit 1; fi

if [ "$model" = split ]; then
  # Most of this model sits in normal memory. Ollama can't control the split, so this uses llama.cpp.
  if [ "$(awk '/MemTotal/{print int($2/1024)}' /proc/meminfo)" -lt 19000 ]; then
    echo "This needs 20 GB for Ubuntu. In .wslconfig in your Windows user folder, set memory=20GB,"
    echo "run 'wsl --shutdown' in PowerShell, and run this again."; exit 1
  fi
  here=$(realpath "$(dirname "$0")")
  version=b13714
  mkdir -p ~/llm/dl ~/llm/lib ~/.local/bin; cd ~/llm/dl
  if [ ! -x ~/llm/llama-$version/llama-$version/llama-server ]; then
    echo "== llama.cpp (about 800 MB)"
    for part in llama cudart-llama; do
      file=$part-$version-bin-ubuntu-cuda-12.8-x64.tar.gz
      curl -fsSL --retry 5 -o "$file" "https://github.com/ggml-org/llama.cpp/releases/download/$version/$file"
    done
    sha256sum -c <<EOF
00ee9b3e495a217de68c626d787e3b09d4b53a75f952674f4fe313368af759f2  llama-$version-bin-ubuntu-cuda-12.8-x64.tar.gz
2aec5c1d2bdbcc49ef4bb790fe14fdfac386b28f3c8b10c788208516e32b031c  cudart-llama-$version-bin-ubuntu-cuda-12.8-x64.tar.gz
EOF
    mkdir -p ~/llm/llama-$version
    for file in *-$version-bin-ubuntu-cuda-12.8-x64.tar.gz; do tar -xzf "$file" -C ~/llm/llama-$version; done
    rm -f ./*-$version-bin-ubuntu-cuda-12.8-x64.tar.gz
  fi
  if ! ls ~/llm/lib/usr/lib/x86_64-linux-gnu/libgomp.so.1 >/dev/null 2>&1; then
    apt-get download -qq libgomp1
    for file in libgomp1_*.deb; do dpkg -x "$file" ~/llm/lib; rm "$file"; done
  fi
  install -m 755 "$here/local-model" "$here/claude-local" ~/.local/bin/
  echo "Ready. Download the model (about 18 GB), start it, then run claude-local inside a project:"
  echo "  local-model download"
  echo "  local-model start"
  exit 0
fi

sudo apt-get install -y -qq curl zstd
command -v ollama >/dev/null || curl -fsSL https://ollama.com/install.sh | sh
# Agents need a long context. The default is too short on most cards.
sudo mkdir -p /etc/systemd/system/ollama.service.d
printf '[Service]\nEnvironment="OLLAMA_CONTEXT_LENGTH=64000"\n' | sudo tee /etc/systemd/system/ollama.service.d/context.conf >/dev/null
sudo systemctl daemon-reload
sudo systemctl restart ollama

echo "Ready. Download the model (about 20 GB), then start Claude Code with it inside a project:"
echo "  ollama pull $model"
echo "  ollama launch claude --model $model"
