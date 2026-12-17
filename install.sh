#!/usr/bin/env bash
# Link this repo's dotfiles into place. Safe to re-run: correct links are left alone,
# and anything in the way is moved to a timestamped backup, never deleted.
#
#   ./install.sh       ask before each change
#   ./install.sh -y    yes to every change
#   ./install.sh -n    dry run: show what would change, change nothing
#
# Software is not installed here: on NixOS it is declared in configuration.nix.
set -euo pipefail
shopt -s nullglob

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STAMP="$(date +%Y%m%d-%H%M%S)"
YES=false
DRY=false
linked=0 kept=0 skipped=0 todo=0 result=""

while getopts "ynh" opt; do
  case $opt in
    y) YES=true ;;
    n) DRY=true ;;
    h) sed -n '2,9p' "$0" | cut -c3-; exit 0 ;;
    *) exit 2 ;;
  esac
done

if [[ $EUID -eq 0 ]]; then
  echo "[ERROR] Run this as your own user, not root (it uses sudo only for /etc/nixos)." >&2
  exit 1
fi

is_nixos() { [[ -f /etc/NIXOS ]] || grep -qs '^ID=nixos' /etc/os-release; }
pretty() { printf '%s' "${1/#"$HOME"/\~}"; }

confirm() {
  if $YES; then return 0; fi
  local answer=""
  read -r -p "[?]    $1 [y/N] " answer || true
  [[ ${answer,,} == y* ]]
}

# link SRC DEST [sudo]: make DEST a symlink to SRC. Sets $result to linked, kept or skipped.
link() {
  local src=$1 dest=$2 as=() name backup
  if [[ ${3-} == sudo ]]; then as=(sudo); fi
  name=$(pretty "$dest")
  backup="$dest.bak-$STAMP"

  if [[ -L $dest && $dest -ef $src ]]; then
    echo "[OK]   $name"
    result=kept kept=$((kept + 1))
    return 0
  fi
  if $DRY; then
    if [[ -e $dest || -L $dest ]]; then
      echo "[DRY]  would move $name to $(pretty "$backup") and link it"
    else
      echo "[DRY]  would link $name"
    fi
    result=skipped todo=$((todo + 1))
    return 0
  fi
  if [[ -e $dest || -L $dest ]]; then
    if ! confirm "$name exists. Move it to ${backup##*/} and link?"; then
      echo "[SKIP] $name"
      result=skipped skipped=$((skipped + 1))
      return 0
    fi
    "${as[@]}" mv -- "$dest" "$backup"
    echo "[BAK]  $(pretty "$backup")"
  elif ! confirm "Link $name?"; then
    echo "[SKIP] $name"
    result=skipped skipped=$((skipped + 1))
    return 0
  fi
  "${as[@]}" mkdir -p -- "${dest%/*}"
  "${as[@]}" ln -s -- "$src" "$dest"
  echo "[LINK] $name -> $(pretty "$src")"
  result=linked linked=$((linked + 1))
}

echo "== ~/.config"
for src in "$REPO"/.config/*; do
  if [[ $src != *.md ]]; then link "$src" "$HOME/.config/${src##*/}"; fi
done

echo "== ~"
for src in "$REPO"/.[!.]*; do
  case ${src##*/} in
    .git | .gitignore | .gitattributes | .github | .config | .dotfiles-root | .vagrant) ;;
    *) link "$src" "$HOME/${src##*/}" ;;
  esac
done

nixos_result=""
if is_nixos; then
  echo "== /etc/nixos"
  link "$REPO/configuration.nix" /etc/nixos/configuration.nix sudo
  nixos_result=$result
fi

echo "== ~/.bashrc.d (machine-specific aliases and settings, never committed)"
if [[ -d $HOME/.bashrc.d ]]; then
  echo "[OK]   ~/.bashrc.d"
elif $DRY; then
  echo "[DRY]  would create ~/.bashrc.d"
  todo=$((todo + 1))
else
  mkdir -m 700 -- "$HOME/.bashrc.d"
  echo "[NEW]  ~/.bashrc.d"
fi

echo
if $DRY; then
  echo "Dry run: $kept already linked, $todo to change. Nothing was changed."
else
  echo "Done: $linked linked, $kept already linked, $skipped skipped."
  if [[ $nixos_result == linked ]]; then echo "Next: sudo nixos-rebuild switch"; fi
fi
