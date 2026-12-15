"""Gera dados/editais/pmpe-medico-2026.json a partir do Anexo II do Edital 001/2026 da PMPE (Instituto AOCP),
cargo 402, 2º Tenente QOM, Clínica Geral.

Uso: pdftotext -f 13 -l 14 edital.pdf anexo.txt && python scripts/edital_pmpe_medico.py anexo.txt

- Cada disciplina vira uma "prova" (como no SAEB), porque têm números de questões diferentes.
- Cada item numerado do edital é um assunto; as partes separadas por ";" viram subitens.
- O edital não traz o programa de Português na parte dos médicos: usamos o dos outros cargos (idêntico em todos).
- A numeração segue o edital, inclusive o salto do item 10 para o 12 em Gestão de Saúde.
"""
import json
import re
import sys
from pathlib import Path

t = Path(sys.argv[1]).read_text(encoding="utf-8").replace("\f", " ")
t = re.sub(r"\s+", " ", t)
t = re.sub(r"\.\s*\.\s*(\d)", r". \1", t)          # ". .20. Legislação"
comuns = t.index("CONHECIMENTOS COMUNS PARA")
clinica = t.index("QOM) CLÍNICA GERAL", comuns)


def trecho(ini: str, fim: str, de: int) -> str:
    i = t.index(ini, de) + len(ini)
    return t[i:t.index(fim, i)].strip()


DISC = [("1", trecho("Língua portuguesa:", "18. Variação linguística", t.rindex("Língua portuguesa:")) + " 18. Variação linguística."),
        ("2", trecho("História de Pernambuco:", "Gestão de Saúde:", comuns)),
        ("3", trecho("Gestão de Saúde:", "Saúde Pública: 1.", comuns)),
        ("4", "1." + trecho("Saúde Pública: 1.", "ANEXO III", comuns)),
        # o item 20 cai em outra coluna da página e o pdftotext o separa do resto
        ("5", re.split(r" 20\. | Recife, 29 de|AUTODECLARAÇÃO", t[t.index("específicos:", clinica) + 12:] + " ")[0].strip()
              + " 20. Legislação: 20.1. " + trecho("Legislação: 20.1. ", "PARA O CARGO DE", 0))]


def itens(corpo: str):
    """Itens '1. ', '2. '... em sequência (aceita pular um número, como no edital)."""
    marcas, n = [], 0
    for m in re.finditer(r"(?<![\d.])(\d{1,2})\. ?(?=[A-ZÁÉÍÓÚÂÊÔÃÕÇ“])", corpo):
        if n < int(m.group(1)) <= n + 2:
            n = int(m.group(1))
            marcas.append((n, m.start(), m.end()))
    for k, (n, _, b) in enumerate(marcas):
        yield n, corpo[b:marcas[k + 1][1] if k + 1 < len(marcas) else len(corpo)].strip()


def nome_curto(x: str) -> str:
    x = re.split(r":| \(| - |; |\. ", x.strip().rstrip("."))[0].strip()
    return x if len(x) <= 90 else x[:88].rsplit(" ", 1)[0] + "…"


def subitens(cod: str, x: str):
    if re.search(r"\d+\.1\. ", x):                                # legislação 20.1, 20.2...
        p = re.split(r"\d+\.\d+\. ", x)[1:]
    elif cod == "5.17":
        p = x.split(":", 1)[1].split(",")
    elif cod in ("2.1", "2.5"):
        p = re.split(r", (?![^(]*\))", x.split(" - ", 1)[1])
    elif ";" in x:
        corpo = x.split(":", 1)[1] if ":" in x and x.index(":") < x.index(";") else x
        p = re.split(r"; ?(?![^(]*\))", corpo)
    else:
        return []
    p = [s.strip().rstrip(".") for s in p if s.strip(" .")]
    return [{"codigo": f"{cod}.{i}", "texto": s[0].upper() + s[1:] + "."} for i, s in enumerate(p, 1)] if len(p) > 1 else []


assuntos = []
for d, corpo in DISC:
    for ordem, (n, x) in enumerate(itens(corpo), 1):
        cod = f"{d}.{n}"
        assuntos.append({"codigo": cod, "disciplina": d, "ordem": ordem, "nome": nome_curto(x),
                         "texto": x.rstrip(".") + ".", "subitens": subitens(cod, x)})

qtd = {d: sum(a["disciplina"] == d for a in assuntos) for d, _ in DISC}
assert qtd == {"1": 18, "2": 8, "3": 21, "4": 13, "5": 20}, qtd
destino = Path(__file__).resolve().parent.parent / "dados" / "editais" / "pmpe-medico-2026.json"
destino.write_text(json.dumps({
    "concurso": "pmpe-medico-2026",
    "fonte": "Edital de Abertura 001/2026 PMPE (Portaria Conjunta SAD/SDS 299, de 29/09/2026, Instituto AOCP), Anexo II, cargo 402",
    "assuntos": assuntos}, ensure_ascii=False, indent=1), encoding="utf-8")
print(qtd, "subitens:", sum(len(a["subitens"]) for a in assuntos))
