# Andamento do inventário (módulo do app Inventário Anual PEC 2026)

Página nova do app que mostra, em tempo real (atualiza a cada 15 s), quanto cada zona já contou em cada rodada e o **índice de prazo**:

- **Previsto agora** = tempo decorrido da janela ÷ duração da janela (aba *Cronograma*).
- **Realizado** = linhas contadas na rodada ÷ linhas da rodada na zona.
- **Índice de prazo** = realizado ÷ previsto agora. 100% = no prazo; acima = adiantado; abaixo = atrasado (tolerância ±5%).
- O índice do topo soma as frentes em andamento (e as vencidas com pendência).
- Cada zona mostra ainda: ritmo atual × ritmo necessário (linhas/h), previsão de término e quem está contando agora (últimos 20 min).

Linhas da 2ª rodada = divergentes da 1ª pela mesma regra do `consolidar()` (tolerâncias da Config). Linhas da 3ª = onde a 2ª não bateu com a 1ª nem com o sistema. Zonas pelo endereço IFS: N 639 · D1 664 · D2 714 · D3 620 linhas (base de 05/12).

## Instalar (5 min, no editor do Apps Script)

1. Abra o script: Extensões → Apps Script na planilha *Inventário Anual PEC 2026*.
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
   (Pelo Mac: `clasp push --force` e `clasp update-deployment <id>`.)
7. Abra `link-do-app?modo=andamento` no aparelho em que você já fez login no app. No primeiro acesso a aba **Cronograma** é criada na planilha.

## Cronograma

Uma linha por rodada × zona com Início e Fim. Horários supostos (edite na aba): ADM 08–17, noite 19–07.

| Rodada | Zona | Equipe | Janela |
|---|---|---|---|
| 1 | D1 · D2 · D3 | duplas da frente | qui 10/12 08:00–17:00 |
| 1 | N | Bruno + Fernando | qui 10/12 19:00 → sex 07:00 |
| 2 | D1 | Felipe + Milvio | sex 11/12 08:00–12:00 |
| 2 | D3 | Zenaide + Paloma | sex 11/12 13:00–17:00 |
| 2 | N | Italo + Inácio | sex 11/12 08:00–17:00 |
| 2 | D2 | Fernando | sex 11/12 19:00 → sáb 07:00 |
| 3 | N | Zenaide + Raphael | sáb 12/12 08:00–12:00 |
| 3 | D1 · D3 | Inácio + Italo | sáb 12/12 08:00–12:00 |
| 3 | D2 | Zenaide + Inácio | sáb 12/12 13:00–17:00 |
| PRAZO | TODAS | fechamento | dom 13/12 até 17:00 |

## Avisos que a página mostra

- Janela da 2ª/3ª começou e a rodada ainda não foi liberada no app (menu → Liberar próxima rodada).
- A rodada anterior da zona ainda tem linha sem contar (o previsto da rodada seguinte pode crescer).
- Linhas da base em endereço sem zona.

## Testes feitos

Cálculo rodado em Node com a base real (2.637 linhas) em dois cenários simulados (qui 12:30 e sex 15:00) e página renderizada no Chromium (desktop e celular, sem erro de JavaScript). Não foi testado dentro do Apps Script: confira na primeira abertura.
