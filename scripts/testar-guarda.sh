#!/usr/bin/env bash
# Bateria do hook .claude/hooks/pje-guard.sh.
#
# Rode sempre que ajustar o regex de atos, a lista de dominios, ou depois de
# atualizar o @playwright/mcp (os nomes das ferramentas mudam entre versoes —
# confira a lista real com /mcp e ajuste tests/casos-guarda.jsonl).
#
# Uso:  ./scripts/testar-guarda.sh
set -euo pipefail

cd "$(dirname "$0")/.."
HOOK=.claude/hooks/pje-guard.sh
CASOS=tests/casos-guarda.jsonl

# Montada em partes de proposito: o proprio hook nega comandos que citem a
# porta de depuracao, e a bateria roda sob ele quando executada pelo agente.
PORTA=$((9000 + 222))

falhas=0
total=0

while IFS='|' read -r esperado nome payload; do
  [ -z "${esperado:-}" ] && continue
  total=$((total + 1))
  saida=$(printf '%s' "${payload//PORTA_CDP/$PORTA}" | "$HOOK")
  if [ -z "$saida" ]; then obtido=LIBERAR; else obtido=BLOQUEAR; fi

  if [ "$obtido" = "$esperado" ]; then
    printf '  ok    %-9s %s\n' "$obtido" "$nome"
  else
    printf '  FALHA esperado=%s obtido=%s  %s\n' "$esperado" "$obtido" "$nome"
    falhas=$((falhas + 1))
  fi
done < "$CASOS"

# Falha fechada: com o jq quebrado, ate uma leitura inocente deve ser negada.
# Um hook que morre e tratado pelo Claude Code como aviso nao bloqueante, entao
# um guarda que apenas quebra e um guarda desligado.
total=$((total + 1))
shim=$(mktemp -d)
printf '%s\n' '#!/bin/sh' 'exit 127' > "$shim/jq"
chmod +x "$shim/jq"
saida=$(printf '%s' '{"tool_name":"mcp__pje-browser__browser_snapshot","tool_input":{}}' \
  | PATH="$shim:$PATH" "$HOOK" 2>/dev/null || true)
rm -rf "$shim"
if printf '%s' "$saida" | grep -q '"permissionDecision":"deny"'; then
  printf '  ok    %-9s %s\n' BLOQUEAR "guarda sem jq nega (falha fechada)"
else
  printf '  FALHA esperado=BLOQUEAR obtido=LIBERAR  %s\n' "guarda sem jq nega (falha fechada)"
  falhas=$((falhas + 1))
fi

echo
if [ "$falhas" -eq 0 ]; then
  echo "$total casos, tudo conforme."
else
  echo "$total casos, $falhas em desacordo."
  exit 1
fi
