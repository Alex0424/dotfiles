#!/usr/bin/env bash

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS_YAML="$SCRIPT_DIR/../tools.yaml"

# Bump when a newer Kubernetes package stream is wanted
K8S_STREAM="v1.33"

ARCH="$(dpkg --print-architecture)"

echo "[INFO] Ubuntu/Mint environment setup starting..."

if ! command -v apt-get &>/dev/null; then
  echo "[ERROR] apt-get not found - this script targets Ubuntu/Linux Mint"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

check_bin() {
  command -v "$1" &>/dev/null
}

check_deb() {
  dpkg-query -W -f='${Status}' "$1" 2>/dev/null | grep -q "ok installed"
}

# Linux Mint maps itself onto an Ubuntu base; the Ubuntu codename/version is
# what third-party apt repos expect.
ubuntu_codename() {
  # shellcheck disable=SC1091
  . /etc/os-release
  echo "${UBUNTU_CODENAME:-${VERSION_CODENAME:-}}"
}

ubuntu_version() {
  case "$(ubuntu_codename)" in
    jammy)     echo "22.04" ;;
    noble)     echo "24.04" ;;
    plucky)    echo "25.04" ;;
    questing)  echo "25.10" ;;
    *)         echo "" ;;
  esac
}

sudo install -d -m 0755 /etc/apt/keyrings

echo "[INFO] Add VS Code repo"
curl -fsSL https://packages.microsoft.com/keys/microsoft.asc \
  | sudo gpg --dearmor --yes -o /etc/apt/keyrings/microsoft.gpg
echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/repos/code stable main" \
  | sudo tee /etc/apt/sources.list.d/vscode.list >/dev/null

echo "[INFO] Add Microsoft .NET repo"
MS_UBUNTU_VERSION="$(ubuntu_version)"
if [[ -n "$MS_UBUNTU_VERSION" ]]; then
  echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/microsoft.gpg] https://packages.microsoft.com/ubuntu/$MS_UBUNTU_VERSION/prod $(ubuntu_codename) main" \
    | sudo tee /etc/apt/sources.list.d/microsoft-prod.list >/dev/null
else
  echo "[WARN] Unknown Ubuntu base '$(ubuntu_codename)' - skipping .NET repo (dotnet-sdk may be unavailable)"
fi

echo "[INFO] Add Kubernetes repo for kubectl"
curl -fsSL "https://pkgs.k8s.io/core:/stable:/$K8S_STREAM/deb/Release.key" \
  | sudo gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] https://pkgs.k8s.io/core:/stable:/$K8S_STREAM/deb/ /" \
  | sudo tee /etc/apt/sources.list.d/kubernetes.list >/dev/null

echo "[INFO] Add Helm repo"
curl -fsSL https://baltocdn.com/helm/signing.asc \
  | sudo gpg --dearmor --yes -o /etc/apt/keyrings/helm.gpg
echo "deb [arch=$ARCH signed-by=/etc/apt/keyrings/helm.gpg] https://baltocdn.com/helm/stable/debian/ all main" \
  | sudo tee /etc/apt/sources.list.d/helm-stable-debian.list >/dev/null

# Mint ships a pin file that blocks snapd; Postman is only packaged as a snap.
if [[ -f /etc/apt/preferences.d/nosnap.pref ]]; then
  echo "[INFO] Removing Mint's nosnap pin to allow snapd"
  sudo mv /etc/apt/preferences.d/nosnap.pref /etc/apt/preferences.d/nosnap.pref.disabled
fi

sudo apt-get update

sudo apt-get install -y ca-certificates gnupg snapd yq

sudo snap install postman

install() {
  echo "[INSTALL] $1"
  sudo apt-get install -y "$1"
}

install_if_missing() {
  name="$1"
  bin="$2"
  pkg="$3"

  if check_bin "$bin"; then
    if check_deb "$pkg"; then
      echo "[OK] $name (deb native)"
    else
      echo "[OK] $name (non-deb source)"
    fi
    return 0
  fi

  # Some packages ship no binary on PATH (e.g. docker compose cli plugin)
  if check_deb "$pkg"; then
    echo "[OK] $name ($pkg installed, no '$bin' on PATH)"
    return 0
  fi

  echo "[MISSING] $name -> installing..."
  install "$pkg"
}

# Not packaged for apt - installed from upstream so the yaml loop finds the bin
if ! check_bin starship; then
  echo "[INFO] Installing Starship from upstream"
  curl -fsSL https://starship.rs/install.sh | sh -s -- -y
fi

if ! check_bin k9s; then
  echo "[INFO] Installing K9S from upstream release"
  K9S_DEB="$(mktemp --suffix=.deb)"
  curl -fsSL -o "$K9S_DEB" "https://github.com/derailed/k9s/releases/latest/download/k9s_linux_$ARCH.deb"
  sudo apt-get install -y "$K9S_DEB"
  rm -f "$K9S_DEB"
fi

data=$(yq -r '
  .tools[][]
  | [.name, .bin, .pkg]
  | @tsv
' "$TOOLS_YAML")

while IFS=$'\t' read -r name bin pkg; do
  install_if_missing "$name" "$bin" "$pkg"
done <<< "$data"

# AI Install via NPM
sudo npm install -g @github/copilot || true
sudo npm install -g @google/gemini-cli || true
sudo npm install -g @anthropic-ai/claude-code || true

if fc-list | grep -qi "JetBrainsMono Nerd"; then
  echo "[OK] Nerd Font already installed"
else
  echo "[INFO] Installing Nerd Font..."
  FONT_DIR="$HOME/.local/share/fonts"
  mkdir -p "$FONT_DIR"
  cd "$FONT_DIR"
  curl -LO https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.zip
  unzip -o JetBrainsMono.zip
  rm -f JetBrainsMono.zip
  fc-cache -fv
fi

echo "[INFO] Installing Google Fonts..."
sudo apt-get install -y fonts-noto-core fonts-noto-color-emoji

echo "[INFO] Enable virtualization service for $USER"
sudo systemctl enable --now libvirtd
sudo usermod -aG libvirt "$USER"

echo "[DONE] Setup complete."
