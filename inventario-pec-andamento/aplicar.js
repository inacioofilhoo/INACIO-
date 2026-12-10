#!/usr/bin/env node
/**
 * Aplica o módulo Andamento na pasta do clasp (passos 2 a 5 do pedido).
 * Uso: node aplicar.js <pasta-do-codigo> <ext: gs|js> <pasta-dos-arquivos-novos>
 *
 * Faz TODAS as verificações antes de gravar qualquer coisa. Se algo não bater,
 * sai com código 2 e não altera nada.
 */
const fs = require('fs');
const path = require('path');

const [ROOT, EXT, NOVOS] = process.argv.slice(2);
if (!ROOT || !EXT || !NOVOS) { console.error('uso: node aplicar.js <pasta> <gs|js> <pasta-novos>'); process.exit(1); }

const NOMES = ['zonaDoLocal_', 'crono_', 'cronoData_', 'CRONO_PADRAO', 'andamento', 'andamentoCalc_', 'paginaAndamento_', 'SH_CRONO', 'CRONO_HEAD', 'AND_TOL'];
const DEPENDE = ['base_', 'somaContagens_', 'contagensValidas_', 'getCfg_', 'key_', 'sessao_'];
// O HTML vai com outro nome para não ter "Andamento" duas vezes no projeto (script e HTML).
const NOME_HTML = 'AndamentoPagina';

const erros = [], avisos = [];
const andar = d => fs.readdirSync(d, { withFileTypes: true }).flatMap(x => {
  if (x.name.startsWith('.') || x.name === 'node_modules') return [];
  const p = path.join(d, x.name);
  return x.isDirectory() ? andar(p) : [p];
});
const todos = andar(ROOT);
const codigo = todos.filter(f => /\.(gs|js)$/i.test(f));
const htmls = todos.filter(f => /\.html$/i.test(f));
const ler = f => fs.readFileSync(f, 'utf8');
const rel = f => path.relative(ROOT, f);

if (!codigo.length) erros.push('Nenhum arquivo .gs/.js em ' + ROOT + ' (o clasp pull funcionou? rootDir certo?)');

// 0) Já aplicado antes?
const jaTem = todos.some(f => /^Andamento(Pagina)?\.(gs|js|html)$/i.test(path.basename(f)));
if (jaTem) erros.push('Já existe arquivo Andamento/AndamentoPagina na pasta: o módulo parece já instalado. Nada foi alterado.');

// 2) Colisão de nomes (declarações) e menções soltas
const decl = n => new RegExp('(\\bfunction\\s+' + n + '\\s*\\(|\\b(const|let|var)\\s+' + n + '\\b|\\b' + n + '\\s*=\\s*function\\b|^\\s*' + n + '\\s*=)', 'm');
codigo.forEach(f => {
  const t = ler(f);
  NOMES.forEach(n => { if (decl(n).test(t)) erros.push('COLISÃO: "' + n + '" já é declarado em ' + rel(f)); });
  NOMES.forEach(n => {
    const m = t.match(new RegExp('\\b' + n + '\\b', 'g'));
    if (m && !decl(n).test(t)) avisos.push('Menção (não declaração) a "' + n + '" em ' + rel(f) + ' (' + m.length + 'x): confira se é só texto.');
  });
});

// Dependências que o Andamento.gs usa do código principal
const tudo = codigo.map(ler).join('\n');
DEPENDE.forEach(n => { if (!new RegExp('\\bfunction\\s+' + n + '\\s*\\(').test(tudo)) erros.push('Falta a função ' + n + '() no código no ar: o Andamento.gs depende dela.'); });
['tolQtd', 'tolVal', 'rodada'].forEach(k => { if (!new RegExp('\\b' + k + '\\b').test(tudo)) avisos.push('Não achei "' + k + '" no código: confira se getCfg_() devolve esse campo.'); });

// 4) doGet
let alvoGet = null, novoGet = null;
const reGet = /function\s+doGet\s*\(\s*([A-Za-z_$][\w$]*)?\s*\)\s*\{/g;
const achados = [];
codigo.forEach(f => { const t = ler(f); let m; reGet.lastIndex = 0; while ((m = reGet.exec(t))) achados.push({ f, m }); });
if (achados.length !== 1) erros.push('Esperava 1 doGet, achei ' + achados.length + '.');
else {
  const { f, m } = achados[0], t = ler(f);
  if (/modo\s*===?\s*['"]andamento['"]/.test(t)) erros.push('O doGet já trata modo=andamento em ' + rel(f) + '.');
  const p = m[1];
  if (!p) erros.push('doGet() não recebe parâmetro em ' + rel(f) + ': precisa ser doGet(e). Ajuste à mão.');
  else {
    const fim = m.index + m[0].length;
    const resto = t.slice(fim);
    const ind = (resto.match(/^\s*\n([ \t]*)\S/) || [, , '  '])[2] || '  ';
    const linha = 'if (' + p + ' && ' + p + '.parameter && ' + p + ".parameter.modo === 'andamento') return paginaAndamento_();";
    alvoGet = f; novoGet = t.slice(0, fim) + '\n' + ind + linha + t.slice(fim);
    if (p !== 'e') avisos.push('O parâmetro do doGet se chama "' + p + '" (não "e"); a linha foi adaptada.');
  }
}

// 5) Index.html
const idx = htmls.filter(f => /^index\.html$/i.test(path.basename(f)));
let alvoIdx = null, novoIdx = null;
if (idx.length !== 1) erros.push('Esperava 1 Index.html, achei ' + idx.length + '.');
else {
  let t = ler(idx[0]);
  if (/lnkAnd/.test(t)) erros.push('Index.html já tem lnkAnd.');
  if (!/inv_token/.test(t)) avisos.push('Index.html não menciona "inv_token": a página de andamento lê o login de localStorage("inv_token"). Se o app guarda o token com outro nome, a página vai pedir login.');
  const reA = /id\s*=\s*["']lnkMaster["']/g;
  const nA = (t.match(reA) || []).length;
  if (nA !== 1) erros.push('Esperava 1 elemento id="lnkMaster" no Index.html, achei ' + nA + '.');
  else {
    const i = t.search(reA), fecha = t.indexOf('</a>', i);
    if (fecha < 0) erros.push('Não achei o </a> do lnkMaster.');
    else {
      const iniLinha = t.lastIndexOf('\n', i) + 1, ind = t.slice(iniLinha).match(/^[ \t]*/)[0];
      const pos = fecha + 4;
      t = t.slice(0, pos) + '\n' + ind + '<a id="lnkAnd" class="master hide" target="_blank" href="#">⏱ Andamento</a>' + t.slice(pos);
      const linhas = t.split('\n');
      const cand = linhas.map((l, k) => k).filter(k => /INI\.url/.test(linhas[k]) && /lnkMaster/.test(linhas[k]));
      if (cand.length !== 1) erros.push('Esperava 1 linha com INI.url e lnkMaster no Index.html, achei ' + cand.length + ' (adapte à mão).');
      else {
        const l = linhas[cand[0]];
        const bal = (l.match(/\{/g) || []).length - (l.match(/\}/g) || []).length;
        if (bal !== 0) erros.push('A linha do lnkMaster com INI.url não fecha as chaves na mesma linha (linha ' + (cand[0] + 1) + '): adapte à mão.');
        else {
          const ind2 = l.match(/^[ \t]*/)[0];
          linhas.splice(cand[0] + 1, 0, ind2 + "if (INI.url) { const b = $('lnkAnd'); b.href = INI.url + '?modo=andamento'; b.classList.remove('hide'); }");
          alvoIdx = idx[0]; novoIdx = linhas.join('\n');
        }
      }
    }
  }
}

avisos.forEach(a => console.log('AVISO: ' + a));
if (erros.length) { erros.forEach(e => console.log('PARE: ' + e)); console.log('Nada foi alterado.'); process.exit(2); }

// Escala real (com nomes) vem de cronograma.local.json, que fica fora do git.
let gs = fs.readFileSync(path.join(NOVOS, 'Andamento.gs'), 'utf8');
const cronoLocal = path.join(NOVOS, 'cronograma.local.json');
if (fs.existsSync(cronoLocal)) {
  let linhas;
  try { linhas = JSON.parse(ler(cronoLocal)); } catch (e) { console.log('PARE: cronograma.local.json inválido: ' + e.message); process.exit(2); }
  const dataOk = v => /^\d{4}-\d{2}-\d{2}[ T]\d{2}:\d{2}$/.test(v);
  const ruim = !Array.isArray(linhas) || !linhas.length ? -1 : linhas.findIndex(r => !Array.isArray(r) || r.length !== 5 || !dataOk(r[3]) || !dataOk(r[4]));
  if (ruim !== -1) { console.log('PARE: cronograma.local.json fora do formato [rodada, zona, equipe, "AAAA-MM-DD HH:MM", "AAAA-MM-DD HH:MM"]' + (ruim >= 0 ? ' (linha ' + (ruim + 1) + ')' : '') + '.'); process.exit(2); }
  const reBloco = /\/\/ <CRONOGRAMA>[\s\S]*?\/\/ <\/CRONOGRAMA>/;
  if (!reBloco.test(gs)) { console.log('PARE: não achei o bloco <CRONOGRAMA> no Andamento.gs.'); process.exit(2); }
  gs = gs.replace(reBloco, () => '// <CRONOGRAMA>\nconst CRONO_PADRAO = ' + JSON.stringify(linhas) + ';\n// </CRONOGRAMA>');
  console.log('Cronograma: ' + linhas.length + ' linhas de cronograma.local.json.');
} else {
  avisos.push('Sem cronograma.local.json: a aba Cronograma, se ainda não existir, nasce com a escala genérica (Equipe 1, 2...).');
  console.log('AVISO: ' + avisos[avisos.length - 1]);
}

// Grava (só chega aqui se tudo passou)
gs = gs.replace("createHtmlOutputFromFile('Andamento')", "createHtmlOutputFromFile('" + NOME_HTML + "')");
if (!gs.includes("createHtmlOutputFromFile('" + NOME_HTML + "')")) { console.log('PARE: não consegui trocar o nome do HTML no Andamento.gs.'); process.exit(2); }
fs.writeFileSync(path.join(ROOT, 'Andamento.' + EXT), gs);
fs.copyFileSync(path.join(NOVOS, 'Andamento.html'), path.join(ROOT, NOME_HTML + '.html'));
fs.writeFileSync(alvoGet, novoGet);
fs.writeFileSync(alvoIdx, novoIdx);
console.log('OK: Andamento.' + EXT + ' e ' + NOME_HTML + '.html copiados; doGet em ' + rel(alvoGet) + ' e ' + rel(alvoIdx) + ' ajustados.');
