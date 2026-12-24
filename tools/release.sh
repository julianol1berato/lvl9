#!/usr/bin/env bash
# tools/release.sh — publica a release de uma tag v* que já está no GitHub.
#
# As notas são o texto da tag anotada, da segunda linha em diante. Sem texto, o GitHub monta a
# lista a partir dos PRs. Tag com hífen (v0.3.0-rc1) sai como pré-release.
# Só publica tag de commit que está na main, e não mexe em release que já existe.
#
# Para lançar uma versão:
#   git tag -a v0.3.0        # 1ª linha: o título; o resto: as novidades, em Markdown
#   git push origin v0.3.0   # o GitHub Actions roda este script
#
# As linhas do texto que começam com # somem no editor do git. Para usar títulos em Markdown:
#   git tag -a v0.3.0 --cleanup=whitespace -F notas.md
#
# Uso: tools/release.sh v0.3.0 [--simula]
set -euo pipefail
tag=${1:-} simula=0
[[ ${2:-} == --simula ]] && simula=1
erro() { printf '✘ %s\n' "$*" >&2; exit 1; }

[[ $tag =~ ^v[0-9]+\.[0-9]+\.[0-9]+(-[0-9A-Za-z.]+)?$ ]] || erro "tag fora do padrão v1.2.3: '$tag'"
commit=$(git rev-parse -q --verify "refs/tags/$tag^{commit}") || erro "a tag $tag não existe"
git merge-base --is-ancestor "$commit" origin/main || erro "a tag $tag não aponta para um commit da main"
if gh release view "$tag" &>/dev/null; then echo "· a release $tag já existe: nada a fazer"; exit 0; fi

opcoes=(--verify-tag --title "lvl9 $tag")
[[ $tag == *-* ]] && opcoes+=(--prerelease)
notas=''
# só a tag anotada tem texto próprio; na tag leve, o texto seria o do commit
if [[ $(git cat-file -t "refs/tags/$tag") == tag ]]; then
  notas=$(git for-each-ref --format='%(contents:body)' "refs/tags/$tag")
fi
if [[ -n ${notas//[[:space:]]/} ]]; then opcoes+=(--notes "$notas"); else opcoes+=(--generate-notes); fi

if (( simula )); then printf 'gh release create %s' "$tag"; printf ' %q' "${opcoes[@]}"; echo; exit 0; fi
gh release create "$tag" "${opcoes[@]}"
