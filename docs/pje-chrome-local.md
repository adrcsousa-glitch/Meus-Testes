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
ferramentas — e depois rode `./scripts/testar-guarda.sh`.

Os nomes das ferramentas **mudam entre versões do `@playwright/mcp`**, e uma regra
que nomeia ferramenta inexistente é inerte, não segura. Foi o que aconteceu na
primeira versão desta configuração: ela negava `browser_evaluate`, nome que a
versão instalada não usa — o que executa código arbitrário ali se chama
`browser_run_code_unsafe`. O deny mais importante não valia nada até ser
corrigido contra a lista real.

Por isso a segunda camada do hook nega **por nome de ferramenta**, e a bateria em
`tests/casos-guarda.jsonl` existe: ao atualizar o servidor, confira `/mcp`,
acerte as listas e rode os testes.

## Requisitos

- Node 20+ com `npx` no PATH (o servidor MCP é baixado sob demanda)
- `jq` — **obrigatório**: sem ele o guarda nega toda operação do navegador
- `curl` (usado só pelo preflight, para ver se o Chrome está acoplável)
- Chrome ou Chromium

O hook `SessionStart` (`scripts/preflight-pje.sh`) confere isso a cada abertura
da sessão e avisa o que falta — inclusive se o Chrome ainda não está no ar.

## As três camadas de proteção

### 1. Servidor MCP — limite de origem

`--allowed-origins` no `.mcp.json` restringe o navegador aos domínios do PJe,
do TJMA e do gov.br. Fora dali, o servidor recusa antes de qualquer requisição.

### 2. Regras de permissão — `.claude/settings.json`

| Regra | Efeito |
|---|---|
| `allow` nas ferramentas de leitura e navegação | fluxo contínuo, sem prompt a cada clique |
| `ask` em `browser_fill_form`, `browser_handle_dialog`, `browser_drag`, `browser_close` | formulário, diálogo nativo de confirmação e o fechamento da janela autenticada passam por você |
| `deny` em `browser_run_code_unsafe` | executa JavaScript no processo do Playwright — equivalente a RCE, contornaria todos os demais limites |
| `deny` em `browser_drop` | injeta arquivos locais na página: é a juntada de peça desta versão |
| `deny` na leitura de `~/.pje-chrome-claude/**` e de `Cookies` | o agente opera a sessão, mas não lê os cookies dela |
| `deny` em editar `.claude/hooks/**`, `.claude/settings.json`, `.mcp.json` | guarda que o agente pode reescrever não é guarda |
| `disableBypassPermissionsMode: "disable"` | fecha o atalho que desligaria tudo isso |

### 3. Hook `PreToolUse` — `.claude/hooks/pje-guard.sh`

**Falha fechada.** Se o `jq` faltar ou o hook quebrar, ele **nega** em vez de
deixar passar. Isso não é zelo: um hook que sai com erro é tratado pelo Claude
Code como aviso *não bloqueante* — a chamada seguiria adiante e o guarda estaria
desligado sem que ninguém percebesse. Um guarda que apenas quebra é um guarda
desligado. Por isso a negação de emergência não depende do `jq`, e a bateria
tem um caso que exercita justamente esse cenário.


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

Além do casamento por rótulo, o hook nega **por nome de ferramenta**
(`browser_run_code_unsafe`, `browser_drop` e os nomes equivalentes de outras
versões). Essa camada sobrevive a um erro de digitação nas permissões e à
troca de nomes entre versões do servidor.

Para exercitar tudo após qualquer ajuste:

```bash
./scripts/testar-guarda.sh
```

Um caso por linha em `tests/casos-guarda.jsonl`, no formato
`ESPERADO|nome|payload`. Acrescente casos ao ajustar o regex — sobretudo os que
devem **passar**, que é onde o excesso de zelo aparece.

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
