#!/usr/bin/env bash
# Confere os pre-requisitos do acoplamento ao abrir a sessao do Claude Code e
# injeta o resultado no contexto. Serve para descobrir que falta alguma coisa
# ANTES de comecar a analisar a pauta, e nao no meio dela.
#
# Nao bloqueia nada: so relata. O bloqueio e do pje-guard.sh.
set -uo pipefail

cd "$(dirname "$0")/.." || exit 0

achados=()

if ! { command -v jq >/dev/null 2>&1 && jq -e . >/dev/null 2>&1 <<<'{}'; }; then
  achados+=("jq ausente ou quebrado — o guarda pje-guard.sh vai NEGAR toda operacao do navegador ate isso ser resolvido (falha fechada, por seguranca).")
fi

command -v npx >/dev/null 2>&1 \
  || achados+=("npx ausente — o servidor MCP pje-browser nao sobe.")

[ -x .claude/hooks/pje-guard.sh ] \
  || achados+=(".claude/hooks/pje-guard.sh sem permissao de execucao — rode: chmod +x .claude/hooks/pje-guard.sh")

# Endpoint de depuracao lido do proprio .mcp.json, para a porta nao ficar
# repetida aqui e sair de sincronia com a configuracao.
endpoint=""
if command -v jq >/dev/null 2>&1; then
  endpoint=$(jq -r '
    .mcpServers["pje-browser"].args as $a
    | ($a | index("--cdp-endpoint")) as $i
    | if $i == null then "" else $a[$i + 1] end
  ' .mcp.json 2>/dev/null) || endpoint=""
fi

if [ -n "$endpoint" ] && command -v curl >/dev/null 2>&1; then
  if curl -s --max-time 3 -o /dev/null "$endpoint/json/version"; then
    achados+=("OK: Chrome acoplavel em $endpoint. Confirme com /mcp que pje-browser conectou e que voce ja entrou no PJe nessa janela.")
  else
    achados+=("Chrome nao responde em $endpoint — suba a janela dedicada com ./scripts/pje-chrome.sh e entre no PJe antes de operar.")
  fi
fi

[ ${#achados[@]} -eq 0 ] && exit 0

texto="Preflight do acoplamento PJe:"
for a in "${achados[@]}"; do texto="$texto"$'\n'"- $a"; done

if command -v jq >/dev/null 2>&1; then
  jq -n --arg t "$texto" \
    '{hookSpecificOutput: {hookEventName: "SessionStart", additionalContext: $t}}'
else
  printf '%s\n' '{"systemMessage":"Preflight do acoplamento PJe: jq ausente. O guarda vai negar toda operacao do navegador ate isso ser resolvido."}'
fi
exit 0
