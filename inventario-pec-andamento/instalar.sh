#!/bin/bash
# Instala o módulo Andamento no app de inventário em Apps Script (rodar no Mac com o clasp logado).
# Antes: cp config.example.sh config.local.sh e preencha (o arquivo local não vai para o git).
# Uso:  bash instalar.sh                 (procura a pasta do clasp sozinho)
#       bash instalar.sh "/caminho/da/pasta do clasp"
set -euo pipefail

NOVOS="$(cd "$(dirname "$0")" && pwd)"
TMP="$(mktemp -d)"
passo() { printf '\n=== %s\n' "$*"; }
pare()  { printf '\nPARE: %s\n' "$*"; exit 2; }

# IDs do projeto ficam em config.local.sh (ignorado pelo git). Modelo: config.example.sh
CFG="$NOVOS/config.local.sh"
[ -f "$CFG" ] || pare "falta $CFG. Copie config.example.sh para config.local.sh e preencha SCRIPT_ID e DEP_ID."
# shellcheck source=config.example.sh
. "$CFG"
[[ "${SCRIPT_ID:-}" =~ ^[A-Za-z0-9_-]{20,}$ ]] || pare "SCRIPT_ID vazio ou inválido em config.local.sh."
[[ "${DEP_ID:-}" =~ ^AKfy[A-Za-z0-9_-]{20,}$ ]] || pare "DEP_ID vazio ou inválido em config.local.sh (começa com AKfy)."
case "$SCRIPT_ID$DEP_ID" in *COLE_AQUI*) pare "config.local.sh ainda tem os valores de exemplo (COLE_AQUI...).";; esac
ESPERADO_TESTE="${ESPERADO_TESTE:-}"
APP_URL="https://script.google.com/macros/s/$DEP_ID/exec"

command -v clasp >/dev/null || pare "clasp não encontrado no PATH."
command -v node  >/dev/null || pare "node não encontrado no PATH."
for f in Andamento.gs Andamento.html aplicar.js; do [ -f "$NOVOS/$f" ] || pare "falta $f ao lado deste script."; done

# 1) Pasta do clasp
passo "1. Pasta do clasp"
if [ $# -ge 1 ]; then DIR="$1"; else
  CJ="$(find ~ -name .clasp.json -path "*Inventario*" -not -path "*backup-*" -exec grep -l "$SCRIPT_ID" {} + 2>/dev/null | head -1 || true)"
  [ -n "$CJ" ] || pare "não achei .clasp.json com o scriptId. Rode: bash instalar.sh \"/caminho/da/pasta\""
  DIR="$(dirname "$CJ")"
fi
cd "$DIR"
grep -q "$SCRIPT_ID" .clasp.json || pare ".clasp.json em $DIR não é deste script."
ROOT_REL="$(node -e 'const c=require(process.argv[1]); console.log(c.rootDir||".")' "$DIR/.clasp.json")"
ROOT="$(cd "$DIR" && cd "$ROOT_REL" && pwd)"
echo "Pasta: $DIR"; echo "Código (rootDir): $ROOT"

STAMP="$(date +%Y-%m-%d-%H%M)"
PAI="$(dirname "$DIR")"; BASE="$(basename "$DIR")"
cp -R "$DIR" "$PAI/$BASE backup-$STAMP-antes-do-pull"
echo "Cópia de segurança do estado local (antes do pull): $PAI/$BASE backup-$STAMP-antes-do-pull"

clasp pull
BK="$PAI/$BASE backup-$STAMP"
cp -R "$DIR" "$BK"
echo "Backup do código no ar: $BK"

if ls "$ROOT"/*.gs >/dev/null 2>&1; then EXT=gs; else EXT=js; fi
echo "Extensão usada pelo projeto: .$EXT"
echo "Fuso do projeto (appsscript.json):"; grep -E '"timeZone"' "$ROOT/appsscript.json" || echo "  (sem timeZone no manifesto)"
echo "Bloco webapp do manifesto (é o que o clasp usa na implantação):"; node -e 'const m=require(process.argv[1]); console.log(JSON.stringify(m.webapp||"(sem bloco webapp)"))' "$ROOT/appsscript.json"

# 2 a 5) Verificações e alterações
passo "2-5. Colisões, cópia dos arquivos, doGet e Index.html"
node "$NOVOS/aplicar.js" "$ROOT" "$EXT" "$NOVOS" || pare "aplicar.js recusou (veja acima). Nada foi alterado no código."

echo; echo "--- Diferenças em relação ao backup:"
diff -ru -x .clasp.json -x 'Andamento*' "$BK" "$DIR" || true

# 6) Sintaxe
passo "6. Sintaxe (node --check em todos os .gs/.js juntos)"
find "$ROOT" \( -name '*.gs' -o -name '*.js' \) -not -path '*/node_modules/*' -not -path '*/.*' -print0 | sort -z | xargs -0 -I{} sh -c 'cat "{}"; echo' > "$TMP/todos.js"
node --check "$TMP/todos.js" && echo "Sintaxe OK ($(wc -l < "$TMP/todos.js") linhas)"

read -r -p "Publicar no Apps Script agora? (s/N) " R; [ "$R" = s ] || [ "$R" = S ] || pare "cancelado antes do push. Para desfazer: copie de volta de \"$BK\"."

# Teste no servidor (antes da implantação, com o código HEAD)
passo "Teste: testeAndamento no servidor"
cat > "$ROOT/TesteAndamento.$EXT" <<'EOF'
function testeAndamento() {
  const r = andamentoCalc_(Date.now());
  const a = JSON.stringify(r.geral);
  const b = r.frentes.map(f => f.rod + ' ' + f.zona + ' ' + f.previsto + ' ' + f.status).join(' | ');
  const c = 'Base com Contar?=SIM: ' + base_().filter(x => x.contar).length + ' · aba Cronograma: ' + (SpreadsheetApp.getActive().getSheetByName(SH_CRONO) ? 'existe' : 'NÃO existe');
  Logger.log(a); Logger.log(b); Logger.log(c);
  return a + '\n' + b + '\n' + c;
}
EOF
clasp push --force
if clasp run testeAndamento 2>&1 | tee "$TMP/run.txt" || clasp run-function testeAndamento 2>&1 | tee -a "$TMP/run.txt"; then :; fi
if grep -q '"indice"' "$TMP/run.txt"; then echo "(resultado acima veio pelo clasp run)"; else
  echo "O clasp run não funcionou (normal se a API de execução não estiver configurada)."
  echo "Abra o editor, escolha testeAndamento no menu de funções, clique Executar, autorize se pedir e leia o Registro de execução."
  open "https://script.google.com/d/$SCRIPT_ID/edit" || true
  read -r -p "Cole aqui as 3 linhas do log (ou só Enter) e tecle Enter: " LOG; echo "$LOG" > "$TMP/log-editor.txt"
fi
[ -n "$ESPERADO_TESTE" ] && echo "Esperado: $ESPERADO_TESTE"
echo "A soma do previsto da 1ª rodada tem que bater com a contagem de Base com Contar?=SIM."
read -r -p "O teste bateu? Continuar para a implantação? (s/N) " R; [ "$R" = s ] || [ "$R" = S ] || { rm -f "$ROOT/TesteAndamento.$EXT"; clasp push --force; pare "parado após o teste; o código com Andamento está no HEAD, mas a implantação NÃO foi atualizada."; }

# Remove o teste e publica
rm -f "$ROOT/TesteAndamento.$EXT"
clasp push --force

# 7) Implantação (mesmo ID)
passo "7. Atualizando a implantação $DEP_ID"
(clasp deployments || clasp list-deployments) 2>&1 | tee "$TMP/dep-antes.txt"
grep -q "$DEP_ID" "$TMP/dep-antes.txt" || pare "a implantação $DEP_ID não aparece na lista acima."
clasp update-deployment "$DEP_ID" -d "Andamento" || clasp deploy -i "$DEP_ID" -d "Andamento"
(clasp deployments || clasp list-deployments) 2>&1 | tee "$TMP/dep-depois.txt"
grep "$DEP_ID" "$TMP/dep-depois.txt" | grep -q "Andamento" && echo "OK: mesmo ID, descrição Andamento." || echo "ATENÇÃO: não vi \"Andamento\" na linha da implantação $DEP_ID acima."

passo "Abrindo o app no Chrome"
echo "1) Entre no app com o seu login:      $APP_URL"
echo "2) Depois abra:                       $APP_URL?modo=andamento"
open -a "Google Chrome" "$APP_URL" || true
echo "Logs desta execução: $TMP"
