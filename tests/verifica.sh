#!/usr/bin/env bash
# Verificações depois da instalação (roda como o usuário de teste, dentro do container)
set -uo pipefail
# shellcheck source=../lib/comum.sh
source ~/.local/share/lvl9/lib/comum.sh
ok=0 erro=0
modo=$(lvl9_modo)
confere() {   # confere "descrição" comando...
  local d=$1; shift
  if "$@" &>/tmp/verifica.out; then echo "  ✔ $d"; (( ok++ ))
  else echo "  ✘ $d"; sed 's/^/      /' /tmp/verifica.out | tail -5; (( erro++ )); fi
}
sem_erros() { ! grep -qiE 'erro|error|not found|não encontrad|command not found|syntax|line [0-9]+:' "$1"; }
shell_interativo() {   # abre bash -i num pty (como um terminal de verdade) e captura a saída
  script -qc "bash -i -c 'alias disco >/dev/null && type prompt-tema >/dev/null && echo SHELL_OK'" /dev/null
}

echo "== binários do lock =="
while read -r nome grupo tipo _ _ _ instala; do
  [[ -z $nome || $nome == \#* || $tipo != bin ]] && continue
  confere "$nome" bin_atualizado "$nome"
  for b in ${instala//,/ }; do confere "  /usr/local/bin/${b#*:}" test -x "/usr/local/bin/${b#*:}"; done
done < ~/.local/share/lvl9/ferramentas.tsv

echo "== sistema =="
confere "fuso America/Sao_Paulo" bash -c '[[ $(readlink -f /etc/localtime) == */America/Sao_Paulo ]]'
confere "locale pt_BR.UTF-8" bash -c 'locale -a | grep -qiE "^pt_BR\.utf-?8$"'
quer_fontes && confere "Nerd Fonts" bash -c 'fc-list | grep -q "JetBrainsMono Nerd Font" && fc-list | grep -q "CaskaydiaMono Nerd Font"'

echo "== shell =="
confere "bashrc do usuário carrega o lvl9" grep -q 'lvl9/bash/rc' ~/.bashrc
confere "bashrc do root carrega o lvl9" sudo grep -q 'lvl9/bash/rc' /root/.bashrc
shell_interativo > /tmp/shell-usuario.txt 2>&1
confere "shell interativo do usuário sem erros" bash -c 'grep -q SHELL_OK /tmp/shell-usuario.txt && ! grep -qiE "erro|command not found|syntax|: line [0-9]" /tmp/shell-usuario.txt'
script -qc "sudo -i bash -i -c 'type prompt-tema >/dev/null && echo SHELL_OK'" /dev/null > /tmp/shell-root.txt 2>&1
confere "shell interativo do root sem erros" bash -c 'grep -q SHELL_OK /tmp/shell-root.txt && ! grep -qiE "erro|command not found|syntax|: line [0-9]" /tmp/shell-root.txt'
for t in /usr/local/share/lvl9/starship/*.toml; do
  confere "tema $(basename "$t" .toml) renderiza" bash -c "STARSHIP_CONFIG=$t starship prompt >/dev/null"
done
confere "fastfetch com a config do lvl9" fastfetch -c /usr/local/share/lvl9/fastfetch.jsonc --pipe

echo "== vim, node, tmux =="
confere "node LTS via mise (usuário)" mise exec -- node --version
confere "node LTS via mise (root)" sudo -H /usr/local/bin/mise exec -- node --version
confere "vim: halcyon + :FZF + 10 plugins" bash -c 'vim -E -s -u ~/.vimrc -c "if !exists(\":FZF\") | cquit | endif" -c "if g:colors_name !=# \"halcyon\" | cquit | endif" -c "qa!" </dev/null && [[ $(ls ~/.vim/plugged | wc -l) -ge 10 ]]'
confere "vim do root: plugins" sudo bash -c '[[ $(ls /root/.vim/plugged | wc -l) -ge 10 ]]'
confere "sudo vim: coc.nvim acha o node" sudo vim -E -s -u /root/.vimrc -c 'if !executable(get(g:, "coc_node_path", "node")) | cquit | endif' -c 'qa!' </dev/null
confere "tmux.conf válido" tmux -f ~/.tmux.conf start-server \; kill-server

if [[ $modo == desktop ]]; then
  echo "== desktop =="
  if grep -qx 'LVL9_XRDP=sim' ~/.config/lvl9/escolhas; then
    confere "xrdp escolhido: xrdp + xorgxrdp" dpkg -s xrdp xorgxrdp
  else
    confere "xrdp não escolhido: resposta salva" grep -qx 'LVL9_XRDP=nao' ~/.config/lvl9/escolhas
    confere "xrdp não escolhido: nada dele instalado" bash -c 'for p in xrdp xorgxrdp; do
      dpkg-query -W -f="\${db:Status-Status}" "$p" 2>/dev/null | grep -qx installed && { echo "instalado: $p"; exit 1; }; done
      ! test -e ~/startwm.sh && ! sudo test -e /etc/polkit-1/rules.d/45-lvl9-colord.rules'
  fi
  confere "flameshot" dpkg -s flameshot
  lvl9_os
  if deb_do_lock flameshot >/dev/null; then
    confere "flameshot na versão do lock" deb_atualizado flameshot
    confere "flameshot abre" env QT_QPA_PLATFORM=offscreen flameshot --version
    confere "flameshot usa o monitor do mouse" grep -qx 'captureActiveMonitor=true' ~/.config/flameshot/flameshot.ini
  else
    confere "flameshot do apt, sem a opção que ele não conhece" bash -c '! test -e ~/.config/flameshot/flameshot.ini'
  fi
  confere "XFCE" command -v xfce4-session
  confere "ícone do tailscale no login" test -f ~/.config/autostart/lvl9-tailscale.desktop
  confere "esquema Tokyo Night do terminal" test -f /usr/share/xfce4/terminal/colorschemes/lvl9-tokyo-night.theme
  confere "ajuste do XFCE agendado para o login" test -f ~/.config/autostart/lvl9-desktop.desktop
  if grep -qx 'LVL9_XRDP=sim' ~/.config/lvl9/escolhas; then
    confere "regra polkit do colord" sudo test -f /etc/polkit-1/rules.d/45-lvl9-colord.rules
  fi
  confere "ajuste do firmware-notifier só onde o snap existe" bash -c 'u=/etc/systemd/user/snap.firmware-updater.firmware-notifier.service
    if [[ -e $u ]]; then test -f "$u.d/10-lvl9-notificacoes.conf"; else ! test -e "$u.d"; fi'
elif tem_interface_grafica; then
  echo "== outra interface (GNOME, KDE...): fontes sim, XFCE não =="
  confere "modo servidor salvo nas escolhas" grep -qx 'LVL9_MODO=servidor' ~/.config/lvl9/escolhas
  confere "XFCE, xrdp e flameshot não foram instalados" bash -c 'for p in xfce4 xfce4-session xfce4-terminal xrdp xorgxrdp flameshot; do
    dpkg-query -W -f="\${Status}" "$p" 2>/dev/null | grep -q "ok installed" && { echo "instalado: $p"; exit 1; }; done; exit 0'
  confere "sem ajuste do XFCE agendado" bash -c '! test -e ~/.config/autostart/lvl9-desktop.desktop'
  confere "lvl9 doctor confere as fontes" bash -c 'lvl9 doctor | grep -q "Nerd Fonts"'
else
  echo "== servidor: nada gráfico =="
  confere "modo servidor salvo nas escolhas" grep -qx 'LVL9_MODO=servidor' ~/.config/lvl9/escolhas
  confere "continua sem interface gráfica" bash -c 'source ~/.local/share/lvl9/lib/comum.sh; ! tem_interface_grafica'
  confere "nenhum pacote gráfico" bash -c 'for p in xserver-xorg-core xorg xfce4 xfce4-session xrdp xorgxrdp flameshot xclip fontconfig libgtk-3-0 libgtk-3-0t64 dbus-x11; do
    dpkg-query -W -f="\${Status}" "$p" 2>/dev/null | grep -q "ok installed" && { echo "instalado: $p"; exit 1; }; done; exit 0'
  confere "sem Nerd Fonts nem ajuste do XFCE" bash -c '! test -e /usr/local/share/fonts/lvl9 && ! test -e ~/.config/autostart/lvl9-desktop.desktop'
  confere "tmux sem xclip carrega limpo" bash -c 'tmux -f ~/.tmux.conf new-session -d -s t && tmux show -s copy-command | grep -qv xclip; r=$?; tmux kill-server; exit $r'
fi
echo "== serviços =="
confere "docker" command -v docker
confere "docker compose" docker compose version
confere "docker salvo como escolha própria" bash -c 'grep -q "^LVL9_GRUPOS=.*\bdocker\b" ~/.config/lvl9/escolhas && grep -qx LVL9_ESCOLHAS=2 ~/.config/lvl9/escolhas'
confere "usuário no grupo docker" bash -c 'getent group docker | grep -qw teste'
confere "tailscale" command -v tailscale

echo "== Claude Code =="
confere "claude (usuário)" ~/.local/bin/claude --version
confere "claude (root)" sudo test -x /root/.local/bin/claude
confere "statusbar no settings.json (usuário)" jq -e '.statusLine.command | test("statusline")' ~/.claude/settings.json
confere "statusbar no settings.json (root)" sudo jq -e '.statusLine.command | test("statusline")' /root/.claude/settings.json
confere "herdr (usuário e root)" bash -c 'test -x ~/.local/bin/herdr && sudo test -x /root/.local/bin/herdr'

echo "== saúde do host =="
confere "lib/saude.sh instalada para todos" test -r /usr/local/share/lvl9/lib/saude.sh
confere "avisos ligados por padrão" grep -qx 'avisos=on' ~/.config/lvl9/config
confere "resumo roda sem erro (usuário)" bash -c 'source /usr/local/share/lvl9/lib/saude.sh && saude_resumo >/dev/null'
confere "resumo roda sem erro (root)" sudo bash -c 'source /usr/local/share/lvl9/lib/saude.sh && saude_resumo >/dev/null'

echo "== comando lvl9 =="
confere "lvl9 versao" lvl9 versao
confere "lvl9 diff" lvl9 diff
# sem systemd no container a seção de serviços é pulada; o resto precisa estar 100%
confere "lvl9 doctor sem problemas" lvl9 doctor

echo "== atualizar sem nada novo não muda nada =="
cp ~/.config/lvl9/escolhas /tmp/escolhas-antes
LVL9_ATUALIZA=1 bash ~/.local/share/lvl9/install.sh > /tmp/atualiza.txt 2>&1; atualizou=$?
sed -i 's/\x1b\[[0-9;?]*[a-zA-Z]//g' /tmp/atualiza.txt
confere "segunda rodada termina sem erro" test "$atualizou" = 0
confere "diz Atualizando, não Instalando" bash -c 'grep -q "Atualizando" /tmp/atualiza.txt && ! grep -qE "Instalando|Pronto para instalar" /tmp/atualiza.txt'
confere "avisa o que já está instalado e mantém" bash -c 'grep -q "Já instalados nesta máquina" /tmp/atualiza.txt && grep -qE "tailscale .*mantido" /tmp/atualiza.txt && grep -qE "docker .*mantido" /tmp/atualiza.txt'
confere "não refaz as perguntas" bash -c 'grep -q "Suas escolhas" /tmp/atualiza.txt && ! grep -qE "Componentes|Opcionais" /tmp/atualiza.txt'
confere "as escolhas continuam as mesmas" cmp -s /tmp/escolhas-antes ~/.config/lvl9/escolhas
confere "nenhuma mudança na máquina" bash -c 'if [[ -s ~/.local/state/lvl9/mudancas ]]; then cat ~/.local/state/lvl9/mudancas; exit 1; fi; grep -q "nada mudou nesta máquina" /tmp/atualiza.txt'
confere "todos os passos: sem mudanças" bash -c '! grep -E "✔ .* [0-9]+ mudanças? ·" /tmp/atualiza.txt'

echo "== cada comando num terminal interativo =="
bash ~/.local/share/lvl9/tests/comandos.sh || (( erro++ ))

echo "RESULTADO: $ok ok, $erro erro(s)"
exit $(( erro > 0 ))
