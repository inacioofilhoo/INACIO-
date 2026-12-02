"""Patch de segurança do public/reparos-externos.html (Central de Reparos Externos, Raphael Pereira).

Uso: python3 aplicar_patch.py ENTRADA SAIDA
1. Leaflet passa a vir do próprio site (/vendor/leaflet-1.9.4/), não de unpkg.com.
2. ${o.pr} (nº da PR na tela "Atualizar POs") passa por esc().
3. postMessage de navegação usa a origem do site em vez de "*".
4. Content-Security-Policy no <head>: só roda script do próprio arquivo (por hash) e do próprio site.
   Qualquer HTML injetado por dado (img onerror, <script>, javascript:) deixa de executar.
"""
import base64, hashlib, re, sys

entrada, saida = sys.argv[1], sys.argv[2]
html = open(entrada, encoding="utf-8").read()

def trocar(antigo, novo, vezes=1):
    global html
    n = html.count(antigo)
    if n != vezes:
        sys.exit(f"ERRO: esperado {vezes} ocorrência(s), achei {n}: {antigo[:80]!r}")
    html = html.replace(antigo, novo)

trocar('c.href="https://unpkg.com/leaflet@1.9.4/dist/leaflet.css"', 'c.href="/vendor/leaflet-1.9.4/leaflet.css"')
trocar('sc.src="https://unpkg.com/leaflet@1.9.4/dist/leaflet.js"', 'sc.src="/vendor/leaflet-1.9.4/leaflet.js"')
trocar('<td class="mono">${o.pr}</td>', '<td class="mono">${esc(o.pr)}</td>')
trocar('parent.postMessage({app:"reparos-externos",view:v,title:t},"*")',
       'parent.postMessage({app:"reparos-externos",view:v,title:t},location.origin)')

# 5. Terceiro administrador (Euller), incluído em rep_admins em 02/12/2026.
trocar("Inácio e Raphael", "Inácio, Raphael e Euller", 12)
trocar("Inácio and Raphael", "Inácio, Raphael and Euller", 6)

if "Content-Security-Policy" in html:
    sys.exit("ERRO: o arquivo já tem CSP")

def h(texto):
    return "'sha256-" + base64.b64encode(hashlib.sha256(texto.encode("utf-8")).digest()).decode() + "'"

scripts = re.findall(r"<script>(.*?)</script>", html, flags=re.S)
if len(scripts) != 4:
    sys.exit(f"ERRO: esperado 4 blocos <script> inline, achei {len(scripts)}")
handlers = ["this.select()", "go('novo')"]
for x in handlers:
    if html.count(f'onclick="{x}"') != 1:
        sys.exit(f"ERRO: handler {x} não encontrado")

csp = "; ".join([
    "default-src 'self'",
    "script-src 'self' 'unsafe-hashes' " + " ".join(h(s) for s in scripts) + " " + " ".join(h(x) for x in handlers),
    "style-src 'self' 'unsafe-inline'",
    "img-src 'self' data: blob: https://tile.openstreetmap.org",
    "font-src 'self' data:",
    "connect-src 'self'",
    "object-src 'none'",
    "base-uri 'none'",
    "form-action 'none'",
])
meta = f'<meta http-equiv="Content-Security-Policy" content="{csp}">'
trocar('<meta charset="utf-8">', '<meta charset="utf-8">\n' + meta)

open(saida, "w", encoding="utf-8").write(html)
print("ok", hashlib.sha256(html.encode("utf-8")).hexdigest())
