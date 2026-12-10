# Prompt para a conversa no Mac (Claude Desktop / Claude Code local)

Cole o texto abaixo numa sessão do Claude que rode **no Mac** (precisa do clasp logado e do Chrome).

---

Instale e teste o módulo "Andamento" no app Google Apps Script do inventário. Responda em português do Brasil.

Dados:
- IDs do projeto: no `config.local.sh` desta pasta (`SCRIPT_ID`, `DEP_ID` e, se preenchido, `PLANILHA_URL`). Se não existir, peça que eu crie a partir do `config.example.sh`. A implantação `DEP_ID` não pode mudar de ID.
- Escala real: `cronograma.local.json` (opcional; modelo em `cronograma.example.json`).
- Pasta do clasp: procure com `find ~ -name .clasp.json -path "*Inventario*" 2>/dev/null` e confira se o `scriptId` bate com o `SCRIPT_ID`.
- Arquivos: esta pasta (`Andamento.gs`, `Andamento.html`, `LEIA-ME.md`, `aplicar.js`, `instalar.sh`, `config.local.sh`). Rode a partir de uma cópia fora da pasta do clasp.

O `instalar.sh` já faz tudo em ordem: backup antes e depois do `clasp pull` (pastas irmãs "… backup-AAAA-MM-DD-HHMM"), checagem de colisão dos nomes (zonaDoLocal_, crono_, cronoData_, CRONO_PADRAO, andamento, andamentoCalc_, paginaAndamento_, SH_CRONO, CRONO_HEAD, AND_TOL) e das dependências (base_, somaContagens_, contagensValidas_, getCfg_, key_, sessao_), cópia dos arquivos mantendo .gs/.js, linha no início do doGet, botão ⏱ Andamento no Index.html, `node --check` de todo o código junto, push, teste `testeAndamento` (clasp run ou editor), remoção do teste, novo push, `clasp update-deployment` no mesmo ID e conferência em `clasp deployments`.
Leia o `instalar.sh` e o `aplicar.js` antes de rodar. Como o script pede confirmação (read), rode as etapas você mesmo, seguindo a mesma ordem, ou rode com as respostas certas, e mostre a saída de cada etapa.

Regras:
- Se o `aplicar.js` disser PARE (colisão, doGet ou Index.html diferente do esperado, cronograma inválido), pare e me mostre a mensagem. Não force.
- O HTML vai com o nome `AndamentoPagina.html` (e o `createHtmlOutputFromFile` aponta para 'AndamentoPagina') para não ter dois arquivos chamados "Andamento" no projeto. Não desfaça isso.
- O clasp pode ser 2.x ou 3.x (nomes de comando mudam: `run`/`run-function`, `deployments`/`list-deployments`). Confira com `clasp --version`.
- Esperado no teste: aba "Cronograma" criada; a soma do previsto da 1ª rodada tem que bater com a contagem de linhas da Base com Contar? = SIM (o teste loga essa contagem). Se `ESPERADO_TESTE` estiver preenchido, compare também.
- Depois abra o app no Chrome, espere eu fazer login (me chame se pedir senha) e abra `<link do app>?modo=andamento` (link = `https://script.google.com/macros/s/<DEP_ID>/exec`). Tem que carregar sem erro, tema branco, cartões por zona e "Índice de prazo agora" (antes do início da 1ª janela mostra "nenhuma frente em andamento", e está certo). Veja também o console do Chrome.
- Pontos a conferir: o fuso do appsscript.json (os horários do Cronograma usam o fuso do script; confira se é o fuso local, ex.: America/Fortaleza ou America/Sao_Paulo) e se a página reconhece o login (ela lê `localStorage('inv_token')`; se pedir login mesmo depois de entrar no app, me avise).
- No fim, diga o que passou e o que falhou, com o log e o que apareceu na página. Não declare sucesso sem ver o resultado.
