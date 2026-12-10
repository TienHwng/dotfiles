# Sources the packaged plugin: Arch (/usr/share/zsh/plugins), Ubuntu apt (/usr/share), Homebrew
# (macOS, Ubuntu)
for _dots_plugin in \
  /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  /usr/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh \
  "${HOMEBREW_PREFIX:-/nonexistent}/share/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh"; do
  if [[ -r "$_dots_plugin" ]]; then
    source "$_dots_plugin"
    break
  fi
done
if [[ ! -r "$_dots_plugin" ]]; then
  print -P "%F{yellow}zsh-syntax-highlighting not found%f"
fi
unset _dots_plugin
