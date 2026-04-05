# Dockerfile — VSCode + CLI tools layer for airgapped RunAI pods
#
# BEFORE BUILDING: Run bash prep.sh on a connected machine to populate:
#   vsix/        — VSCode extension files
#   fonts/       — JetBrainsMono Nerd Font TTFs
#   tools/       — CLI binaries + tools/wheels/
#
# RECON: run inside an existing pod to find VSCODE_USER_DATA_DIR:
#   find /home /root -name "settings.json" 2>/dev/null | grep -i vscode | head -5
#   # → take the parent of the User/ or Machine/ dir that contains settings.json
#   which code-server code 2>/dev/null
#
# BUILD:
#   docker build \
#     --build-arg VSCODE_USER_DATA_DIR=/home/jensen/.local/share/code-server \
#     --build-arg CODE_BIN=code-server \
#     --build-arg PYTHON_VERSION=3.12 \
#     -t your-registry/your-image:tag .

FROM your-base-image

# Root of code-server's user data — Machine/, User/, extensions/ live under here.
# Must match what code-server uses at runtime (check with: find /home -name settings.json).
ARG VSCODE_USER_DATA_DIR=/home/jensen/.local/share/code-server
ARG CODE_BIN=code-server
# Must match base image Python version (same as TARGET_PYTHON used in prep.sh)
ARG PYTHON_VERSION=3.12

# ── Shell prerequisites ────────────────────────────────────────────────────────
RUN apt-get update -qq && apt-get install -y --no-install-recommends zsh \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# ── Font ──────────────────────────────────────────────────────────────────────
# fc-cache registers fonts for server-side apps; skipped silently if fontconfig
# absent (VSCode terminal renders fonts client-side in the browser anyway).
COPY fonts/ /tmp/fonts/
RUN mkdir -p /usr/local/share/fonts/JetBrainsMonoNF \
  && cp /tmp/fonts/*.ttf /usr/local/share/fonts/JetBrainsMonoNF/ \
  && { fc-cache -fv 2>/dev/null || true; } \
  && rm -rf /tmp/fonts

# ── VSCode settings + keybindings ────────────────────────────────────────────
RUN mkdir -p "${VSCODE_USER_DATA_DIR}/Machine" \
             "${VSCODE_USER_DATA_DIR}/User" \
             "${VSCODE_USER_DATA_DIR}/extensions"
COPY config/settings.json    ${VSCODE_USER_DATA_DIR}/Machine/settings.json
COPY config/keybindings.json ${VSCODE_USER_DATA_DIR}/User/keybindings.json
RUN chown -R jensen /home/jensen/ 2>/dev/null || true

# ── Shell configuration ───────────────────────────────────────────────────────
RUN mkdir -p /home/jensen/.config/starship
COPY shell/.zshrc            /home/jensen/.zshrc
COPY shell/starship.toml     /home/jensen/.config/starship/starship.toml
RUN chown -R jensen /home/jensen/.zshrc /home/jensen/.config/starship 2>/dev/null || true

# ── VSCode extensions (offline install) ──────────────────────────────────────
COPY vsix/ /tmp/vsix/
RUN for vsix in /tmp/vsix/*.vsix; do \
      "${CODE_BIN}" --install-extension "$vsix" \
        --extensions-dir "${VSCODE_USER_DATA_DIR}/extensions" \
        --user-data-dir  "${VSCODE_USER_DATA_DIR}"; \
    done \
  && { chown -R jensen "${VSCODE_USER_DATA_DIR}" 2>/dev/null || true; } \
  && rm -rf /tmp/vsix

# ── CLI tools — system-wide so they survive persistent home PVC mounts ────────
# tools/wheels/ and tools/debs/ are subdirs; find -maxdepth 1 -type f skips them
COPY tools/ /tmp/tools/
RUN find /tmp/tools -maxdepth 1 -type f ! -name versions.lock -exec install -m 0755 {} /usr/local/bin/ \;

# ── Python wheel tools ────────────────────────────────────────────────────────
# UV_TOOL_BIN_DIR puts wrapper scripts in /usr/local/bin (world-accessible).
# UV_TOOL_DIR puts venvs in /usr/local/lib/uv/tools (not under /root).
ENV UV_TOOL_BIN_DIR=/usr/local/bin
ENV UV_TOOL_DIR=/usr/local/lib/uv/tools
ENV PATH="/usr/local/bin:$PATH"
COPY tools/wheels/ /tmp/wheels/
# marimo: installed into the global Python so extensions/plugins can find the interpreter.
# dvc: provided by base image — not installed here.
RUN python3 -m pip install --no-index --find-links /tmp/wheels marimo \
  && uv tool install --no-index --find-links /tmp/wheels --python "${PYTHON_VERSION}" 'harlequin[postgres,sqlite]' \
  && uv tool install --no-index --find-links /tmp/wheels --python "${PYTHON_VERSION}" posting \
  && rm -rf /tmp/tools /tmp/wheels
