#!/usr/bin/env bash
# Installs Ollama in Ubuntu on WSL and suggests a model that suits the graphics card.
set -euo pipefail
smi=$(command -v nvidia-smi || echo /usr/lib/wsl/lib/nvidia-smi)
if ! vram=$("$smi" --query-gpu=memory.total --format=csv,noheader,nounits 2>/dev/null | sort -n | tail -1) || [ -z "$vram" ]; then
  echo "No NVIDIA graphics card found, so local agents would be too slow here."; exit 1
fi
echo "Graphics memory: $(((vram + 512) / 1024)) GB"
# A little under the size on the box, because cards report slightly less.
if [ "$vram" -ge 23000 ]; then model=qwen3.8
elif [ "$vram" -ge 11500 ]; then model=nemotron-3.5-lightning
else echo "Coding agents need about 12 GB or more. Stay with cloud models on this computer."; exit 1; fi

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
