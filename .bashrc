export EDITOR=nvim #/etc/environment
export ELECTRON_OZONE_PLATFORM_HINT=wayland

alias cdw="cd $HOME/repo/work"
alias cdp="cd $HOME/repo/personal"
alias sky='astroterm --unicode --constellation --color -i Stockholm --metadata -q'
alias tunnel="$HOME/repo/work/aws-iotplatform/scripts/db-port-forward.sh"

if ! [[ "$PATH" =~ "$HOME/.local/bin:$HOME/bin:" ]]; then
  PATH="$HOME/.local/bin:$HOME/bin:$PATH" # User specific environment
fi
export PATH

if [ -f /etc/bashrc ]; then
  . /etc/bashrc # Source global definitions
fi

if [ -d ~/.bashrc.d ]; then
  for rc in ~/.bashrc.d/*; do
    if [ -f "$rc" ]; then
      . "$rc" # User specific aliases and functions
    fi
  done
fi
unset rc

eval "$(starship init bash)"
