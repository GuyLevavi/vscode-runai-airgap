# Applying changes to an existing repo

This tarball contains all source files plus the new/changed VSIXes.
`fonts/` and `tools/` are not included — those already exist in your repo and are unchanged.

```bash
cd /path/to/your-repo
tar -xzf /path/to/vscode-inject-source.tar.gz

# Remove the old extensions that were replaced or dropped:
rm -f vsix/vscodevim.vim.vsix
rm -f vsix/VSpaceCode.whichkey.vsix
rm -f vsix/usernamehw.errorlens.vsix
rm -f vsix/ms-python.mypy-type-checker.vsix
```

---

## What changed and why

### `config/settings.json`
Replaces `config/std/settings.json`. The `config/vim/` and `config/std/` dirs are gone —
single flat `config/` now. Update your Dockerfile COPY paths accordingly (see below).

| Setting | Old | New | Why |
|---|---|---|---|
| `editor.glyphMargin` | `false` | `true` | breakpoints were invisible |
| `editor.formatOnSave` | global `true` | **removed** | caused Ruff "cannot format Python files" — fires before Ruff LSP initializes |
| `[json/yaml/toml]` blocks | missing | added | per-language formatters with formatOnSave |
| `yaml.schemas` | `{"kubernetes": "*.yaml"}` | `{}` | don't assume k8s for every YAML |
| `marimo.marimoPath` | `/root/.local/bin/marimo` | `/usr/local/bin/marimo` | uv tools path fix |
| `dvc.dvcPath` | `/root/.local/bin/dvc` | `/usr/local/bin/dvc` | same |
| `terminal.integrated.env.linux` | added `/root/.local/bin` to PATH | **removed** | unnecessary after UV fix |
| `terminal.integrated.defaultProfile.linux` | missing | `"zsh"` | use zsh in terminal |
| `python.analysis.*` / mypy | mypy type checker | `basedpyright.analysis.*` | replaced mypy with basedpyright |
| `editor.tokenColorCustomizations "[*]"` | missing | added | no italics across all themes |

Available themes (change `workbench.colorTheme`):
- `Catppuccin Mocha` (default)
- `Gruvbox Dark Hard`
- `Everforest Dark`
- `Tokyo Night` / `Tokyo Night Storm` / `Tokyo Night Moon`

---

### `Dockerfile`
Replaces `Dockerfile.std`. `Dockerfile.vim` is gone.

**Critical additions** — add before the `uv tool install` block:

```dockerfile
# Install zsh (for starship prompt in terminal)
RUN apt-get update -qq && apt-get install -y --no-install-recommends zsh \
  && apt-get clean && rm -rf /var/lib/apt/lists/*

# uv tool install as root → wrappers land in /usr/local/bin, accessible to jensen
ENV UV_TOOL_BIN_DIR=/usr/local/bin
ENV UV_TOOL_DIR=/usr/local/lib/uv/tools
```

**Update COPY paths** (if your Dockerfile still references `config/std/`):
```dockerfile
# Old:
COPY config/std/settings.json    ${VSCODE_USER_DATA_DIR}/Machine/settings.json
COPY config/std/keybindings.json ${VSCODE_USER_DATA_DIR}/User/keybindings.json

# New:
COPY config/settings.json    ${VSCODE_USER_DATA_DIR}/Machine/settings.json
COPY config/keybindings.json ${VSCODE_USER_DATA_DIR}/User/keybindings.json
```

**Shell config** — copy directly to jensen (no intermediate root copy):
```dockerfile
RUN mkdir -p /home/jensen/.config/starship
COPY shell/.zshrc            /home/jensen/.zshrc
COPY shell/starship.toml     /home/jensen/.config/starship/starship.toml
RUN chown -R jensen /home/jensen/.zshrc /home/jensen/.config/starship 2>/dev/null || true
```

---

### `prep.sh`
Extension list changes only — run on a connected machine to re-download changed VSIXes.

**Remove:**
```bash
download_vsix vscodevim vim
download_vsix VSpaceCode whichkey
download_vsix usernamehw errorlens      # incompatible with VSCode 1.103.2
download_vsix ms-python mypy-type-checker
```

**Add:**
```bash
download_vsix detachhead basedpyright
download_vsix jdinhlife gruvbox
download_vsix sainnhe everforest
download_vsix enkia tokyo-night
```

After editing, run `bash prep.sh` — existing artifacts are skipped, only new ones download.
