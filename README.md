# vscode-runai-airgap

Airgap-ready VSCode layer for RunAI ML pods. Bakes extensions, CLI tools, fonts, and Python tooling into a Docker image layer — no internet access required at runtime.

## Profiles

| Profile | Image tag suffix | Who it's for |
|---------|-----------------|--------------|
| `vim`   | `-vim`           | Keyboard-driven, LazyVim-style bindings |
| `std`   | `-std`           | GUI-first, notebook-centric, browser-safe |

Both profiles include: Python LSP (Jedi/Ruff), Jupyter, marimo, DVC, GitLens, Catppuccin theme, JetBrainsMono Nerd Font, and 20+ CLI tools.

## Quick start

### 1. Download all artifacts (connected machine)

```bash
bash prep.sh
```

### 2. Build

```bash
# Vim profile
docker build -f Dockerfile.vim \
  --build-arg VSCODE_USER_DATA_DIR=/home/jensen/.local/share/code-server \
  --build-arg CODE_BIN=code-server \
  --build-arg PYTHON_VERSION=3.12 \
  -t your-registry/jensen-vscode-vim:latest .

# Standard profile
docker build -f Dockerfile.std \
  --build-arg VSCODE_USER_DATA_DIR=/home/jensen/.local/share/code-server \
  --build-arg CODE_BIN=code-server \
  --build-arg PYTHON_VERSION=3.12 \
  -t your-registry/jensen-vscode-std:latest .
```

See [GUIDE.md](GUIDE.md) for recon steps to find your `VSCODE_USER_DATA_DIR`.

## Requirements

- Docker
- `bash prep.sh` run on a machine with internet access before building
- Python 3 with pip (for wheel downloads in prep.sh)
