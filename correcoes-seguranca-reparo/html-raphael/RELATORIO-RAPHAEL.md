# Central de Reparos Externos · revisão de segurança do HTML

Para: Raphael Pereira. Revisão de 02/12/2026, feita no `reparos-externos.html` publicado no warehousepecem (sha256 `704629c1…5c13e`, 1.873.194 bytes, versão 2.24). As correções abaixo já foram aplicadas na cópia do site, com autorização do Inácio. **Para que não se percam, elas precisam entrar na sua próxima versão.**

## Achados

| # | Achado | Risco | Correção aplicada |
|---|---|---|---|
| 1 | O Leaflet é carregado de `unpkg.com` sem verificação de integridade (`loadLeaflet`, por volta da linha 2058). O HTML roda na mesma origem do site, então um script trocado no CDN teria acesso à sessão do usuário logado. | Médio | O Leaflet 1.9.4 passou a vir do próprio site, em `/vendor/leaflet-1.9.4/`. Os arquivos foram conferidos com os hashes oficiais. |
| 2 | `${o.pr}` entra no HTML sem `esc()` na tabela de "Atualizar POs" (por volta da linha 1912). Um nº de PR com HTML executaria script para quem abre a tela. | Médio | `${esc(o.pr)}` |
| 3 | Há dezenas de interpolações sem `esc()` em templates que montam HTML (por exemplo `data-id="${r.id}"`, `${e.k}`, `${nome}`, `${R.fa}`). A maioria é de dados que o próprio app gera, mas o banco aceita qualquer texto gravado por quem tem acesso ao módulo. | Médio | CSP no `<head>` (item 5): mesmo que entre HTML pelos dados, nenhum script injetado executa. |
| 4 | O aviso de troca de tela usa `parent.postMessage(..., "*")`. | Baixo | Troca de `"*"` por `location.origin`. |
| 5 | Não havia Content-Security-Policy. | — | Incluída: `script-src 'self'` mais o hash de cada um dos 4 `<script>` e dos 2 `onclick` fixos (`this.select()` e `go('novo')`); `img-src` libera `tile.openstreetmap.org`; `object-src`, `base-uri` e `form-action` bloqueados. |
| 6 | O texto "somente os administradores (Inácio e Raphael)" aparece 12 vezes em PT e 6 em EN. O Euller entrou como 3º administrador. | — | Texto atualizado. As chaves de tradução continuam batendo com a ponte. |

Observações, sem correção:
- O estado completo fica em `localStorage` (`cre-v1`) no navegador de quem usa. Em computador compartilhado, os dados continuam ali depois de sair. Vale avaliar limpar ao sair.
- Os endereços internos (SharePoint, OneDrive pessoal, Power Apps) estão no padrão de parâmetros. Não são segredo, mas mostram onde estão os sistemas internos.

## O que pedimos nas próximas versões

1. Servir o Leaflet localmente ou com `integrity` + `crossorigin`. Para o 1.9.4:
   - `leaflet.js` → `sha256-20nQCchB9co0qIjJZRGuk2/Z9VM+kNiyxNV1lvTlZBo=`
   - `leaflet.css` → `sha256-p4NxAoJBhIIN+hmNHrzRCf9tD/miZyoHS5obTRR9BMY=`
2. Passar por `esc()` todo valor que vem de dado e entra em `innerHTML`, inclusive atributos.
3. Evitar `onclick=` no HTML (usar `addEventListener`). Assim a CSP fica mais simples.
4. Avisar o Inácio quando sair versão nova. O site reaplica o patch (`aplicar_patch.py`) e recalcula os hashes da CSP: sem isso, o app para de abrir.

## Teste feito

O original e a versão corrigida foram abertos no Chromium, passando pelas 15 telas:
- o conteúdo ficou idêntico em todas, exceto pelos 8 caracteres de ", Euller" na tela de parâmetros;
- não apareceu nenhum erro novo;
- o Leaflet carregou do próprio site.

Também injetamos uma imagem com `onerror` e um link `javascript:`. Os dois executaram no original e foram bloqueados na versão corrigida.
