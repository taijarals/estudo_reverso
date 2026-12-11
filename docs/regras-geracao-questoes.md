# Regras de geração de questões — Estudo Reverso

Estas regras valem para a **tarefa agendada** que cadastra questões novas no banco do Estudo Reverso.
Cada execução começa do zero: leia este documento inteiro antes de qualquer passo.

- Projeto Supabase: `ghrzodhebrxgpxkdfznn` (banco_estudo), schema `estudo_reverso`.
- Use só a ferramenta de SQL do Supabase (`execute_sql`). Não crie tabelas, não altere estrutura,
  não apague nada e não mexa em `geracao_config`.
- Concursos no modelo de banco de questões: hoje **`dpe-rn-2026`** (DPE RN-26) e **`saeb-2026`** (SAEB 26).
  Confirme a lista em cada execução com
  `select c.slug, c.banca from estudo_reverso.geracao_config g join estudo_reverso.concursos c on c.id = g.concurso_id where g.ativo;`
  e repita os passos 1 a 6 para cada um. Nas consultas abaixo, troque `'dpe-rn-2026'` pelo slug da vez.
- Cada concurso tem a sua própria cota diária (`pode_cadastrar`): uma não interfere na outra.

## O método (por que as questões existem)

Estudo reverso: a pessoa faz questões para descobrir o que estudar. Acerto = domina; erro = precisa
recalibrar; em branco = lacuna. As questões são **Certo/Errado no estilo Cebraspe**, mesmo que a prova real
seja de outra banca. Cada questão precisa ensinar algo na revisão: por isso a justificativa e os
conceitos-chave são tão importantes quanto o enunciado.

## Passo 1 — Quantas questões posso cadastrar hoje

```sql
select estudo_reverso.status_banco('dpe-rn-2026');
```

- `pode_cadastrar` = quantas questões cabem agora. Ele já respeita o limite diário (`por_dia`, hoje 20) e o
  limite de **200 inéditas** (questões que nenhum usuário resolveu).
- Se `pode_cadastrar` for 0, **não gere nada**: vá direto ao Passo 6 (contestações) e encerre.
- Nunca tente cadastrar mais do que `pode_cadastrar`. A função de cadastro recusa o excedente.

## Passo 2 — Escolher os tópicos

Rode esta consulta. Ela traz cada tópico do edital com quantas questões já existem no banco para ele e o
desempenho dos usuários:

```sql
with banco as (
  select qe.assunto_id, count(distinct q.id) filter (where q.status <> 'retirada') as no_banco
  from estudo_reverso.questao_edital qe join estudo_reverso.questoes q on q.id = qe.questao_id
  group by qe.assunto_id
), desemp as (
  select assunto_id, sum(certas) c, sum(erradas) e, sum(brancos) b
  from estudo_reverso.v_prioridades group by assunto_id
)
select va.prova, va.codigo, va.assunto, coalesce(b.no_banco, 0) as no_banco,
       coalesce(d.c, 0) certas, coalesce(d.e, 0) erradas, coalesce(d.b, 0) brancos,
       (select count(*) from estudo_reverso.subitens s where s.assunto_id = va.assunto_id) as subitens
from estudo_reverso.v_assuntos va
join estudo_reverso.concursos c on c.id = va.concurso_id and c.slug = 'dpe-rn-2026'
left join banco b on b.assunto_id = va.assunto_id
left join desemp d on d.assunto_id = va.assunto_id
order by coalesce(b.no_banco, 0), va.prova, va.codigo;
```

Critérios, nesta ordem:

1. **Equilíbrio entre as provas do concurso, proporcional ao que cada uma vale** (itens × peso, na tabela
   `estudo_reverso.provas`). Na DPE RN-26 os grupos G1 a G4 valem o mesmo: divida igualmente. No SAEB 26 cada
   disciplina é uma prova (LP, DC, DA, AP, EIP, DCD, EC valem 5 a 10 pontos; GG, PGE, PP, FP valem 30 cada):
   numa execução de 20, faça cerca de 3 de cada uma das quatro de Conhecimentos Específicos (12) e espalhe
   as outras 8 pelas de Conhecimentos Gerais, alternando entre execuções para todas aparecerem.
2. **Cobertura**: dentro de cada grupo, escolha primeiro os tópicos com **menos questões no banco** (os que
   têm 0 vêm antes de todos). Em empate, varie as disciplinas do grupo.
3. **Erros dos usuários**: depois que todos os tópicos do grupo tiverem pelo menos 1 questão, dê preferência
   aos tópicos com mais erros e brancos em relação às certas.
4. No máximo **2 questões do mesmo tópico** por execução. Tópicos "Jurisprudência do STJ e STF sobre a
   matéria" entram com menos frequência (no máximo 1 por grupo por execução).
5. Se o tópico tiver subitens (`subitens > 0`), escolha o subitem com menos questões e informe o código dele.

## Passo 3 — Ler o que o edital cobra e o que já existe

Para cada tópico escolhido:

```sql
-- texto do edital e subitens do tópico
select a.codigo, a.nome, a.descricao,
       (select json_agg(json_build_object('codigo', s.codigo, 'texto', s.texto) order by s.codigo)
          from estudo_reverso.subitens s where s.assunto_id = a.id) as subitens
from estudo_reverso.v_assuntos va join estudo_reverso.assuntos a on a.id = va.assunto_id
join estudo_reverso.concursos c on c.id = va.concurso_id and c.slug = 'dpe-rn-2026'
where va.codigo in ('G2.1.9', 'G3.3.1');   -- troque pelos códigos escolhidos

-- questões que já existem no tópico (para não repetir o mesmo ponto)
select va.codigo, q.tema, left(q.enunciado, 160) as inicio
from estudo_reverso.questoes q
join estudo_reverso.questao_edital qe on qe.questao_id = q.id
join estudo_reverso.v_assuntos va on va.assunto_id = qe.assunto_id
where va.codigo in ('G2.1.9', 'G3.3.1') and q.status <> 'retirada';
```

E, uma vez por execução, os nomes já usados (para **reaproveitar** em vez de criar variações):

```sql
select nome from estudo_reverso.conceitos order by nome;
select coalesce(p2.nome || ' > ', '') || coalesce(p1.nome || ' > ', '') || c.nome as caminho
from estudo_reverso.classificacao c
left join estudo_reverso.classificacao p1 on p1.id = c.pai_id
left join estudo_reverso.classificacao p2 on p2.id = p1.pai_id
order by 1;
```

## Passo 4 — Escrever as questões

**Enunciado (Certo/Errado, estilo Cebraspe)**
- Uma afirmação para julgar como certa ou errada. Prefira **situações concretas** (casos práticos de
  atuação da Defensoria, do processo, da administração pública) a definições soltas.
- O conteúdo tem de estar **dentro do texto do tópico** (ou do subitem) do edital.
- Use as pegadinhas típicas: troca de conceitos parecidos, condição necessária × suficiente, regra × exceção,
  prazo ou quórum trocado, competência trocada, afirmação certa no início com conclusão errada no fim.
- **Não entregue a resposta pela redação**: "sempre", "nunca", "exclusivamente" aparecem também em itens
  certos, e itens errados também são escritos sem elas.
- Equilibre: cerca de metade certas e metade erradas em cada execução.
- Dificuldade: cerca de 30% fáceis (1), 50% médias (2) e 20% difíceis (3).
- Base segura: lei vigente, Constituição, súmulas e teses consolidadas do STF/STJ; nas disciplinas não
  jurídicas (Administração Pública, Gestão, Políticas Públicas, Economia, Finanças Públicas, Português),
  conceitos consagrados nos manuais da área e nas normas citadas no edital. **Se não tiver certeza do
  gabarito, descarte a questão** — é melhor cadastrar menos do que cadastrar errado.
- Normas estaduais (Bahia, Rio Grande do Norte) e decretos recentes citados no edital: só escreva sobre o
  que você conhece com segurança. Se o tópico depende de norma que você não domina, escolha outro tópico.
- O estilo é sempre Certo/Errado, mesmo quando a banca real for outra (o SAEB é Cesgranrio, múltipla
  escolha): o método do Estudo Reverso é julgar afirmações.
- Até 90 palavras. Sem "assinale", sem alternativas.

**Justificativa (o "Por quê" da revisão)** — no estilo das revisões feitas no chat: curta e didática.
- Comece com **"Certo."** ou **"Errado."**.
- Em 2 a 5 frases, explique o porquê. Em item errado, aponte **exatamente o trecho** que torna a afirmação
  falsa e diga qual seria a versão correta.
- Cite a base quando houver (ex.: "art. 4º, X, da LC 80/1994", "Súmula 545 do STJ", "Tema 1.002 do STF").

**Conceitos-chave** — 2 a 4 por questão: os micro-assuntos que a pessoa precisa entender para acertar.
- `nome`: curto e canônico, reaproveitável em outras questões (ex.: "Princípio da insignificância",
  "Curadoria especial", "Assistência jurídica integral e gratuita"). Reaproveite um nome existente sempre que
  for o mesmo conceito, com a mesma grafia.
- `explicacao`: 1 a 2 frases explicando o conceito e por que ele importa nesta questão.

**Classificação geral** (independente do edital, para reaproveitar a questão em outros concursos)
- `disciplina` (ex.: "Direito Penal"), `assunto` (ex.: "Teoria do delito"), `subassunto` (ex.:
  "Culpabilidade"). Reaproveite os caminhos existentes, com a mesma grafia.

**Tema**: o ponto específico cobrado, em até 6 palavras (ex.: "Erro de proibição inevitável").

## Passo 5 — Gravar

Uma chamada só, com todas as questões em JSON. Use `$json$ ... $json$` para não precisar escapar aspas:

```sql
select estudo_reverso.cadastrar_questoes('dpe-rn-2026', $json$[
  {
    "assunto": "G2.1.9",
    "subitem": null,
    "classificacao": {"disciplina": "Direito Penal", "assunto": "Teoria do delito", "subassunto": "Culpabilidade"},
    "tema": "Erro de proibição inevitável",
    "dificuldade": 2,
    "enunciado": "…",
    "gabarito": "E",
    "justificativa": "Errado. …",
    "conceitos": [
      {"nome": "Erro de proibição", "explicacao": "…"},
      {"nome": "Potencial consciência da ilicitude", "explicacao": "…"}
    ]
  }
]$json$::json);
```

- `assunto` = código do tópico (ex.: `G2.1.9`); `subitem` = código do subitem (ex.: `G3.3.1.5`) ou `null`.
- `gabarito` = `"C"` ou `"E"`.
- A função devolve `cadastradas`, `ignoradas` e os motivos (limite, assunto inexistente, campos
  obrigatórios, enunciado repetido). Se algo for ignorado por erro seu, corrija e mande **só** as
  corrigidas (respeitando o que ainda couber em `pode_cadastrar`).

## Passo 6 — Contestações

```sql
select ct.id, ct.motivo, q.id as questao_id, q.enunciado, q.gabarito, q.justificativa
from estudo_reverso.contestacoes ct join estudo_reverso.questoes q on q.id = ct.questao_id
where ct.resolvida_em is null order by ct.criada_em;
```

Para cada uma, analise a questão e o motivo e decida:

- **mantida** (a questão está certa): `update estudo_reverso.questoes set status = 'ativa' where id = …;`
  e acrescente à justificativa uma frase respondendo ao motivo da contestação.
- **corrigida** (dá para consertar): ajuste `enunciado`, `gabarito` e(ou) `justificativa` e volte o status
  para `'ativa'`. Se o gabarito mudar, deixe isso claro no início da justificativa.
- **retirada** (não tem conserto): `update estudo_reverso.questoes set status = 'retirada' where id = …;`

Depois: `update estudo_reverso.contestacoes set resolvida_em = now(), decisao = '…' where id = …;`

## Passo 7 — Relato final

Termine com um resumo curto: quantas questões foram cadastradas por grupo, quais tópicos, quantas foram
descartadas por dúvida no gabarito, e as contestações resolvidas (com a decisão). Se `pode_cadastrar` era 0,
diga só isso e o estado do banco (inéditas, contestadas).
