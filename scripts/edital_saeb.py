"""Gera dados/editais/saeb-2026.json a partir do Anexo I do Edital SAEB nº 04/2026 (Cesgranrio).

Uso: pdftotext -f 24 -l 26 edital.pdf anexo.txt && python scripts/edital_saeb.py anexo.txt

Cada disciplina do edital vira uma "prova" no Estudo Reverso, porque as disciplinas têm números de
questões e pesos diferentes (Português 10 x 1 ponto; Gestão Governamental 15 x 2 pontos...).
Regra dos assuntos:
- em geral, cada item X.Y do edital é um assunto, e os níveis abaixo dele viram subitens;
- em Gestão Governamental (8.13 a 8.16) e Economia (7.1, 7.2.1, 7.2.2) os itens pais são só títulos
  e os filhos são conteúdos grandes: aí os filhos viram assuntos (com o título do pai no nome).
"""
import json
import re
import sys
from pathlib import Path

AJUSTES = {"6.8": "Constituição do Estado da Bahia (Cap. XXIII “Do Negro”)"}
PROMOVER = {"8.13", "8.14", "8.15", "8.16", "7.1", "7.2", "7.2.1", "7.2.2"}

texto = Path(sys.argv[1]).read_text(encoding="utf-8")
texto = texto.replace("\f", " ")
texto = re.sub(r"-\n(?=[a-zà-ú])", "", texto)           # palavra quebrada no fim da linha
texto = re.sub(r"\s*\n\s*", " ", texto)
texto = re.sub(r"\s{2,}", " ", texto)
texto = texto.split("ANEXO I - DO CONTEÚDO PROGRAMÁTICO", 1)[1]
texto = texto.replace("Conhecimentos Gerais", " ").replace("Conhecimentos Específicos", " ")

# disciplinas: "1. Língua Portuguesa: ..."
blocos = re.split(r"(?:(?<=\s)|^)(\d{1,2})\. ([A-ZÁÉÍÓÚÂÊÔÃÕÇ][^:]{2,90}): ", texto)
disciplinas = []
for i in range(1, len(blocos), 3):
    disciplinas.append((blocos[i], blocos[i + 1].strip(), blocos[i + 2].strip()))
assert [d[0] for d in disciplinas] == [str(n) for n in range(1, 12)], [d[0] for d in disciplinas]

item_re = re.compile(r"(?:(?<=\s)|^)(\d{1,2}(?:\.\d{1,2})+)\. ")


def itens(corpo: str):
    partes = item_re.split(" " + corpo)
    out = []
    for i in range(1, len(partes), 2):
        out.append((partes[i], partes[i + 1].strip()))
    return out


def titulo(t: str) -> str:
    """Nome curto: até o primeiro ':' ou '.', no máximo ~90 caracteres."""
    t = t.strip().rstrip(".")
    m = re.match(r"^(.{3,90}?)[:.](\s|$)", t)
    nome = m.group(1) if m else t
    if len(nome) > 90:
        nome = nome[:88].rsplit(" ", 1)[0] + "…"
    return nome.strip()


assuntos = []
for num, nome_disc, corpo in disciplinas:
    lista = itens(corpo)
    codigos = [c for c, _ in lista]
    textos = dict(lista)
    pais = {c for c in codigos if any(o.startswith(c + ".") for o in codigos)}
    ordem = 0
    usados = set()
    for c, t in lista:
        if c in usados:
            continue
        nivel_pai = ".".join(c.split(".")[:-1])
        # assunto: item de 2º nível, ou filho de um pai promovido
        e_assunto = (c.count(".") == 1 and c not in PROMOVER) or (nivel_pai in PROMOVER and c not in PROMOVER)
        if not e_assunto:
            continue
        ordem += 1
        nome = titulo(t)
        if nivel_pai in PROMOVER and nivel_pai != num:
            cadeia = [titulo(textos[p]) for p in (".".join(c.split(".")[:k]) for k in range(2, c.count(".") + 1))
                      if p in textos]
            nome = " › ".join(cadeia + [nome])
        nome = AJUSTES.get(c, nome).replace("Desafios da economia brasileira e baiana › ", "").replace("Gestão Organizacional da Estratégia de Projetos e de Processos › ", "")
        subs = [{"codigo": o, "texto": textos[o].rstrip(".") + "."} for o in codigos
                if o.startswith(c + ".")] if c in pais else []
        usados.update(s["codigo"] for s in subs)
        assuntos.append({"codigo": c, "disciplina": num, "ordem": ordem, "nome": nome,
                         "texto": t.rstrip(".") + ".", "subitens": subs})

saida = {"concurso": "saeb-2026",
         "fonte": "Edital SAEB nº 04/2026, de 01/10/2026 (Cesgranrio), Anexo I — com as alterações de 23/10 e 11/11/2026",
         "assuntos": assuntos}
destino = Path(__file__).resolve().parent.parent / "dados" / "editais" / "saeb-2026.json"
destino.write_text(json.dumps(saida, ensure_ascii=False, indent=1), encoding="utf-8")
por = {}
for a in assuntos:
    por[a["disciplina"]] = por.get(a["disciplina"], 0) + 1
print(len(assuntos), "assuntos;", sum(len(a["subitens"]) for a in assuntos), "subitens;", por)
