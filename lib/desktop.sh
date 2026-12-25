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

# desktop_aplica [agora] → "agora" troca a fonte mesmo com um terminal aberto
desktop_aplica() {
  desktop_sessao_ok || return 1
  # Terminal: Nerd Font + Tokyo Night
  desktop_fonte "${1:-}"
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

# ─── Fonte do terminal ──────────────────────────────────────────────
# Um terminal aberto antes de as fontes serem instaladas não sabe desenhar com elas: trocar a
# fonte dele na hora embaralha as letras ou enche a tela de quadradinhos, e todas as janelas do
# xfce4-terminal são um processo só. Então ele fica como está, legível, e a troca acontece
# sozinha quando a última janela fechar. Se a sessão acabar antes, vale no próximo login.
LVL9_FONTE_PENDENTE="$HOME/.local/state/lvl9/fonte-ao-reabrir"

# Fonte que o xfce4-terminal está configurado para usar (vazio: a do sistema)
desktop_fonte_atual() {
  [[ $(xfconf-query -c xfce4-terminal -p /font-use-system 2>/dev/null) == true ]] && return 0
  xfconf-query -c xfce4-terminal -p /font-name 2>/dev/null
}

# desktop_fonte [agora] → troca a fonte, ou deixa a troca marcada se há um terminal aberto
desktop_fonte() {
  local pids
  if [[ ${1:-} != agora && $(desktop_fonte_atual) != "$LVL9_FONTE_TERMINAL" ]]; then
    pids=$(pgrep -u "$(id -u)" -x xfce4-terminal | tr '\n' ' ')
    if [[ -n $pids ]]; then
      mkdir -p "${LVL9_FONTE_PENDENTE%/*}"
      : > "$LVL9_FONTE_PENDENTE"
      desktop_espera_terminal "$pids"
      return 0
    fi
  fi
  xfconf_poe xfce4-terminal /font-use-system bool false
  xfconf_poe xfce4-terminal /font-name string "$LVL9_FONTE_TERMINAL"
  rm -f "$LVL9_FONTE_PENDENTE"
}

# Espera, fora do terminal, os processos dados fecharem e então aplica
desktop_espera_terminal() {
  # shellcheck disable=SC2016
  setsid -f bash -c 'for p in $1; do while [[ -d /proc/$p ]]; do sleep 0.3; done; done
    exec lvl9 desktop agora' _ "$1" </dev/null &>/dev/null
}

# Janela nova, em um processo separado, que já nasce com a fonte (a que está aberta não muda)
desktop_abre_terminal() {
  [[ -n ${DISPLAY:-} ]] && command -v xfce4-terminal &>/dev/null || return 1
  setsid -f xfce4-terminal --disable-server --font="$LVL9_FONTE_TERMINAL" \
    --working-directory="$HOME" </dev/null &>/dev/null
}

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

# ─── Flameshot ──────────────────────────────────────────────────────
# A partir do 14 ele captura um monitor por vez e pergunta qual. Com captureActiveMonitor, usa
# direto o monitor onde está o mouse. É só o padrão: se a opção já está no arquivo (também como
# false), vale a escolha da pessoa. O 13.x não conhece a opção e acusaria erro na configuração.
flameshot_config() {
  local ini="$HOME/.config/flameshot/flameshot.ini"
  grep -qs '^captureActiveMonitor=' "$ini" && return 0
  mkdir -p "${ini%/*}"
  if grep -qs '^\[General\]' "$ini"; then
    faz_backup "$ini"
    sed -i '/^\[General\]/a captureActiveMonitor=true' "$ini"
  else
    printf '[General]\ncaptureActiveMonitor=true\n' >> "$ini"
  fi
  mudou "flameshot: captura o monitor onde está o mouse"
}

# ─── Tailscale ──────────────────────────────────────────────────────
# Operador: sem isso o menu do ícone só mostra o estado; conectar, desconectar e trocar o exit
# node pediriam root. Se outro usuário da máquina já é o operador, continua sendo.
tailscale_operador() {
  local prefs atual
  [[ $USER != root ]] || return 0
  if ! prefs=$(tailscale debug prefs 2>/dev/null); then
    info "tailscaled parado: o operador fica para a próxima atualização"; return 0
  fi
  atual=$(jq -r '.OperatorUser // ""' <<< "$prefs")
  if [[ -n $atual ]]; then info "operador do tailscale: $atual"; return 0; fi
  if como_root tailscale set --operator="$USER"; then mudou "tailscale: $USER controla sem sudo"
  else aviso "sem operador; depois rode: sudo tailscale set --operator=$USER"; fi
}

# Ícone oficial (tailscale systray) na bandeja do painel: abre em todo login e, com a sessão
# XFCE aberta, agora também. Quem o desligou em Sessão e inicialização continua sem ele.
tailscale_bandeja() {
  local auto="$HOME/.config/autostart/lvl9-tailscale.desktop"
  # não sai com erro num tailscale antigo: mostra a ajuda geral, sem o subcomando
  if [[ $(tailscale systray --help 2>&1) != *'tailscale systray'* ]]; then
    aviso "este tailscale não tem o ícone da bandeja; atualize com: sudo tailscale update"; return 0
  fi
  if grep -qs '^Hidden=true' "$auto"; then info "ícone do tailscale desligado por você"; return 0; fi
  copia config/xfce/lvl9-tailscale.desktop "$auto"
  if [[ -n ${DISPLAY:-} ]] && desktop_sessao_ok && ! tailscale_bandeja_aberta; then
    setsid -f tailscale systray </dev/null &>/dev/null
    info "ícone do tailscale aberto ao lado do relógio"
  fi
}
tailscale_bandeja_aberta() { pgrep -u "$(id -u)" -f '^([^ ]*/)?tailscale systray' >/dev/null; }
