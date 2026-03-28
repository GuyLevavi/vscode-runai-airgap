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

## Edit Dockerfile.vim / Dockerfile.std

Open `vscode-inject/Dockerfile.vim` (or `Dockerfile.std` for the standard profile) and set line 1:

```
FROM <your actual base image>
```

If `whoami` returned something other than `jensen`, also replace both occurrences of `jensen` in the file.

---

## Build

Two profiles are available. Build the one that matches your user.

**Vim profile** (keyboard-driven, LazyVim-style):
```bash
cd <dir containing vscode-inject/>

docker build -f vscode-inject/Dockerfile.vim \
  --build-arg VSCODE_USER_DATA_DIR=<settings path parent> \
  --build-arg CODE_BIN=<code-server or code> \
  --build-arg PYTHON_VERSION=3.12 \
  -t <your-registry>/jensen-vscode-vim:latest \
  vscode-inject/
```

**Standard profile** (GUI-first, notebook-centric, browser-safe):
```bash
docker build -f vscode-inject/Dockerfile.std \
  --build-arg VSCODE_USER_DATA_DIR=<settings path parent> \
  --build-arg CODE_BIN=<code-server or code> \
  --build-arg PYTHON_VERSION=3.12 \
  -t <your-registry>/jensen-vscode-std:latest \
  vscode-inject/
```

`VSCODE_USER_DATA_DIR` is the directory containing `Machine/`, `User/`, and `extensions/`.

---

## Push

```bash
docker push <your-registry>/jensen-vscode:latest
```

---

## First launch checklist

1. **Terminal font** — install JetBrainsMono Nerd Font on your laptop too (files are in `vscode-inject/fonts/`), otherwise terminal shows boxes instead of icons
2. **Python interpreter** — interpreter is auto-selected (`python3` on PATH). If it picks the wrong one: `Ctrl+Shift+P` → `Python: Select Interpreter`
3. **Marimo notebooks** — open any `.py` marimo file directly in VSCode and use the marimo extension's toolbar in the editor title bar. **Do not use the "Open in VS Code" button in the marimo web UI** — it generates a `vscode://` URI that does not work in browser-based VSCode.
4. **opencode** — `export ANTHROPIC_API_KEY=...`

---

## If something breaks

| Symptom | Fix |
|---|---|
| `code-server: command not found` during build | `--build-arg CODE_BIN=code` |
| `fc-cache: command not found` during build | add `RUN apt-get install -y fontconfig` before the font block |
| `chown: invalid user: jensen` during build | replace `jensen` in `Dockerfile.vim` (or `Dockerfile.std`) with actual username |
| Wheel install fails | ensure `PYTHON_VERSION` matches base image Python (`python3 --version` inside pod) |
| Icons are boxes in terminal | install fonts on your laptop, restart browser |
| `Dockerfile.layer: not found` | The file was renamed — use `Dockerfile.vim` or `Dockerfile.std` |

---

## Browser tips (code-server in Chrome/Firefox)

| Behavior | What's happening |
|---|---|
| `Ctrl+W` shows "Leave site?" dialog | code-server triggers a leave-page prompt — dismiss it to stay in the tab |
| `Ctrl+N` opens a new browser window | Use the terminal or `Ctrl+Shift+P` → "New File" instead |
| `F1` opens the command palette | Works correctly — code-server captures it before the browser |
| `Ctrl+Shift+P` | Always works for the command palette |
| Alt+key shortcuts feel unreliable | Expected — some Alt combos are intercepted by Chrome or the OS window manager. Use Ctrl+Shift alternatives. The standard profile avoids Alt+anything for this reason. |
| Font icons show as boxes | Install JetBrainsMono Nerd Font on your **local machine** (not just in the pod). Files are in `vscode-inject/fonts/`. |
