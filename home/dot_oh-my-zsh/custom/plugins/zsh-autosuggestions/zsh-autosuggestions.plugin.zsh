# Sources the packaged plugin: Arch (/usr/share/zsh/plugins), Ubuntu apt (/usr/share), Homebrew
# (macOS, Ubuntu)
for _dots_plugin in \
  /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh \
  /usr/share/zsh-autosuggestions/zsh-autosuggestions.zsh \
  "${HOMEBREW_PREFIX:-/nonexistent}/share/zsh-autosuggestions/zsh-autosuggestions.zsh"; do
  if [[ -r "$_dots_plugin" ]]; then
    source "$_dots_plugin"
    break
  fi
done
if [[ ! -r "$_dots_plugin" ]]; then
  print -P "%F{yellow}zsh-autosuggestions not found%f"
fi
unset _dots_plugin
