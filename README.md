# Meus-Testes

## Acoplamento ao Chrome autenticado no PJe

Configuração para operar o PJe pelo Claude Code local, acoplando-se a uma janela
do Chrome já autenticada por você (certificado A3 / gov.br / 2FA), sem entregar
credencial a nenhuma automação.

- `.mcp.json` — servidor MCP `pje-browser` (`@playwright/mcp` via CDP), restrito
  aos domínios do PJe/TJMA/gov.br
- `.claude/settings.json` — permissões: leitura e navegação liberadas, formulário
  e diálogo sob confirmação, JavaScript arbitrário e upload negados
- `.claude/hooks/pje-guard.sh` — hook `PreToolUse` que bloqueia atos processuais,
  navegação fora de domínio e acesso direto à porta de depuração
- `scripts/pje-chrome.sh` — sobe o Chrome com perfil dedicado e porta local
- `scripts/testar-guarda.sh` + `tests/casos-guarda.jsonl` — bateria do hook, a
  rodar sempre que o `@playwright/mcp` for atualizado (os nomes das ferramentas
  mudam entre versões, e regra que nomeia ferramenta inexistente é inerte)

**Montagem e detalhes das proteções: [`docs/pje-chrome-local.md`](docs/pje-chrome-local.md).**

O agente lê, confere e minuta. O ato processual e a assinatura são do magistrado.
