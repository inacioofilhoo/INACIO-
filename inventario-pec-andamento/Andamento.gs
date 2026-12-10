/**
 * ANDAMENTO — acompanhamento das contagens em tempo real contra o cronograma.
 *
 * Arquivo novo: não altera nenhuma função do Code.gs. Usa base_(), somaContagens_(),
 * contagensValidas_(), getCfg_(), key_() e sessao_() que já existem.
 * Página: link do app + ?modo=andamento (exige login no app no mesmo aparelho).
 *
 * Aba "Cronograma" (criada sozinha no primeiro acesso): uma linha por rodada × zona,
 * com início e fim previstos. Edite os horários direto na planilha.
 *
 * Conta usada:
 *   previsto agora (%) = tempo decorrido da janela ÷ duração da janela
 *   realizado (%)      = linhas contadas na rodada ÷ linhas da rodada na zona
 *   índice de prazo    = realizado ÷ previsto agora (100% = no prazo)
 */

const SH_CRONO = 'Cronograma';
const CRONO_HEAD = ['Rodada', 'Zona', 'Equipe', 'Início', 'Fim'];
const AND_TOL = 0.05; // ±5% do previsto = "no prazo"

/** Zona (frente) pelo endereço do local. Ajuste as regras ao layout do seu estoque. */
function zonaDoLocal_(local) {
  const l = String(local || '').trim().toUpperCase();
  const s = l.indexOf('AP-') === 0 ? l.slice(3) : l;
  if (/^R(0|1|2|6|7)(-|$)/.test(s)) return 'N';
  if (/^R(3|4|5)(-|$)/.test(s) || s.indexOf('SUP-CONS') === 0) return 'D2';
  if (/^(EL|A[1-4]|SM|SE|SI|SL)(-|$)/.test(s)) return 'D1';
  if (/^(R(8|9|1[0-4])|PP\d|PL\d|AR|ESCAD|CONS|CT|BO)(-|$|\d)/.test(s) || /^SUP-/.test(s)) return 'D3';
  return 'SEM ZONA';
}

/*
 * Escala padrão usada só quando a aba Cronograma ainda não existe.
 * Formato: [rodada, zona, equipe, início 'AAAA-MM-DD HH:MM', fim 'AAAA-MM-DD HH:MM'] no fuso do script.
 * Os nomes reais da equipe NÃO ficam no repositório: crie cronograma.local.json (veja
 * cronograma.example.json) e o aplicar.js troca o bloco abaixo na hora de instalar.
 */
// <CRONOGRAMA>
const CRONO_PADRAO = [
  [1, 'D1', 'Equipe 1', '2026-12-10 08:00', '2026-12-10 17:00'],
  [1, 'D2', 'Equipe 2', '2026-12-10 08:00', '2026-12-10 17:00'],
  [1, 'D3', 'Equipe 3', '2026-12-10 08:00', '2026-12-10 17:00'],
  [1, 'N', 'Equipe noite', '2026-12-10 19:00', '2026-12-11 07:00'],
  [2, 'D1', 'Equipe 3', '2026-12-11 08:00', '2026-12-11 12:00'],
  [2, 'D3', 'Equipe 1', '2026-12-11 13:00', '2026-12-11 17:00'],
  [2, 'N', 'Equipe 2', '2026-12-11 08:00', '2026-12-11 17:00'],
  [2, 'D2', 'Equipe noite', '2026-12-11 19:00', '2026-12-12 07:00'],
  [3, 'N', 'Equipe 1', '2026-12-12 08:00', '2026-12-12 12:00'],
  [3, 'D1', 'Equipe 2', '2026-12-12 08:00', '2026-12-12 12:00'],
  [3, 'D3', 'Equipe 2', '2026-12-12 08:00', '2026-12-12 12:00'],
  [3, 'D2', 'Equipe 1', '2026-12-12 13:00', '2026-12-12 17:00'],
  ['PRAZO', 'TODAS', 'Fechamento do inventário', '2026-12-13 08:00', '2026-12-13 17:00']
];
// </CRONOGRAMA>

/** 'AAAA-MM-DD HH:MM' → Date no fuso do script. */
function cronoData_(s) {
  const n = String(s).split(/\D+/).map(Number);
  return new Date(n[0], n[1] - 1, n[2], n[3] || 0, n[4] || 0);
}

/** Lê a aba Cronograma (cria com CRONO_PADRAO no primeiro acesso). */
function crono_() {
  const ss = SpreadsheetApp.getActive();
  let sh = ss.getSheetByName(SH_CRONO);
  if (!sh) {
    sh = ss.insertSheet(SH_CRONO);
    const linhas = CRONO_PADRAO.map(r => [r[0], r[1], r[2], cronoData_(r[3]), cronoData_(r[4])]);
    sh.getRange(1, 1, 1, CRONO_HEAD.length).setValues([CRONO_HEAD]).setFontWeight('bold').setBackground('#1f3b57').setFontColor('#fff');
    sh.getRange(2, 1, linhas.length, CRONO_HEAD.length).setValues(linhas);
    sh.getRange(2, 4, linhas.length, 2).setNumberFormat('dd/MM/yyyy HH:mm');
    sh.setFrozenRows(1); sh.autoResizeColumns(1, CRONO_HEAD.length);
    sh.getRange(linhas.length + 3, 1).setValue('Edite Início e Fim se o horário real for outro. A página de andamento lê esta aba a cada atualização.');
  }
  const n = sh.getLastRow() - 1;
  return (n > 0 ? sh.getRange(2, 1, n, CRONO_HEAD.length).getValues() : [])
    .filter(r => r[0] !== '' && r[3] instanceof Date && r[4] instanceof Date)
    .map(r => ({ rod: String(r[0]).toUpperCase(), zona: String(r[1]).trim().toUpperCase(), equipe: String(r[2] || ''), ini: r[3].getTime(), fim: r[4].getTime() }));
}

/** Chamado pela página ?modo=andamento. Exige o mesmo login do app. */
function andamento(token) {
  sessao_(token);
  const cache = CacheService.getScriptCache();
  const hit = cache.get('andamento');
  if (hit) return JSON.parse(hit);
  const out = andamentoCalc_(Date.now());
  try { cache.put('andamento', JSON.stringify(out), 10); } catch (e) { /* sem cache */ }
  return out;
}

function andamentoCalc_(agora) {
  const cfg = getCfg_();
  const tol = (c, q, u) => { // mesma regra do consolidar()
    const dif = c - q, pct = q ? Math.abs(dif) / q * 100 : (dif === 0 ? 0 : 100);
    return pct <= cfg.tolQtd && Math.abs(dif * u) <= cfg.tolVal;
  };
  const cont = somaContagens_();
  const tem = v => v !== null && v !== undefined;
  // linhas previstas e contadas por rodada × zona
  const P = {}, D = {};
  const soma = (m, r, z) => { const k = r + '|' + z; m[k] = (m[k] || 0) + 1; };
  base_().filter(b => b.contar).forEach(b => {
    const z = zonaDoLocal_(b.l), c = cont[key_(b.p, b.l, b.c)] || {};
    soma(P, 1, z); if (tem(c[1])) soma(D, 1, z);
    if (tem(c[1]) && !tol(c[1], b.q, b.u)) { // vai para a 2ª
      soma(P, 2, z); if (tem(c[2])) soma(D, 2, z);
      if (tem(c[2]) && !(c[2] === c[1] || tol(c[2], b.q, b.u))) { soma(P, 3, z); if (tem(c[3])) soma(D, 3, z); }
    }
  });
  // quem está contando agora (últimos 20 min) por rodada × zona
  const ativos = {}, ultimo = {}, primeiro = {};
  contagensValidas_().forEach(x => {
    const k = x.rod + '|' + zonaDoLocal_(x.l);
    primeiro[k] = Math.min(primeiro[k] || Infinity, x.t); ultimo[k] = Math.max(ultimo[k] || 0, x.t);
    if (agora - x.t <= 20 * 60e3) (ativos[k] = ativos[k] || {})[x.nome] = 1;
  });
  const tz = Session.getScriptTimeZone(), hm = t => Utilities.formatDate(new Date(t), tz, 'dd/MM HH:mm');
  const crono = crono_();
  const prazo = crono.find(c => c.rod === 'PRAZO');
  const frentes = crono.filter(c => /^[123]$/.test(c.rod)).map(c => {
    const r = Number(c.rod), k = r + '|' + c.zona;
    const prev = P[k] || 0, feito = Math.min(D[k] || 0, prev);
    const esp = Math.max(0, Math.min(1, (agora - c.ini) / (c.fim - c.ini)));
    const comecou = agora >= c.ini;
    const antPend = r > 1 && (P[(r - 1) + '|' + c.zona] || 0) > (D[(r - 1) + '|' + c.zona] || 0);
    const real = prev ? feito / prev : (comecou && r > 1 && !antPend ? 1 : 0);
    const t0 = Math.min(c.ini, primeiro[k] || Infinity);
    const horas = Math.max((agora - t0) / 36e5, 0);
    const ritmo = horas > 0.05 && feito ? feito / horas : 0;            // linhas/h desde o início
    const falta = prev - feito;
    const hRest = (c.fim - agora) / 36e5;
    const necessario = falta > 0 && hRest > 0 ? falta / hRest : null;     // linhas/h para terminar no prazo
    const previsao = falta === 0 ? (ultimo[k] || null) : (ritmo ? agora + falta / ritmo * 36e5 : null);
    let status, indice = null;
    if (falta === 0 && (prev > 0 || (comecou && !antPend))) status = 'CONCLUÍDO';
    else if (agora < c.ini) status = feito ? 'ADIANTADO' : 'NÃO COMEÇOU';
    else {
      indice = esp > 0 ? real / esp : null;
      if (agora > c.fim) status = 'PRAZO VENCIDO';
      else if (indice === null || indice >= 1 - AND_TOL) status = indice !== null && indice > 1 + AND_TOL ? 'ADIANTADO' : 'NO PRAZO';
      else status = 'ATRASADO';
    }
    const aviso = [];
    if (r > cfg.rodada && agora >= c.ini && falta > 0) aviso.push('A ' + r + 'ª rodada ainda não foi liberada no app (rodada atual: ' + cfg.rodada + ').');
    if (comecou && antPend) aviso.push('A ' + (r - 1) + 'ª rodada desta zona ainda tem linha sem contar: o previsto da ' + r + 'ª pode crescer.');
    return { rod: r, zona: c.zona, equipe: c.equipe, ini: hm(c.ini), fim: hm(c.fim), iniMs: c.ini, fimMs: c.fim,
      previsto: prev, feito, falta, real, esperado: esp, indice, status,
      ritmo: Math.round(ritmo), necessario: necessario === null ? null : Math.ceil(necessario),
      previsao: previsao ? hm(previsao) : null, atrasoMin: previsao && falta > 0 ? Math.round((previsao - c.fim) / 60e3) : null,
      ativos: Object.keys(ativos[k] || {}), aviso };
  });
  // geral: frentes em andamento agora (ou com prazo vencido e linha pendente): contadas ÷ que deveriam estar contadas
  const iniciadas = frentes.filter(f => agora >= f.iniMs && (agora <= f.fimMs || f.falta > 0) && f.previsto > 0);
  const espLinhas = iniciadas.reduce((a, f) => a + f.previsto * f.esperado, 0);
  const feitoIni = iniciadas.reduce((a, f) => a + Math.min(f.feito, f.previsto), 0);
  const geral = {
    indice: espLinhas > 0 ? feitoIni / espLinhas : null,
    feito: frentes.reduce((a, f) => a + f.feito, 0), previsto: frentes.reduce((a, f) => a + f.previsto, 0),
    rodadas: [1, 2, 3].map(r => { const fs = frentes.filter(f => f.rod === r);
      return { rod: r, feito: fs.reduce((a, f) => a + f.feito, 0), previsto: fs.reduce((a, f) => a + f.previsto, 0) }; }),
    semZona: P['1|SEM ZONA'] || 0
  };
  geral.emAndamento = iniciadas.map(f => f.rod + 'ª ' + f.zona);
  return { nome: cfg.nome, status: cfg.status, rodada: cfg.rodada, agora: hm(agora), url: ScriptApp.getService().getUrl(),
    prazo: prazo ? hm(prazo.fim) : null, horasPrazo: prazo ? Math.round((prazo.fim - agora) / 36e5) : null, geral, frentes };
}

/** Página do andamento (chamada pelo doGet quando ?modo=andamento) */
function paginaAndamento_() {
  return HtmlService.createHtmlOutputFromFile('Andamento').setTitle('Inventário — Andamento')
    .addMetaTag('viewport', 'width=device-width, initial-scale=1, viewport-fit=cover');
}
