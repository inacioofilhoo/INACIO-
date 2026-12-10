# Andamento do inventário (módulo do app de inventário em Apps Script)

Página nova do app que mostra, em tempo real (atualiza a cada 15 s), quanto cada zona já contou em cada rodada e o **índice de prazo**:

- **Previsto agora** = tempo decorrido da janela ÷ duração da janela (aba *Cronograma*).
- **Realizado** = linhas contadas na rodada ÷ linhas da rodada na zona.
- **Índice de prazo** = realizado ÷ previsto agora. 100% = no prazo; acima = adiantado; abaixo = atrasado (tolerância ±5%).
- O índice do topo soma as frentes em andamento (e as vencidas com pendência).
- Cada zona mostra ainda: ritmo atual × ritmo necessário (linhas/h), previsão de término e quem está contando agora (últimos 20 min).

Linhas da 2ª rodada = divergentes da 1ª pela mesma regra do `consolidar()` (tolerâncias da Config). Linhas da 3ª = onde a 2ª não bateu com a 1ª nem com o sistema. Zonas pelo prefixo do endereço do local, em `zonaDoLocal_()` (ajuste ao seu layout).

## Instalar (5 min, no editor do Apps Script)

1. Abra o script: Extensões → Apps Script na planilha do inventário.
2. **+ → Script**, nome `Andamento`, cole `Andamento.gs`.
3. **+ → HTML**, nome `Andamento`, cole `Andamento.html`.
4. No `Code.gs`, dentro de `function doGet(e) {`, cole como **primeira linha**:
   ```js
   if (e && e.parameter && e.parameter.modo === 'andamento') return paginaAndamento_();
   ```
5. (Opcional, botão no app) No `Index.html`:
   - logo abaixo da linha `<a id="lnkMaster" ...>📊 Painel</a>` cole
     `<a id="lnkAnd" class="master hide" target="_blank" href="#">⏱ Andamento</a>`
   - logo abaixo da linha `if (INI.url) { const a = $('lnkMaster'); ... }` cole
     `if (INI.url) { const b = $('lnkAnd'); b.href = INI.url + '?modo=andamento'; b.classList.remove('hide'); }`
6. **Implantar → Gerenciar implantações → lápis → Versão: Nova versão → Implantar.** O link do app continua o mesmo.
   (Pelo Mac: `clasp push --force` e `clasp update-deployment <id>`, ou use o `instalar.sh` abaixo.)
7. Abra `link-do-app?modo=andamento` no aparelho em que você já fez login no app. No primeiro acesso a aba **Cronograma** é criada na planilha.

## Instalar pelo Mac (clasp)

1. `cp config.example.sh config.local.sh` e preencha `SCRIPT_ID` e `DEP_ID` (o arquivo local é ignorado pelo git).
2. Opcional: `cp cronograma.example.json cronograma.local.json` e troque as equipes e horários pela escala real.
3. `bash instalar.sh` (ou `bash instalar.sh "/caminho/da/pasta do clasp"`). O script faz backup, checa colisões com o `aplicar.js`, publica, roda `testeAndamento` e atualiza a mesma implantação.

O `PROMPT-INSTALAR.md` tem o texto para pedir a instalação a uma sessão do Claude no Mac.

## Cronograma

Uma linha por rodada × zona com Início e Fim. A aba é criada no primeiro acesso com a escala de `cronograma.local.json` (se existir na hora da instalação) ou com a escala genérica de `CRONO_PADRAO`. Depois disso vale o que estiver na aba: edite os horários direto na planilha.

Formato do `cronograma.local.json`: `[rodada, zona, equipe, "AAAA-MM-DD HH:MM", "AAAA-MM-DD HH:MM"]`, no fuso do script. A linha `PRAZO / TODAS` marca o fechamento.

Nada com nome de pessoa, ID de script, ID de implantação ou link de planilha deve entrar no repositório (ele é público).

## Avisos que a página mostra

- Janela da 2ª/3ª começou e a rodada ainda não foi liberada no app (menu → Liberar próxima rodada).
- A rodada anterior da zona ainda tem linha sem contar (o previsto da rodada seguinte pode crescer).
- Linhas da base em endereço sem zona.

## Testes feitos

Cálculo rodado em Node com uma base real em dois cenários simulados (qui 12:30 e sex 15:00) e página renderizada no Chromium (desktop e celular, sem erro de JavaScript). Não foi testado dentro do Apps Script: confira na primeira abertura.
