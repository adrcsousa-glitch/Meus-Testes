#!/usr/bin/env bash
# Sobe o Chrome com perfil dedicado e porta de depuracao local, para que o
# servidor MCP pje-browser se acople a uma sessao que VOCE autenticou.
#
# Uso:  ./scripts/pje-chrome.sh
# Depois: entre no PJe normalmente (certificado A3 / gov.br / 2FA) e so entao
# abra o Claude Code neste diretorio.
set -euo pipefail

PORTA="${PJE_CDP_PORT:-9222}"
PERFIL="${PJE_CHROME_PROFILE:-$HOME/.pje-chrome-claude}"

achar_chrome() {
  local c
  for c in \
    "${CHROME_BIN:-}" \
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" \
    "$(command -v google-chrome || true)" \
    "$(command -v google-chrome-stable || true)" \
    "$(command -v chromium || true)" \
    "/c/Program Files/Google/Chrome/Application/chrome.exe" \
    "/c/Program Files (x86)/Google/Chrome/Application/chrome.exe"
  do
    [ -n "$c" ] && [ -x "$c" ] && { printf '%s' "$c"; return 0; }
  done
  return 1
}

CHROME=$(achar_chrome) || {
  echo "Chrome nao encontrado. Aponte o caminho com CHROME_BIN=... $0" >&2
  exit 1
}

mkdir -p "$PERFIL"
chmod 700 "$PERFIL"

echo "Chrome:  $CHROME"
echo "Perfil:  $PERFIL   (dedicado — nao use para suas outras contas)"
echo "Porta:   127.0.0.1:$PORTA   (nunca 0.0.0.0)"
echo
echo "Entre no PJe nesta janela antes de abrir o Claude Code."
echo "Quando terminar, feche a janela e retire o token do leitor."
echo

exec "$CHROME" \
  --remote-debugging-port="$PORTA" \
  --user-data-dir="$PERFIL" \
  --no-first-run \
  --no-default-browser-check \
  --restore-last-session
