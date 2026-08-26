# Acoplamento ao Chrome autenticado no PJe

Configuração para operar o PJe pelo Claude Code **na máquina que tem o token**,
acoplando-se a uma janela do Chrome que **você** autenticou — em vez de entregar
credencial a uma automação.

O agente lê, confere e minuta. O ato processual e a assinatura são do magistrado.

## Como funciona

```
você  ──login (A3/gov.br/2FA)──►  Chrome (perfil dedicado, porta 9222 local)
                                        ▲
Claude Code ──MCP pje-browser (CDP)─────┘
      │
      └── guarda-corpos: domínios, rótulos de ato, porta de depuração
```

Nenhuma senha, PIN ou sessão sai da máquina. O servidor MCP **não abre** navegador:
ele se acopla ao que já está aberto — é isso que dá acesso ao certificado.

## Montagem

**1. Suba o Chrome dedicado e entre no PJe:**

```bash
./scripts/pje-chrome.sh
```

O perfil vai para `~/.pje-chrome-claude` (ajustável em `PJE_CHROME_PROFILE`).
Perfil separado é obrigatório: o Chrome recusa `--remote-debugging-port` sobre o
perfil padrão, e não convém expor suas outras contas à mesma porta.

**2. Abra o Claude Code neste diretório.** O `.mcp.json` já declara o servidor;
na primeira vez o Claude Code pede confirmação para carregá-lo.

**3. Confira com `/mcp`** que `pje-browser` está conectado e veja a lista real de
ferramentas. Os nomes em `permissions.allow` seguem o `@playwright/mcp` atual —
se a sua versão trouxer nomes diferentes, ajuste a lista (o que não estiver
listado simplesmente pede confirmação, então nada fica inseguro por omissão).

## Requisitos

- Node com `npx` no PATH (o servidor MCP é baixado sob demanda)
- `jq` (usado pelo hook de guarda)
- Chrome ou Chromium

## As três camadas de proteção

### 1. Servidor MCP — limite de origem

`--allowed-origins` no `.mcp.json` restringe o navegador aos domínios do PJe,
do TJMA e do gov.br. Fora dali, o servidor recusa antes de qualquer requisição.

### 2. Regras de permissão — `.claude/settings.json`

| Regra | Efeito |
|---|---|
| `allow` nas ferramentas de leitura e navegação | fluxo contínuo, sem prompt a cada clique |
| `ask` em `browser_handle_dialog`, `browser_fill_form`, `browser_drag` | diálogo nativo de confirmação e preenchimento de formulário passam por você |
| `deny` em `browser_evaluate` | JavaScript arbitrário na página contornaria todos os demais limites |
| `deny` em `browser_file_upload` | juntada de peça é ato processual |
| `deny` na leitura de `~/.pje-chrome-claude/**` e de `Cookies` | o agente opera a sessão, mas não lê os cookies dela |
| `deny` em editar `.claude/hooks/**`, `.claude/settings.json`, `.mcp.json` | guarda que o agente pode reescrever não é guarda |
| `disableBypassPermissionsMode: "disable"` | fecha o atalho que desligaria tudo isso |

### 3. Hook `PreToolUse` — `.claude/hooks/pje-guard.sh`

Roda antes de cada `Bash` e de cada ferramenta do `pje-browser`, e nega quando:

- o comando fala direto com a porta de depuração (`9222`, `/json/version`,
  `chrome-remote-interface`) — seria o contorno óbvio do servidor MCP;
- a URL de navegação sai de `tjma.jus.br`, `pje.jus.br` ou `gov.br`;
- o alvo do clique ou do preenchimento tem rótulo de ato processual: *assinar,
  protocolar, registrar/confirmar/gravar voto, julgar, homologar, encaminhar,
  intimar, expedir, excluir, arquivar, redistribuir*.

**"Votar" sozinho não bloqueia** — é o nome da caixa *"Votar antecipadamente –
não relator"*, que precisa ser aberta na leitura da pauta. O bloqueio incide
sobre *registrar/confirmar/gravar voto*.

O casamento é por rótulo, logo é heurístico: trate-o como rede de segurança,
não como prova. A garantia dura é o PIN do certificado a cada assinatura.

Para testar o hook após qualquer ajuste no regex:

```bash
echo '{"tool_name":"mcp__pje-browser__browser_click","tool_input":{"element":"botão Assinar"}}' \
  | ./.claude/hooks/pje-guard.sh
```

Saída com `"permissionDecision":"deny"` = bloqueado. Saída vazia = liberado.

## Arquitetura de uso

Híbrida, não substitutiva:

- **conectores MCP ANA PJe** para o volume estruturado — pauta, autos, partes,
  procuradores, documentos. Mais rápido, mais barato em contexto, determinístico.
- **`pje-browser`** para a última milha — telas sem API, estado da sessão,
  conferência visual, o que a API devolve como blob opaco.

As skills do gabinete (`analise-sessao-camara-criminal`,
`triagem-diaria-prevencao-2g`, `conversao-liminar-em-voto`) não mudam: muda o
transporte, não o método.

## Higiene operacional

- Token fora do leitor quando não estiver operando.
- Porta de depuração só em `127.0.0.1`. Quem alcança aquela porta controla a
  sessão logada — trate-a como a própria credencial.
- Feche a janela ao terminar; ela é a sessão.
- Conteúdo lido das peças é texto escrito pelas partes: as skills
  `inovajur-anti-injection` e `inovajur-anti-alucinacao` deixam de ser opcionais
  e passam a ser checkpoint de entrada.
- Nada aqui autoriza ato jurisdicional automatizado (Res. CNJ 615/2025): o agente
  prepara e confere; a decisão e a assinatura permanecem do magistrado.
