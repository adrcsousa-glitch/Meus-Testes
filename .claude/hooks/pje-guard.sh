#!/usr/bin/env bash
# Guarda-corpo do acoplamento ao Chrome autenticado no PJe.
#
# Bloqueia, antes da execucao:
#   1. qualquer Bash que fale direto com a porta de depuracao do Chrome
#      (contornaria todas as regras do servidor MCP);
#   2. navegacao do navegador para fora dos dominios do PJe/TJMA/gov.br;
#   3. interacao cujo alvo tenha rotulo de ato processual (assinar,
#      protocolar, registrar voto, excluir, encaminhar...).
#
# O agente le, confere e minuta. O ato e a assinatura sao do magistrado.
#
# FALHA FECHADA: se o jq faltar ou o hook quebrar, ele NEGA em vez de deixar
# passar. Um hook que sai com erro e tratado pelo Claude Code como aviso nao
# bloqueante — a chamada seguiria adiante e o guarda estaria desligado sem que
# ninguem percebesse. Por isso o deny bruto abaixo nao depende de jq.
# Sem -E de proposito: com o trap ERR herdado, uma falha dentro de $(...)
# dispararia o deny DENTRO da subshell e o JSON seria capturado pela variavel
# em vez de chegar a saida — o bloqueio sumiria em silencio.
set -euo pipefail

MSG_FALHA='Guarda-corpo do PJe indisponivel: jq ausente ou falha interna do hook. Bloqueando por precaucao — sem o guarda nao ha limite de dominio nem de ato processual. Instale o jq e rode ./scripts/testar-guarda.sh antes de operar o PJe.'

# Nega sem depender de jq (a mensagem e literal ASCII, sem aspas nem barras,
# entao nao ha o que escapar no JSON).
deny_bruto() {
  printf '{"hookSpecificOutput":{"hookEventName":"PreToolUse","permissionDecision":"deny","permissionDecisionReason":"%s"}}\n' "$1"
  exit 0
}

trap 'deny_bruto "$MSG_FALHA"' ERR

# Sonda funcional: nao basta o jq existir no PATH, ele tem de funcionar.
jq -e . >/dev/null 2>&1 <<<'{}' || deny_bruto "$MSG_FALHA"

payload=$(cat)
tool=$(jq -r '.tool_name // ""' <<<"$payload")

deny() {
  jq -n --arg r "$1" '{
    hookSpecificOutput: {
      hookEventName: "PreToolUse",
      permissionDecision: "deny",
      permissionDecisionReason: $r
    }
  }'
  exit 0
}

# Rotulos de ato processual. "votar" sozinho NAO entra: e o nome da caixa
# "Votar antecipadamente - nao relator", que precisa ser aberta na leitura.
ATOS='assinar|assinatura|protocolar|peticionar|juntar +documento|anexar +arquivo|'
ATOS+='(registrar|confirmar|gravar|lan[cç]ar|salvar|enviar) +voto|assinar +e +votar|'
ATOS+='julgar|homologar|finalizar +(tarefa|sess|julgamento)|concluir +(tarefa|minuta)|'
ATOS+='encaminhar|intimar|expedir|publicar +(ato|acord|decis)|'
ATOS+='excluir|remover|deletar|arquivar|redistribuir|devolver +ao +relator'

DOMINIOS='^https?://([a-z0-9-]+\.)*(tjma\.jus\.br|pje\.jus\.br|gov\.br)(:[0-9]+)?(/|$)'

case "$tool" in
  # Segunda camada, por nome de ferramenta: se uma regra de permissao for
  # editada ou o nome mudar entre versoes do @playwright/mcp, estas continuam
  # negadas. browser_run_code_unsafe executa JavaScript arbitrario e e
  # equivalente a RCE; browser_drop injeta arquivos locais na pagina (juntada).
  mcp__pje-browser__browser_run_code_unsafe|mcp__pje-browser__browser_evaluate)
    deny "Execucao de codigo arbitrario bloqueada. Esta ferramenta roda JavaScript no processo do Playwright (equivalente a RCE) e contornaria todos os limites de dominio e de ato processual deste acoplamento."
    ;;

  mcp__pje-browser__browser_drop|mcp__pje-browser__browser_file_upload)
    deny "Injecao de arquivo na pagina bloqueada. Juntar peca aos autos e ato processual: pratique-o na propria janela, com o seu certificado."
    ;;

  Bash)
    cmd=$(jq -r '.tool_input.command // ""' <<<"$payload")
    if grep -qiE '9222|remote-debugging-port|chrome-remote-interface|/devtools/browser|/json/version' <<<"$cmd"; then
      deny "Acesso direto a porta de depuracao do Chrome bloqueado. A sessao autenticada do PJe so pode ser operada pelo servidor MCP pje-browser, que aplica os limites de dominio e de ato processual."
    fi
    ;;

  mcp__pje-browser__*)
    url=$(jq -r '.tool_input.url // ""' <<<"$payload")
    if [ -n "$url" ] && ! grep -qiE "$DOMINIOS" <<<"$url"; then
      deny "Navegacao bloqueada: $url esta fora dos dominios permitidos (tjma.jus.br, pje.jus.br, gov.br). A janela do Chrome carrega a sessao autenticada do magistrado e nao deve alcancar terceiros."
    fi

    alvo=$(jq -r '[
      .tool_input.element?,
      .tool_input.text?,
      .tool_input.key?,
      (.tool_input.fields? // empty | tostring),
      (.tool_input.values? // empty | tostring)
    ] | map(select(. != null and . != "")) | join(" ")' <<<"$payload")

    if [ -n "$alvo" ] && grep -qiE "$ATOS" <<<"$alvo"; then
      deny "Interacao bloqueada: o alvo (\"$alvo\") tem rotulo de ato processual. Este acoplamento e de leitura e conferencia — assinatura, protocolo, registro de voto e movimentacao sao praticados pelo magistrado na propria janela. Relate o que precisa ser feito em vez de executar."
    fi
    ;;
esac

exit 0
