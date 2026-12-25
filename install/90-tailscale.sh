# Tailscale pelo instalador oficial (adiciona o repositório apt assinado da Tailscale)
# e, no desktop, o ícone dele ao lado do relógio
executa() {
  if tem tailscale; then
    info "tailscale já instalado: $(tailscale version | head -1)"
  else
    curl -fsSL https://tailscale.com/install.sh | como_root sh
    mudou "tailscale instalado"
  fi
  if tem_systemd; then servico_ativa tailscaled; fi
  if modo_desktop; then
    # shellcheck source=../lib/desktop.sh
    source "$LVL9_REPO/lib/desktop.sh"
    tailscale_operador
    tailscale_bandeja
  fi
  info "para conectar: sudo tailscale up --operator=$USER"
}
