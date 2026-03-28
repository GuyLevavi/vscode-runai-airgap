# vscode-inject — Deployment Guide

## Before you build: recon inside an existing pod

```bash
# Find VSCode settings path
find /home /root -name "settings.json" 2>/dev/null | grep -i vscode | head -5

# Find extensions directory
find /home /root -type d -name "extensions" 2>/dev/null | grep -i vscode | head -5

# Find code binary
which code-server code 2>/dev/null

# Confirm username
whoami
```

Note the four values. You'll use them below.

---

## Edit Dockerfile.layer

Open `vscode-inject/Dockerfile.layer` and set line 1:

```
FROM <your actual base image>
```

If `whoami` returned something other than `jensen`, also replace both occurrences of `jensen` in the file.

---

## Build

```bash
cd <dir containing vscode-inject/>

docker build -f vscode-inject/Dockerfile.layer \
  --build-arg VSCODE_USER_DATA_DIR=<settings path parent> \
  --build-arg CODE_BIN=<code-server or code> \
  --build-arg PYTHON_VERSION=3.12 \
  -t <your-registry>/jensen-vscode:latest \
  vscode-inject/
```

`VSCODE_USER_DATA_DIR` is the directory containing `Machine/`, `User/`, and `extensions/`.
Machine/settings.json, User/keybindings.json, and extensions/ are derived automatically.

---

## Push

```bash
docker push <your-registry>/jensen-vscode:latest
```

---

## First launch checklist

1. **Terminal font** — install JetBrainsMono Nerd Font on your laptop too (files are in `vscode-inject/fonts/`), otherwise terminal shows boxes instead of icons
2. **Python interpreter** — `Ctrl+Shift+P` → `Python: Select Interpreter`
3. **opencode** — `export ANTHROPIC_API_KEY=...`

---

## If something breaks

| Symptom | Fix |
|---|---|
| `code-server: command not found` during build | `--build-arg CODE_BIN=code` |
| `fc-cache: command not found` during build | add `RUN apt-get install -y fontconfig` before the font block |
| `chown: invalid user: jensen` during build | replace `jensen` in Dockerfile.layer with actual username |
| Wheel install fails | ensure `PYTHON_VERSION` matches base image Python (`python3 --version` inside pod) |
| Icons are boxes in terminal | install fonts on your laptop, restart browser |
