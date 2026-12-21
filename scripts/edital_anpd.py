"""Gera dados/editais/anpd-2026.json a partir do item 17 do Edital nº 1 - ANPD, de 18/12/2026 (Cebraspe),
Especialista em Regulação de Proteção de Dados - Cargo 1 (Formação Dados e Regulação, slug anpd-2026) ou
Cargo 3 (Qualquer Formação, slug anpd-2026-c3). Os dois têm a mesma P1 (conhecimentos básicos).

Uso: pdftotext -f 11 -l 13 edital.pdf objetos.txt && python scripts/edital_anpd.py objetos.txt [c1|c3]

- P1 (Conhecimentos básicos, 50 itens) e P2 (Conhecimentos específicos do Cargo 1, 70 itens), como na CGU.
- Cada item numerado do edital ("1 ", "2 ") é um assunto (código P1.d.n); os subitens "1.1", "1.2" viram subitens.
"""
import json
import re
import sys
from pathlib import Path

t = Path(sys.argv[1]).read_text(encoding="utf-8")
# tira cabeçalhos de página do DOU
t = re.sub(r"\n\d{3}\n\nDocumento assinado digitalmente.*?ISSN 1677-7069\n", "\n", t, flags=re.S)
t = re.sub(r"\s+", " ", t)

CARGO = sys.argv[2] if len(sys.argv) > 2 else "c1"
SECOES = [
    ("P1.1", "Língua Portuguesa", "LÍNGUA PORTUGUESA:", "ÉTICA PÚBLICA E RESPONSABILIDADE PROFISSIONAL:"),
    ("P1.2", "Ética Pública e Responsabilidade Profissional", "ÉTICA PÚBLICA E RESPONSABILIDADE PROFISSIONAL:",
     "NOÇÕES DE REGULAÇÃO E AGÊNCIAS REGULADORAS:"),
    ("P1.3", "Noções de Regulação e Agências Reguladoras", "NOÇÕES DE REGULAÇÃO E AGÊNCIAS REGULADORAS:",
     "NOÇÕES DE DIREITO ADMINISTRATIVO:"),
    ("P1.4", "Noções de Direito Administrativo", "NOÇÕES DE DIREITO ADMINISTRATIVO:", "NOÇÕES DE PROTEÇÃO DE DADOS PESSOAIS,"),
    ("P1.5", "Proteção de Dados Pessoais, Crianças e Adolescentes no Ambiente Digital e Plataformas Digitais",
     "OBRIGAÇÕES DAS PLATAFORMAS DIGITAIS:", "17.2.3 CONHECIMENTOS ESPECÍFICOS"),
]
P2_C1 = [
    ("P2.1", "Estatística, Programação e Análise de Dados", "ESTATÍSTICA, PROGRAMAÇÃO E ANÁLISE DE DADOS:",
     "APRENDIZADO DE MÁQUINA E INTELIGÊNCIA ARTIFICIAL:"),
    ("P2.2", "Aprendizado de Máquina e Inteligência Artificial", "APRENDIZADO DE MÁQUINA E INTELIGÊNCIA ARTIFICIAL:",
     "CIÊNCIA DE DADOS:"),
    ("P2.3", "Ciência de Dados", "CIÊNCIA DE DADOS:", "ECONOMIA:"),
    ("P2.4", "Economia", "ECONOMIA:", "REGULAÇÃO: 1 Modelos"),
    ("P2.5", "Regulação", "REGULAÇÃO: 1 Modelos", "CARGO 2:"),
]
P2_C3 = [
    ("P2.1", "Gestão de Riscos, Governança e Conformidade", "GESTÃO DE RISCOS, GOVERNANÇA E CONFORMIDADE:",
     "METODOLOGIA DE PESQUISA E PRODUÇÃO DE CONHECIMENTO:"),
    ("P2.2", "Metodologia de Pesquisa e Produção de Conhecimento", "METODOLOGIA DE PESQUISA E PRODUÇÃO DE CONHECIMENTO:",
     "POLÍTICAS PÚBLICAS DIGITAIS:"),
    ("P2.3", "Políticas Públicas Digitais", "POLÍTICAS PÚBLICAS DIGITAIS:", "GESTÃO PÚBLICA:"),
    ("P2.4", "Gestão Pública", "GESTÃO PÚBLICA:", "DIREITO CONSTITUCIONAL E ADMINISTRATIVO:"),
    ("P2.5", "Direito Constitucional e Administrativo", "DIREITO CONSTITUCIONAL E ADMINISTRATIVO:", "CARGO 4:"),
]
SECOES += P2_C1 if CARGO == "c1" else P2_C3
SLUG = "anpd-2026" if CARGO == "c1" else "anpd-2026-c3"
MAI = "A-ZÁÉÍÓÚÂÊÔÃÕÇ"


def corpo(ini, fim):
    i = t.index(ini) + len(ini)
    if ini.startswith("REGULAÇÃO: 1"):
        i -= len(" 1 Modelos")
    return t[i:t.index(fim, i)].strip()


def itens(c):
    """Itens de primeiro nível em sequência: '1 Texto', '2. Texto'."""
    marcas, n = [], 0
    for m in re.finditer(rf"(?<![\d.,º/])(\d{{1,2}})\.? (?=[{MAI}])", c):
        if int(m.group(1)) == n + 1:
            n += 1
            marcas.append((n, m.start(), m.end()))
    for k, (n, _, b) in enumerate(marcas):
        yield n, c[b:marcas[k + 1][1] if k + 1 < len(marcas) else len(c)].strip()


def separar(n, x):
    """Divide o texto do item em cabeça e subitens n.1, n.2..."""
    marcas, k = [], 0
    for m in re.finditer(rf"(?<![\d.º/]){n}\.(\d{{1,2}})\.? (?=\S)", x):
        if int(m.group(1)) == k + 1:
            k += 1
            marcas.append((k, m.start(), m.end()))
    # P1.3 item 1 começa em "1.1" (não há "1.0") e o item 4 da P2.1 também; o mesmo serve para todos
    cabeca = x[:marcas[0][1]].strip() if marcas else x.strip()
    subs = [(k, x[b:marcas[i + 1][1] if i + 1 < len(marcas) else len(x)].strip()) for i, (k, _, b) in enumerate(marcas)]
    return cabeca, subs


def nome_curto(cab, subs):
    x = cab.strip().rstrip(".:") or (subs[0][1] if subs else "")
    x = re.split(r"\. |: (?=[A-ZÁÉÍÓÚa-z])", x)[0].strip().rstrip(".")
    return x if len(x) <= 90 else x[:88].rsplit(" ", 1)[0] + "…"


NOMES = {  # nomes curtos onde o corte automático fica ruim
    "P1.2.1": "Decreto 1.171/1994: fundamentos da ética pública",
    "P1.2.2": "Lei 8.112/1990: deveres profissionais",
    "P1.3.13": "LINDB (Decreto-Lei nº 4.657/1942, arts. 20 a 30)",
    "P1.4.10": "Lei de Acesso à Informação (Lei 12.527/2011, Decretos 7.724 e 7.845/2012)",
    "P1.5.3": "Proteção de crianças e adolescentes em ambientes digitais (ECA Digital, Decreto 12.880/2026)",
    "P1.5.4": "Marco Civil da Internet e Decretos 12.975/2026 e 12.976/2026",
    "P2.5.6": "Agenda regulatória, planejamento, AIR e ARR (Decreto 10.411/2020)",
}
assuntos, disciplinas = [], []
for cod_d, nome_d, ini, fim in SECOES:
    disciplinas.append({"codigo": cod_d, "nome": nome_d})
    for ordem, (n, x) in enumerate(itens(corpo(ini, fim)), 1):
        cab, subs = separar(n, x)
        cod = f"{cod_d}.{n}"
        assuntos.append({
            "codigo": cod, "disciplina": cod_d, "ordem": ordem, "nome": NOMES.get(cod, nome_curto(cab, subs)),
            "texto": x.rstrip(" .") + ".",
            "subitens": [{"codigo": f"{cod}.{k}", "texto": s[0].upper() + s[1:].rstrip(" .") + "."} for k, s in subs],
        })

qtd = {d["codigo"]: sum(a["disciplina"] == d["codigo"] for a in assuntos) for d in disciplinas}
print(qtd)
esperado = {"P1.1": 7, "P1.2": 3, "P1.3": 14, "P1.4": 11, "P1.5": 5}
esperado |= ({"P2.1": 5, "P2.2": 6, "P2.3": 11, "P2.4": 3, "P2.5": 6} if CARGO == "c1"
             else {"P2.1": 4, "P2.2": 7, "P2.3": 7, "P2.4": 6, "P2.5": 5})
assert qtd == esperado, qtd
destino = Path(__file__).resolve().parent.parent / "dados" / "editais" / f"{SLUG}.json"
destino.write_text(json.dumps({
    "concurso": SLUG,
    "fonte": "Edital nº 1 - ANPD, de 18/12/2026 (DOU de 21/12/2026, Cebraspe), item 17: conhecimentos básicos e "
             "conhecimentos específicos do " + ("Cargo 1 (Formação: Dados e Regulação)" if CARGO == "c1"
                                                else "Cargo 3 (Formação: Qualquer Formação)"),
    "assuntos": assuntos}, ensure_ascii=False, indent=1) + "\n", encoding="utf-8")
print(len(assuntos), "assuntos,", sum(len(a["subitens"]) for a in assuntos), "subitens ->", destino)
