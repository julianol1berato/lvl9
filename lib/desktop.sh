# lib/desktop.sh — ajustes do XFCE: fonte e cores do terminal, flameshot no PrintScreen.
# Usado pelo passo 80-desktop e pelo "lvl9 desktop" (que roda sozinho no próximo login).
#
# Só aplica dentro da sessão XFCE do próprio usuário: o xfconf de outro D-Bus (ex.: o
# /run/user/UID/bus, quando a sessão xrdp usa dbus-run-session) gravaria num xfconfd que
# a sessão não enxerga e que seria sobrescrito no logout.

LVL9_FONTE_TERMINAL="JetBrainsMono Nerd Font Mono 11"
LVL9_PALETA='#15161e;#f7768e;#9ece6a;#e0af68;#7aa2f7;#bb9af7;#7dcfff;#a9b1d6;#414868;#f7768e;#9ece6a;#e0af68;#7aa2f7;#bb9af7;#7dcfff;#c0caf5'

desktop_sessao_ok() {
  [[ -n ${DBUS_SESSION_BUS_ADDRESS:-} ]] && command -v xfconf-query &>/dev/null \
    && xfconf-query -c xfce4-terminal -l &>/dev/null
}

# xfconf_poe canal propriedade tipo valor → cria ou altera
xfconf_poe() {
  xfconf-query -c "$1" -p "$2" -s "$4" 2>/dev/null || xfconf-query -c "$1" -p "$2" -n -t "$3" -s "$4"
}

desktop_aplica() {
  desktop_sessao_ok || return 1
  # Terminal: Nerd Font + Tokyo Night
  xfconf_poe xfce4-terminal /font-use-system bool false
  xfconf_poe xfce4-terminal /font-name string "$LVL9_FONTE_TERMINAL"
  xfconf_poe xfce4-terminal /color-use-theme bool false
  xfconf_poe xfce4-terminal /color-foreground string '#c0caf5'
  xfconf_poe xfce4-terminal /color-background string '#1a1b26'
  xfconf_poe xfce4-terminal /color-cursor string '#c0caf5'
  xfconf_poe xfce4-terminal /color-bold-use-default bool true
  xfconf_poe xfce4-terminal /color-palette string "$LVL9_PALETA"
  # Flameshot: PrintScreen e Super+Shift+S (o Windows costuma segurar o PrintScreen no RDP)
  xfconf_poe xfce4-keyboard-shortcuts '/commands/custom/Print' string 'flameshot gui'
  xfconf_poe xfce4-keyboard-shortcuts '/commands/custom/<Super><Shift>s' string 'flameshot gui'
}

# ─── Fonte no terminal que já estava aberto ─────────────────────────
# Um programa aberto antes de as fontes serem instaladas pode continuar com a lista antiga: o
# font-name está certo, mas o terminal desenha com outra fonte e os ícones viram quadradinhos.
# Abrir outra janela não resolve, porque o xfce4-terminal usa um processo só para todas.

# desktop_familia_nerd "Nome da Fonte 11" → a família Nerd Font instalada que esse nome usa
# (falha se não for uma Nerd Font ou se ela não estiver instalada)
desktop_familia_nerd() {
  local f achada=''
  while IFS= read -r f; do
    [[ $f == *'Nerd Font'* || $f == *' NF' || $f == *' NFM' || $f == *' NFP' ]] || continue
    [[ "$1 " == "$f "* ]] && (( ${#f} > ${#achada} )) && achada=$f
  done < <(fc-list : family 2>/dev/null | tr ',' '\n')
  [[ -n $achada ]] && printf '%s\n' "$achada"
}

# Fonte que o xfce4-terminal está configurado para usar (vazio: a do sistema)
desktop_fonte_atual() {
  [[ $(xfconf-query -c xfce4-terminal -p /font-use-system 2>/dev/null) == true ]] && return 0
  xfconf-query -c xfce4-terminal -p /font-name 2>/dev/null
}

# desktop_fonte_carregada família → todo xfce4-terminal aberto deste usuário já usa a fonte?
# (sem nenhum aberto, sim: o próximo já nasce com a lista nova)
desktop_fonte_carregada() {
  local r=${LVL9_RAIZ:-} arq pid   # só os testes trocam a raiz
  arq=$(fc-match -f '%{file}' "$1" 2>/dev/null)
  [[ -n $arq ]] || return 1
  for pid in $(pgrep -u "$(id -u)" -x xfce4-terminal); do
    [[ -r $r/proc/$pid/maps ]] || continue   # fechou no meio do caminho
    # "(deleted)" é o arquivo antigo, trocado numa atualização das fontes: não conta
    awk -v a="$arq" 'index($0, a) && !/\(deleted\)$/ {ok=1} END {exit !ok}' "$r/proc/$pid/maps" || return 1
  done
}

# desktop_recarrega_fontes família [segundos] → se o terminal aberto não tem a fonte, mexe em
# ~/.local/share/fonts (o xfsettingsd vigia a pasta e manda os programas GTK relerem as fontes)
# e espera ela aparecer. Falha se não aparecer: aí só fechando todas as janelas.
desktop_recarrega_fontes() {
  local dir="$HOME/.local/share/fonts" i estado=1
  desktop_fonte_carregada "$1" && return 0
  mkdir -p "$dir"
  : > "$dir/.lvl9-recarrega"
  for (( i = 0; i < ${2:-15}; i++ )); do
    sleep 1
    if desktop_fonte_carregada "$1"; then estado=0; break; fi
  done
  rm -f "$dir/.lvl9-recarrega"
  return "$estado"
}
