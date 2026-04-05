#!/usr/bin/env bash
# prep.sh — Download all artifacts needed for the offline Docker build.
# Run this on a connected machine BEFORE running docker build.
#
# Usage: bash prep.sh
#
# Populates:
#   vsix/        — VSCode extensions (.vsix files)
#   fonts/       — JetBrainsMono Nerd Font TTFs
#   tools/       — CLI tool binaries
#   tools/wheels/ — Python wheels for marimo, harlequin, posting
set -euo pipefail

# ── NixOS / missing tools: auto-reexec via nix-shell ─────────────────────────
# unzip, bzip2, and python3 are required. On NixOS these are not available by
# default; transparently restart in nix-shell that provides them.
_MISSING=""
for _cmd in unzip bzip2; do
    command -v "$_cmd" &>/dev/null || _MISSING="$_MISSING $_cmd"
done
# python3 -m pip may not exist even if python3 does (NixOS bare python has no pip)
python3 -m pip --version &>/dev/null 2>&1 || _MISSING="$_MISSING python3-pip"
if [[ -n "$_MISSING" ]]; then
    if command -v nix-shell &>/dev/null; then
        # shellcheck disable=SC2086
        echo "==> Missing:${_MISSING} — restarting via nix-shell..." >&2
        exec nix-shell -p unzip -p bzip2 -p python3Packages.pip --run "bash \"${BASH_SOURCE[0]}\" $*"
    else
        echo "ERROR: Missing tools:${_MISSING}. Install them and ensure pip is available (apt/dnf install unzip bzip2 python3-pip)." >&2
        exit 1
    fi
fi
unset _MISSING _cmd

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

# ── Helpers ──────────────────────────────────────────────────────────────────

# Resolve latest GitHub release tag, fall back to $2 if API unreachable
gh_latest() {
    local repo="$1" fallback="${2:-}"
    local tag
    tag="$(curl -sL --retry 1 --max-time 5 \
        "https://api.github.com/repos/${repo}/releases/latest" \
        | grep -o '"tag_name": *"[^"]*"' | head -1 \
        | sed 's/.*"v\?\([^"]*\)".*/\1/')" || true
    if [[ -n "$tag" ]]; then
        echo "$tag"
    elif [[ -n "$fallback" ]]; then
        echo "  (API unreachable, using fallback ${fallback})" >&2
        echo "$fallback"
    else
        echo "ERROR: Could not resolve version for ${repo}" >&2; return 1
    fi
}

# Resolve latest GitLab release tag
gl_latest() {
    local project="$1" fallback="${2:-}"
    local encoded tag
    encoded="$(echo "$project" | sed 's|/|%2F|g')"
    tag="$(curl -sL --retry 1 --max-time 5 \
        "https://gitlab.com/api/v4/projects/${encoded}/releases" \
        | grep -o '"tag_name":"[^"]*"' | head -1 \
        | sed 's/.*"v\?\([^"]*\)".*/\1/')" || true
    if [[ -n "$tag" ]]; then
        echo "$tag"
    elif [[ -n "$fallback" ]]; then
        echo "  (API unreachable, using fallback ${fallback})" >&2
        echo "$fallback"
    else
        echo "ERROR: Could not resolve version for ${project}" >&2; return 1
    fi
}

# Fetch URL to dest; skip if dest already exists
fetch() {
    local dest="$1" url="$2"
    if [[ -f "$dest" ]]; then
        echo "  skip (exists): $(basename "$dest")"
        return 0
    fi
    echo "  downloading: $(basename "$dest")"
    curl -fSL --retry 2 -o "$dest" "$url"
}

# Skip a CLI tool install if the binary already exists in tools/
tool_exists() {
    local name="$1"
    [[ -f "tools/$name" ]] && { echo "  skip: $name"; return 0; } || return 1
}

# Download VSIX from open-vsx.org; skip if already present
download_vsix() {
    local publisher="$1" name="$2"
    local dest="vsix/${publisher}.${name}.vsix"
    [[ -f "$dest" ]] && { echo "  skip: ${publisher}.${name}"; return 0; }
    echo "  vsix: ${publisher}.${name}"
    local url
    url="$(curl -sL "https://open-vsx.org/api/${publisher}/${name}/latest" \
        | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['files']['download'])")"
    curl -fSL --retry 2 -o "$dest" "$url"
}

# Download a specific pinned version (use when latest breaks compat with the target VSCode)
download_vsix_pinned() {
    local publisher="$1" name="$2" version="$3"
    local dest="vsix/${publisher}.${name}.vsix"
    [[ -f "$dest" ]] && { echo "  skip: ${publisher}.${name}"; return 0; }
    echo "  vsix (pinned ${version}): ${publisher}.${name}"
    local url
    url="$(curl -sL "https://open-vsx.org/api/${publisher}/${name}/${version}" \
        | python3 -c "import sys,json; d=json.load(sys.stdin); print(d['files']['download'])")"
    curl -fSL --retry 2 -o "$dest" "$url"
}

# ── Versions ─────────────────────────────────────────────────────────────────
echo "==> Resolving versions..."

STARSHIP_VERSION="${STARSHIP_VERSION:-$(gh_latest starship/starship 1.24.2)}"
FZF_VERSION="${FZF_VERSION:-$(gh_latest junegunn/fzf 0.68.0)}"
BAT_VERSION="${BAT_VERSION:-$(gh_latest sharkdp/bat 0.26.1)}"
EZA_VERSION="${EZA_VERSION:-$(gh_latest eza-community/eza 0.23.4)}"
RIPGREP_VERSION="${RIPGREP_VERSION:-$(gh_latest BurntSushi/ripgrep 15.1.0)}"
FD_VERSION="${FD_VERSION:-$(gh_latest sharkdp/fd 10.3.0)}"
ZOXIDE_VERSION="${ZOXIDE_VERSION:-$(gh_latest ajeetdsouza/zoxide 0.9.9)}"
LAZYGIT_VERSION="${LAZYGIT_VERSION:-$(gh_latest jesseduffield/lazygit 0.59.0)}"
DELTA_VERSION="${DELTA_VERSION:-$(gh_latest dandavison/delta 0.18.2)}"
UV_VERSION="${UV_VERSION:-$(gh_latest astral-sh/uv 0.10.7)}"
GLAB_VERSION="${GLAB_VERSION:-$(gl_latest gitlab-org/cli 1.86.0)}"
JFROG_CLI_VERSION="${JFROG_CLI_VERSION:-2.72.2}"
OC_VERSION="${OC_VERSION:-4.17}"
K9S_VERSION="${K9S_VERSION:-$(gh_latest derailed/k9s 0.40.5)}"
HELM_VERSION="${HELM_VERSION:-$(gh_latest helm/helm 4.1.1)}"
LAZYDOCKER_VERSION="${LAZYDOCKER_VERSION:-$(gh_latest jesseduffield/lazydocker 0.24.4)}"
BTOP_VERSION="${BTOP_VERSION:-$(gh_latest aristocratos/btop 1.4.0)}"
LNAV_VERSION="${LNAV_VERSION:-$(gh_latest tstack/lnav 0.12.0)}"
GLOW_VERSION="${GLOW_VERSION:-$(gh_latest charmbracelet/glow 2.0.0)}"
YAZI_VERSION="${YAZI_VERSION:-$(gh_latest sxyazi/yazi 26.1.22)}"
MC_VERSION="${MC_VERSION:-$(gh_latest minio/mc RELEASE.2025-08-13T08-35-41Z)}"
FASTFETCH_VERSION="${FASTFETCH_VERSION:-$(gh_latest fastfetch-cli/fastfetch 2.59.0)}"
OPENCODE_VERSION="${OPENCODE_VERSION:-$(gh_latest sst/opencode 1.3.2)}"
PODMAN_VERSION="${PODMAN_VERSION:-$(gh_latest containers/podman 5.8.1)}"
NERD_FONTS_VERSION="${NERD_FONTS_VERSION:-$(gh_latest ryanoasis/nerd-fonts 3.3.0)}"
# Target Python version for wheel downloads — must match the base image's Python.
# Override with: TARGET_PYTHON=3.11 bash prep.sh
TARGET_PYTHON="${TARGET_PYTHON:-3.12}"

echo ""
echo "Versions:"
for v in STARSHIP FZF BAT EZA RIPGREP FD ZOXIDE LAZYGIT DELTA UV GLAB JFROG_CLI OC K9S HELM LAZYDOCKER BTOP LNAV GLOW YAZI MC FASTFETCH OPENCODE PODMAN NERD_FONTS; do
    var="${v}_VERSION"
    printf "  %-16s %s\n" "$v" "${!var}"
done
printf "  %-16s %s\n" "TARGET_PYTHON" "${TARGET_PYTHON}"
echo ""

# ── Directories ───────────────────────────────────────────────────────────────
mkdir -p vsix fonts tools/wheels
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# ── VSIXes ────────────────────────────────────────────────────────────────────
echo "==> VSIXes"
download_vsix eamodio gitlens
download_vsix charliermarsh ruff
download_vsix ms-python python
# Note: vscode-pylance is not on open-vsx.org (Microsoft proprietary).
# If your RunAI image uses Microsoft's vscode-server binary (not code-server),
# download Pylance manually from marketplace.visualstudio.com and add it to vsix/.
download_vsix detachhead basedpyright
# errorlens 3.26.0 pinned — 3.27.0+ requires VSCode ^1.107.0
download_vsix_pinned usernamehw errorlens 3.26.0
download_vsix oderwat indent-rainbow
download_vsix streetsidesoftware code-spell-checker
# Themes
download_vsix catppuccin catppuccin-vsc
download_vsix catppuccin catppuccin-vsc-icons
download_vsix jdinhlife gruvbox
download_vsix sainnhe everforest
download_vsix enkia tokyo-night
download_vsix redhat vscode-yaml
download_vsix tamasfe even-better-toml
download_vsix mechatroner rainbow-csv
download_vsix ms-toolsai jupyter
# vscode-jupyter-renderers: not on open-vsx (Microsoft-only); plot rendering
# is bundled into ms-toolsai.jupyter in modern versions — no separate install needed.
download_vsix marimo-team vscode-marimo
download_vsix lakefs lakefs-dvc
download_vsix ms-toolsai vscode-jupyter-powertoys
download_vsix njpwerner autodocstring
download_vsix mhutchie git-graph

# ── JetBrainsMono Nerd Font ───────────────────────────────────────────────────
echo "==> JetBrainsMono Nerd Font v${NERD_FONTS_VERSION}"
if [[ -z "$(ls fonts/*.ttf 2>/dev/null)" ]]; then
    curl -fSL --retry 2 -o "$TMP/JetBrainsMono.zip" \
        "https://github.com/ryanoasis/nerd-fonts/releases/download/v${NERD_FONTS_VERSION}/JetBrainsMono.zip"
    unzip -q "$TMP/JetBrainsMono.zip" "*.ttf" -d fonts/
    echo "  extracted $(ls fonts/*.ttf | wc -l) TTF files"
else
    echo "  skip (fonts/ already populated)"
fi

# ── CLI binaries ──────────────────────────────────────────────────────────────
echo "==> CLI tools"

# starship
tool_exists starship || {
    fetch "$TMP/starship.tar.gz" \
        "https://github.com/starship/starship/releases/download/v${STARSHIP_VERSION}/starship-x86_64-unknown-linux-gnu.tar.gz"
    tar -xzf "$TMP/starship.tar.gz" -C "$TMP" && cp "$TMP/starship" tools/starship
}

# fzf
tool_exists fzf || {
    fetch "$TMP/fzf.tar.gz" \
        "https://github.com/junegunn/fzf/releases/download/v${FZF_VERSION}/fzf-${FZF_VERSION}-linux_amd64.tar.gz"
    tar -xzf "$TMP/fzf.tar.gz" -C "$TMP" && cp "$TMP/fzf" tools/fzf
}

# bat
tool_exists bat || {
    fetch "$TMP/bat.tar.gz" \
        "https://github.com/sharkdp/bat/releases/download/v${BAT_VERSION}/bat-v${BAT_VERSION}-x86_64-unknown-linux-gnu.tar.gz"
    mkdir -p "$TMP/bat_out" && tar -xzf "$TMP/bat.tar.gz" -C "$TMP/bat_out" --strip-components=1
    cp "$TMP/bat_out/bat" tools/bat
}

# eza
tool_exists eza || {
    fetch "$TMP/eza.tar.gz" \
        "https://github.com/eza-community/eza/releases/download/v${EZA_VERSION}/eza_x86_64-unknown-linux-gnu.tar.gz"
    tar -xzf "$TMP/eza.tar.gz" -C "$TMP" && cp "$TMP/eza" tools/eza
}

# ripgrep
tool_exists rg || {
    fetch "$TMP/rg.tar.gz" \
        "https://github.com/BurntSushi/ripgrep/releases/download/${RIPGREP_VERSION}/ripgrep-${RIPGREP_VERSION}-x86_64-unknown-linux-musl.tar.gz"
    mkdir -p "$TMP/rg_out" && tar -xzf "$TMP/rg.tar.gz" -C "$TMP/rg_out" --strip-components=1
    cp "$TMP/rg_out/rg" tools/rg
}

# fd
tool_exists fd || {
    fetch "$TMP/fd.tar.gz" \
        "https://github.com/sharkdp/fd/releases/download/v${FD_VERSION}/fd-v${FD_VERSION}-x86_64-unknown-linux-gnu.tar.gz"
    mkdir -p "$TMP/fd_out" && tar -xzf "$TMP/fd.tar.gz" -C "$TMP/fd_out" --strip-components=1
    cp "$TMP/fd_out/fd" tools/fd
}

# zoxide
tool_exists zoxide || {
    fetch "$TMP/zoxide.tar.gz" \
        "https://github.com/ajeetdsouza/zoxide/releases/download/v${ZOXIDE_VERSION}/zoxide-${ZOXIDE_VERSION}-x86_64-unknown-linux-musl.tar.gz"
    tar -xzf "$TMP/zoxide.tar.gz" -C "$TMP" && cp "$TMP/zoxide" tools/zoxide
}

# lazygit
tool_exists lazygit || {
    fetch "$TMP/lazygit.tar.gz" \
        "https://github.com/jesseduffield/lazygit/releases/download/v${LAZYGIT_VERSION}/lazygit_${LAZYGIT_VERSION}_Linux_x86_64.tar.gz"
    tar -xzf "$TMP/lazygit.tar.gz" -C "$TMP" && cp "$TMP/lazygit" tools/lazygit
}

# delta
tool_exists delta || {
    fetch "$TMP/delta.tar.gz" \
        "https://github.com/dandavison/delta/releases/download/${DELTA_VERSION}/delta-${DELTA_VERSION}-x86_64-unknown-linux-gnu.tar.gz"
    mkdir -p "$TMP/delta_out" && tar -xzf "$TMP/delta.tar.gz" -C "$TMP/delta_out" --strip-components=1
    cp "$TMP/delta_out/delta" tools/delta
}

# uv + uvx
tool_exists uv || {
    fetch "$TMP/uv.tar.gz" \
        "https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/uv-x86_64-unknown-linux-gnu.tar.gz"
    mkdir -p "$TMP/uv_out" && tar -xzf "$TMP/uv.tar.gz" -C "$TMP/uv_out" --strip-components=1
    cp "$TMP/uv_out/uv"  tools/uv
    cp "$TMP/uv_out/uvx" tools/uvx
}

# glab
tool_exists glab || {
    fetch "$TMP/glab.tar.gz" \
        "https://gitlab.com/gitlab-org/cli/-/releases/v${GLAB_VERSION}/downloads/glab_${GLAB_VERSION}_linux_amd64.tar.gz"
    mkdir -p "$TMP/glab_out" && tar -xzf "$TMP/glab.tar.gz" -C "$TMP/glab_out"
    cp "$TMP/glab_out/bin/glab" tools/glab
}

# jfrog cli
tool_exists jf || fetch "tools/jf" \
    "https://releases.jfrog.io/artifactory/jfrog-cli/v2-jf/${JFROG_CLI_VERSION}/jfrog-cli-linux-amd64/jf"

# oc + kubectl (openshift client)
tool_exists oc || {
    fetch "$TMP/oc.tar.gz" \
        "https://mirror.openshift.com/pub/openshift-v4/clients/ocp/stable-${OC_VERSION}/openshift-client-linux.tar.gz"
    mkdir -p "$TMP/oc_out" && tar -xzf "$TMP/oc.tar.gz" -C "$TMP/oc_out"
    cp "$TMP/oc_out/oc" tools/oc
    if [[ -f "$TMP/oc_out/kubectl" ]]; then
        cp "$TMP/oc_out/kubectl" tools/kubectl
    else
        echo "  warning: kubectl not found in oc tarball (older OC version?)" >&2
    fi
}

# k9s
tool_exists k9s || {
    fetch "$TMP/k9s.tar.gz" \
        "https://github.com/derailed/k9s/releases/download/v${K9S_VERSION}/k9s_linux_amd64.tar.gz"
    tar -xzf "$TMP/k9s.tar.gz" -C "$TMP" && cp "$TMP/k9s" tools/k9s
}

# helm
tool_exists helm || {
    fetch "$TMP/helm.tar.gz" \
        "https://get.helm.sh/helm-v${HELM_VERSION}-linux-amd64.tar.gz"
    mkdir -p "$TMP/helm_out" && tar -xzf "$TMP/helm.tar.gz" -C "$TMP/helm_out" --strip-components=1
    cp "$TMP/helm_out/helm" tools/helm
}

# lazydocker
tool_exists lazydocker || {
    fetch "$TMP/lazydocker.tar.gz" \
        "https://github.com/jesseduffield/lazydocker/releases/download/v${LAZYDOCKER_VERSION}/lazydocker_${LAZYDOCKER_VERSION}_Linux_x86_64.tar.gz"
    tar -xzf "$TMP/lazydocker.tar.gz" -C "$TMP" && cp "$TMP/lazydocker" tools/lazydocker
}

# btop
tool_exists btop || {
    fetch "$TMP/btop.tbz" \
        "https://github.com/aristocratos/btop/releases/download/v${BTOP_VERSION}/btop-x86_64-unknown-linux-musl.tbz"
    mkdir -p "$TMP/btop_out" && tar -xjf "$TMP/btop.tbz" -C "$TMP/btop_out"
    cp "$TMP/btop_out/btop/bin/btop" tools/btop
}

# lnav
tool_exists lnav || {
    fetch "$TMP/lnav.zip" \
        "https://github.com/tstack/lnav/releases/download/v${LNAV_VERSION}/lnav-${LNAV_VERSION}-linux-musl-x86_64.zip"
    unzip -qo "$TMP/lnav.zip" -d "$TMP/lnav_out"
    cp "$TMP/lnav_out/lnav-${LNAV_VERSION}/lnav" tools/lnav
}

# glow
tool_exists glow || {
    fetch "$TMP/glow.tar.gz" \
        "https://github.com/charmbracelet/glow/releases/download/v${GLOW_VERSION}/glow_${GLOW_VERSION}_Linux_x86_64.tar.gz"
    mkdir -p "$TMP/glow_out" && tar -xzf "$TMP/glow.tar.gz" -C "$TMP/glow_out" --strip-components=1
    cp "$TMP/glow_out/glow" tools/glow
}

# yazi + ya
tool_exists yazi || {
    fetch "$TMP/yazi.zip" \
        "https://github.com/sxyazi/yazi/releases/download/v${YAZI_VERSION}/yazi-x86_64-unknown-linux-gnu.zip"
    unzip -qo "$TMP/yazi.zip" -d "$TMP/yazi_out"
    cp "$TMP/yazi_out/yazi-x86_64-unknown-linux-gnu/yazi" tools/yazi
    cp "$TMP/yazi_out/yazi-x86_64-unknown-linux-gnu/ya"   tools/ya
}

# mc (MinIO client)
tool_exists mc || fetch "tools/mc" \
    "https://dl.min.io/client/mc/release/linux-amd64/archive/mc.${MC_VERSION}"

# fastfetch
tool_exists fastfetch || {
    fetch "$TMP/fastfetch.tar.gz" \
        "https://github.com/fastfetch-cli/fastfetch/releases/download/${FASTFETCH_VERSION}/fastfetch-linux-amd64.tar.gz"
    mkdir -p "$TMP/fastfetch_out" && tar -xzf "$TMP/fastfetch.tar.gz" -C "$TMP/fastfetch_out"
    cp "$TMP/fastfetch_out/fastfetch-linux-amd64/usr/bin/fastfetch" tools/fastfetch
}

# opencode (Bun-compiled CLI; tarball contains single binary at root)
tool_exists opencode || {
    fetch "$TMP/opencode.tar.gz" \
        "https://github.com/sst/opencode/releases/download/v${OPENCODE_VERSION}/opencode-linux-x64.tar.gz"
    tar -xzf "$TMP/opencode.tar.gz" -C "$TMP" && cp "$TMP/opencode" tools/opencode
}

# podman (remote static binary — single binary, no daemon needed)
tool_exists podman || {
    fetch "$TMP/podman.tar.gz" \
        "https://github.com/containers/podman/releases/download/v${PODMAN_VERSION}/podman-remote-static-linux_amd64.tar.gz"
    tar -xzf "$TMP/podman.tar.gz" -C "$TMP"
    cp "$TMP/bin/podman-remote-static-linux_amd64" tools/podman
}

# Make all tools executable
chmod +x tools/* 2>/dev/null || true

# ── Python wheels ─────────────────────────────────────────────────────────────
# Download for TARGET_PYTHON / manylinux x86_64 — must match the container's Python.
# Wipe wheels/ first so stale wheels from a different Python version don't linger.
echo "==> Python wheels (target: Python ${TARGET_PYTHON}, manylinux x86_64)"
rm -rf tools/wheels && mkdir -p tools/wheels
_PIP_FLAGS="--dest tools/wheels --python-version ${TARGET_PYTHON} --platform manylinux2014_x86_64 --only-binary :all:"

echo "  marimo"
python3 -m pip download $_PIP_FLAGS marimo

echo "  harlequin[postgres,sqlite]"
python3 -m pip download $_PIP_FLAGS 'harlequin[postgres,sqlite]'

echo "  posting"
python3 -m pip download $_PIP_FLAGS posting
# dvc: installed in base image — no wheels needed here
unset _PIP_FLAGS

# ── Write versions.lock ───────────────────────────────────────────────────────
cat > tools/versions.lock <<EOF
# Generated by prep.sh on $(date -u +%Y-%m-%dT%H:%M:%SZ)
starship        ${STARSHIP_VERSION}
fzf             ${FZF_VERSION}
bat             ${BAT_VERSION}
eza             ${EZA_VERSION}
ripgrep         ${RIPGREP_VERSION}
fd              ${FD_VERSION}
zoxide          ${ZOXIDE_VERSION}
lazygit         ${LAZYGIT_VERSION}
delta           ${DELTA_VERSION}
uv              ${UV_VERSION}
glab            ${GLAB_VERSION}
jfrog-cli       ${JFROG_CLI_VERSION}
oc              ${OC_VERSION}
k9s             ${K9S_VERSION}
helm            ${HELM_VERSION}
lazydocker      ${LAZYDOCKER_VERSION}
btop            ${BTOP_VERSION}
lnav            ${LNAV_VERSION}
glow            ${GLOW_VERSION}
yazi            ${YAZI_VERSION}
mc              ${MC_VERSION}
fastfetch       ${FASTFETCH_VERSION}
opencode        ${OPENCODE_VERSION}
nerd-fonts      ${NERD_FONTS_VERSION}
EOF

# ── Summary ───────────────────────────────────────────────────────────────────
echo ""
echo "==> Summary"
echo "  VSIXes:  $(ls vsix/*.vsix 2>/dev/null | wc -l) files"
echo "  Fonts:   $(ls fonts/*.ttf 2>/dev/null | wc -l) TTF files"
echo "  Tools:   $(find tools -maxdepth 1 -type f ! -name versions.lock | wc -l) binaries"
echo "  Wheels:  $(ls tools/wheels/*.whl 2>/dev/null | wc -l) wheel files"
echo ""
echo "Next: docker build -f Dockerfile.vim (or Dockerfile.std) \\"
echo "        --build-arg VSCODE_USER_DATA_DIR=/home/jensen/FILL_IN \\"
echo "        --build-arg CODE_BIN=code-server \\"
echo "        --build-arg PYTHON_VERSION=3.12 \\"
echo "        -t your-image:tag ."
