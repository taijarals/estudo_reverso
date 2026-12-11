"""Lê o conteúdo programático do edital DPE RN 2026 e gera os assuntos (tópicos) e subitens."""
import json, re, sys
txt = open(sys.argv[1], encoding="utf-8").read()
# junta as linhas; palavras partidas por hífen no fim da linha ficam juntas
txt = re.sub(r"-\n(?=[a-zà-ú])", "", txt)
txt = re.sub(r"\[page \d+ of \d+\]", " ", txt)
txt = re.sub(r"\s*\n\s*", " ", txt)
txt = re.sub(r"\s{2,}", " ", txt)
ini = txt.index("BLOCO I DIREITO CONSTITUCIONAL:")
fim = txt.index("Francisco Sidney")
txt = txt[ini:fim]

DISC = [("G1.1", "DIREITO CONSTITUCIONAL:"), ("G1.2", "DIREITO ADMINISTRATIVO:"),
        ("G1.3", "PRINCÍPIOS INSTITUCIONAIS DA DEFENSORIA PÚBLICA:"),
        ("G2.1", "DIREITO PENAL:"), ("G2.2", "DIREITO PROCESSUAL PENAL:"), ("G2.3", "EXECUÇÃO PENAL:"),
        ("G3.1", "DIREITO CIVIL:"), ("G3.2", "DIREITO PROCESSUAL CIVIL:"), ("G3.3", "DIREITO DO CONSUMIDOR:"),
        ("G4.1", "DIREITOS HUMANOS:"), ("G4.2", "DIREITOS DIFUSOS E COLETIVOS:"),
        ("G4.3", "DIREITO DA CRIANÇA E DO ADOLESCENTE:")]
pos = []
for cod, cab in DISC:
    p = txt.index(cab, pos[-1][1] if pos else 0)
    pos.append((cod, p, p + len(cab)))
blocos = {}
for i, (cod, p, q) in enumerate(pos):
    e = pos[i + 1][1] if i + 1 < len(pos) else len(txt)
    corpo = txt[q:e]
    corpo = re.sub(r"\s*BLOCO I+V?\s*$", "", corpo).strip()
    blocos[cod] = corpo

UP = "A-ZÁÉÍÓÚÂÊÔÃÕÇ"
def topicos(corpo, cod):
    """Corta nos números 1, 2, 3... em sequência (o número precisa vir solto e seguido de maiúscula)."""
    achados, n, i = [], 1, 0
    while True:
        m = re.compile(rf"(?<![\d./§ºª\-])\b{n}\s+(?=[{UP}]|100 Regras)").search(corpo, i)
        if not m:
            break
        achados.append((str(n), m.start(), m.end()))
        i, n = m.end(), n + 1
        # Direito Penal repete o número 16 (16 legislação especial; 16 crimes de tortura)
        if cod == "G2.1" and n == 17:
            m2 = re.compile(r"(?<![\d./§ºª\-])\b16\s+(?=Crimes de Tortura)").search(corpo, i)
            if m2:
                achados.append(("16A", m2.start(), m2.end()))
                i = m2.end()
    out = []
    for k, (num, s, e) in enumerate(achados):
        fim_ = achados[k + 1][1] if k + 1 < len(achados) else len(corpo)
        out.append((num, corpo[e:fim_].strip()))
    return out

def separar_subitens(num, texto):
    """'1 Direito do consumidor. 1.1 Natureza... 1.1.1 ...' -> cabeça e subitens n.m (níveis abaixo ficam juntos)."""
    if not num.isdigit():
        return texto, []
    pat = re.compile(rf"(?<![\d.])({num}\.(\d+))\s+(?=[{UP}])")
    ms = list(pat.finditer(texto))
    # só os que formam sequência 1, 2, 3...
    seq, esperado = [], 1
    for m in ms:
        if int(m.group(2)) == esperado:
            seq.append(m); esperado += 1
    if not seq:
        return texto, []
    cabeca = texto[:seq[0].start()].strip()
    subs = []
    for k, m in enumerate(seq):
        fim_ = seq[k + 1].start() if k + 1 < len(seq) else len(texto)
        subs.append((m.group(2), texto[m.end():fim_].strip()))
    return cabeca, subs

def curto(t, lim=95):
    t = t.strip().rstrip(".")
    primeira = re.split(r"(?<=[a-zà-ú\)])\.\s+(?=[" + UP + r"])", t)[0]
    primeira = primeira.rstrip(".:; ")
    if len(primeira) > lim:
        corte = primeira[:lim].rsplit(" ", 1)[0].rstrip(",;:")
        primeira = corte + "…"
    return primeira

res = []
for cod, corpo in blocos.items():
    ts = topicos(corpo, cod)
    for ordem, (num, texto) in enumerate(ts, 1):
        cabeca, subs = separar_subitens(num, texto)
        texto_limpo = texto.strip()
        nome = curto(cabeca if cabeca else texto_limpo)
        res.append({"disc": cod, "num": num, "ordem": ordem, "nome": nome, "texto": texto_limpo,
                    "subitens": [{"num": s, "texto": t.rstrip()} for s, t in subs]})
json.dump(res, open(sys.argv[2], "w", encoding="utf-8"), ensure_ascii=False, indent=1)
from collections import Counter
c = Counter(r["disc"] for r in res)
print(dict(c), "total", len(res), "subitens", sum(len(r["subitens"]) for r in res))
