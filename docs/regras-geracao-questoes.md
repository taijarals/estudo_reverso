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
  **Exceção: cada concurso pode ter a sua própria tarefa agendada.** Se o prompt da tarefa disser quais
  concursos ela gera (ex.: "só `dpe-rn-2026`" ou "só `saeb-2026`"), gere apenas esses. Hoje o SAEB 26 tem
  tarefa própria (projeto EPPGG_Estudo_reverso) e a tarefa "Gerar questões DPE RN-26" cuida só da DPE.
- **PMPE Médico (`pmpe-medico-2026`)** também tem tarefa própria, que gera só para ele. Siga o perfil "PMPE Médico — Instituto
  AOCP" e a seção "Conferência clínica": nesse concurso, elas valem mais que as regras gerais.
- **ANPD 2026 (`anpd-2026`)** também tem tarefa própria, que gera só para ele. Siga o perfil "ANPD 2026 — Cebraspe C/E" e a
  seção "Conferência de normas (ANPD)": nesse concurso, elas valem mais que as regras gerais.
- **ANPD 2026 — Cargo 3 (`anpd-2026-c3`)** tem tarefa própria e cota de **40 por dia** (o Cargo 1,
  `anpd-2026`, segue com 60). Os dois são concursos irmãos: siga também a seção "Concursos irmãos (ANPD C1 e C3)".
- Cada concurso tem a sua própria cota diária (`pode_cadastrar`): uma não interfere na outra.

## O método (por que as questões existem)

Estudo reverso: a pessoa faz questões para descobrir o que estudar. Acerto = domina; erro = precisa
recalibrar; em branco ("não sei") = lacuna. Cada questão precisa ensinar algo na revisão: por isso a
justificativa e os conceitos-chave são tão importantes quanto o enunciado.

Há dois tipos de questão, e os dois devem soar como a **banca real** do concurso (veja "Perfil de cada
banca", abaixo):

- **Certo/Errado (`"tipo": "ce"`) — o diagnóstico.** Uma afirmação, um ponto do edital. É o tipo principal,
  porque mostra com precisão o que a pessoa não domina. Mesmo quando a prova real é de múltipla escolha,
  escreva cada item **como se fosse uma alternativa daquela banca**: mesmo tipo de pegadinha, mesmo grau de
  literalidade, mesmos temas preferidos.
- **Múltipla escolha (`"tipo": "me"`) — o simulado no formato da prova.** Cinco alternativas (A a E), uma
  correta, no estilo da banca. Serve para treinar leitura, eliminação e ritmo. Só para concursos cuja prova
  real é de múltipla escolha (hoje: DPE RN-26 e PMPE Médico). Na CGU e na ANPD (Cebraspe C/E), só `ce`. **No SAEB 26, por decisão do
  usuário, por enquanto só `ce`**, escritas como alternativas da Cesgranrio.

## Perfil de cada banca

Consulte `select slug, banca, penaliza_erro from estudo_reverso.concursos;`. `penaliza_erro = false` quer dizer
que na prova real errar não desconta.

**DPE RN-26 — Cebraspe, múltipla escolha (5 opções, uma correta, erro não desconta; 100 questões em 4 grupos).**
O padrão das provas de Defensor do Cebraspe (DPE AC 2024, DPE RO 2022, DPE PE e DPE AL 2017):
- Muita **"Situação hipotética"**: um caso curto com nomes (João procurou a Defensoria…) seguido de "Nessa
  situação hipotética, à luz da jurisprudência do STF/STJ, assinale a opção correta" ou "…a modalidade de
  intervenção é".
- Peso forte de **jurisprudência** (STF, STJ, repetitivos, repercussão geral), além da lei seca.
- Perspectiva **institucional e crítica** da Defensoria: prerrogativas, autonomia, atuação coletiva e
  estratégica, vulnerabilidades, criminologia crítica, garantismo.
- Alternativas longas e próximas entre si; as erradas costumam trocar um requisito, um prazo, a competência
  ou o entendimento do tribunal (STF × STJ, tese superada × atual).
- **Jurisprudência recente tem caído muito** (julgados dos últimos 2 anos, informativos, teses novas de
  repetitivos e de repercussão geral, viradas de entendimento). Veja a seção "Jurisprudência recente", abaixo.

## Jurisprudência recente (DPE RN-26 e outros concursos jurídicos)

Vale para concursos com `banca = 'Cebraspe'` e disciplinas jurídicas. Hoje, só para a DPE RN-26.

**Quando usar.** Use sempre que fizer sentido, isto é, quando o tópico escolhido no Passo 2 tem um julgado
recente relevante: uma tese nova, uma mudança de entendimento ou um ponto que a Defensoria discute (execução
penal, prisão e cautelares, nulidades, provas, tráfico e insignificância, ANPP, família e alimentos, saúde,
moradia, consumidor, ECA, custos vulnerabilis, prerrogativas da Defensoria). Não force: se o tópico é de lei
seca ou de conceito, escreva a questão normal.

**Meta por execução:** cerca de **30% das questões da DPE** (por exemplo, 12 de 40) baseadas em jurisprudência
recente, espalhadas pelos 4 grupos. Dê preferência aos tópicos em que os usuários mais erram (Passo 2, critério 3).
A questão continua ligada ao **tópico específico** do edital (ex.: "Dos regimes", "Nulidades"), e não ao tópico
genérico "Jurisprudência do STJ e STF sobre a matéria", que segue com o limite do Passo 2.

**"Recente"** = julgado ou tese **de 2025 em diante**. Teses mais antigas ainda vigentes continuam valendo como
jurisprudência comum.

**Confira na web antes de escrever (obrigatório).** Seu conhecimento pode estar desatualizado, e jurisprudência
muda. Para cada questão de jurisprudência recente:
1. Procure o julgado em fonte oficial: informativos do STF (portal.stf.jus.br) e do STJ
   (processo.stj.jus.br/jurisprudencia/externo/informativo, scon.stj.jus.br), páginas de temas de repercussão
   geral e de repetitivos, e notícias dos próprios tribunais (stf.jus.br, stj.jus.br). Sites de resumo (como Dizer
   o Direito) servem para achar o julgado, mas o gabarito se confere na fonte oficial.
2. Confirme: tribunal, órgão julgador (Plenário, Turma, Seção), número do processo ou do tema, data do julgamento,
   número do informativo e a **tese exata**.
3. Verifique se **não foi superada** depois e se o julgamento terminou: voto isolado, pedido de vista, julgamento
   suspenso ou embargos com efeito modificativo pendentes **não** servem de base para o gabarito.
4. Se não conseguir conferir tudo isso, **descarte** a questão e escreva outra (do mesmo tópico, sem a parte recente,
   ou de outro tópico).

**Como escrever.**
- Situação hipotética com nomes, no estilo do Cebraspe, terminando em "à luz da jurisprudência do STF/STJ".
- As erradas trocam exatamente o que a banca troca: **tese superada × tese atual**, STF × STJ, requisito ou
  marco temporal da tese, alcance da modulação de efeitos, regra × exceção fixada no julgado.
- `justificativa`: depois de "Certo."/"Errado." (ou "Gabarito X."), cite o julgado assim:
  **"(STJ, 3ª Seção, REsp 1.234.567/SP, Tema 1.234, j. 10/4/2026, Info 850)"**. Se houve virada de entendimento,
  diga qual era a posição antiga e qual é a atual.
- `tema`: comece com **"Juris recente:"** (ex.: "Juris recente: falta grave e prescrição"), para dar para
  filtrar e revisar depois.
- Inclua entre os conceitos-chave o nome canônico da tese (ex.: "Tema 1.141 do STJ").
- No relato do Passo 7, diga quantas questões de jurisprudência recente entraram e quantas foram descartadas por
  não ter sido possível conferir o julgado.

**SAEB 26 — Cesgranrio, múltipla escolha (5 opções, erro não desconta; 40 gerais × 1 + 60 específicas × 2).**
Leitura das 70 questões do CNU 2024, Bloco 7 (Cesgranrio, manhã 20 + tarde 50), feita em 13/12/2026:
- Na **tarde** (específicas), predominam questões **conceituais** (cerca de 55%: "qual conceito corresponde
  à descrição", tipologias, funções), seguidas de **casos práticos curtos** (cerca de 20%: um órgão, um
  gestor, uma situação e a ferramenta ou regra certa), **literalidade de norma** (cerca de 12%) e **cálculo**
  (cerca de 8%: estatística com histograma/amostragem e contas de orçamento). Negativa ("NÃO") e associação
  de colunas (I a IV) aparecem pouco.
- Na **manhã** (gerais), a **literalidade** pesa mais (cerca de 40%: LAI, DL 200, LDO, governo digital,
  texto da CF), com conceito e interpretação de dados.
- Temas que mais apareceram: orçamento e finanças (10, contando a manhã), políticas públicas (tipologias,
  atores, múltiplos fluxos, racionalidade), gestão documental/arquivística, gestão de riscos, logística e
  patrimônio, liderança, governo digital e IA, estatística aplicada, planejamento estratégico/OKR. Esses
  sinais estão em `assunto_incidencia`.
- Ao escrever um item C/E do SAEB, imite essas formas: o item certo descreve o conceito como a alternativa
  correta faria; o item errado troca o conceito vizinho, o ator, o número ou o marco.

Padrões gerais da Cesgranrio:
- Cerca de 40% das questões são de **literalidade de lei** (artigo, prazo, número exato); os distratores
  trocam só o número, o prazo ou o marco (ex.: posse × publicação).
- Cerca de 35% são **conceituais/de autor** (Chiavenato, Kingdon, Secchi, Weber, Bresser-Pereira, Ipea):
  "qual conceito corresponde à descrição".
- Cerca de 20% têm **comando negativo** ("exceto", "incorreta"): lista de afirmações certas com uma trocada.
- Também aparecem: **I, II e III** ("está correto o que se afirma em"), **casos curtos** com um ator e uma
  regra a aplicar, **termo × definição** (BSC × OKR, tipos de accountability) e, em específicas, **contas
  simples** com tabela (média, mediana, percentual).
- Distratores plausíveis: **ator ou instituição trocada** (Congresso × Tribunal de Contas), princípio vizinho,
  palavras absolutas ("sempre", "apenas", "independentemente").
- Enunciados objetivos e curtos; pouca jurisprudência; Português centrado em interpretação de texto.

**PMPE Médico — Instituto AOCP, múltipla escolha (5 opções, erro não desconta; 70 questões de 1 ponto).**
Base: prova da PM-GO 2022, 2º Tenente Médico Clínica Geral (Instituto AOCP, 40 questões de Medicina). É uma prova só:
trate como ponto de partida e atualize este perfil quando outras forem lidas.
- **Medicina:** conceito direto (18 de 40), caso clínico curto (13), comando negativo "INCORRETA"/"NÃO" (6) e associação (3).
- Gosta de **escores e critérios** (Glasgow, SOFA, CRB-65, Child-Pugh, CHA2DS2-VASc), conduta e primeira escolha de
  tratamento, contraindicações e intoxicações com o antídoto.
- **Distratores:** fármaco ou diagnóstico plausível da mesma área, mas errado para o quadro; alternativa com duas medicações em
  que só uma serve; critério de um escore trocado por outro parecido; achado de doença vizinha.
- **Gestão de Saúde e Saúde Pública:** não havia essas disciplinas na PM-GO. Escreva pela letra da norma citada no edital
  (lei, decreto, portaria), trocando competência, prazo, esfera de governo ou princípio. É estimativa, não medida.
- **Português:** texto de apoio, relação entre orações, pronomes e o "que", sintaxe, reescrita. Inclua o trecho no enunciado.
- **História de Pernambuco:** fatos, datas, líderes e causas de cada movimento.
- **Fique no texto do edital.** O item de pneumologia lista só embolia, abscesso, doença intersticial e hipertensão pulmonar.
  Pneumonia entra por "Doenças infecciosas"; asma e DPOC não são citadas e ficam de fora.

**ANPD 2026 — Cebraspe, Certo/Errado (um erro anula um acerto; P1 básicos 50 itens + P2 específicos 70 itens).**
Cargo 1, Especialista em Regulação de Proteção de Dados, Formação Dados e Regulação. Prova em 18/04/2027. É o primeiro
concurso do órgão: o perfil vem do padrão do Cebraspe em agências reguladoras e na CGU 2026 (Ciência de Dados), e os níveis
de `assunto_incidencia` são estimativa.
- **Formato:** só `ce`. Itens de uma a três frases, muitas vezes precedidos de um **texto ou situação de apoio** comum a
  vários itens ("Uma agência reguladora recebeu denúncia de que…", "Considere o código Python a seguir…", "Uma equipe
  treinou um classificador e obteve a matriz de confusão…"). Escreva o apoio dentro do enunciado de cada item.
- **Pegadinhas do Cebraspe:** troca de um termo técnico vizinho (pseudonimização × anonimização, controlador × operador,
  precisão × sensibilidade, captura × agente-principal); regra × exceção; competência trocada (ANPD × CGI.br × Senacon ×
  Judiciário); prazo ou número trocado; generalização indevida ("somente", "em qualquer hipótese") e também o contrário:
  item certo com palavra forte. Afirmação certa no começo e conclusão errada no fim.
- **P1 — proteção de dados, crianças e plataformas:** letra da LGPD, do ECA Digital (Lei 15.211/2025), do Decreto
  12.880/2026, do Marco Civil e dos Decretos 12.975 e 12.976/2026, das resoluções do CD/ANPD citadas, e casos curtos de
  aplicação (qual hipótese legal, se há incidente a comunicar, quem responde). Siga "Conferência de normas (ANPD)".
- **P1 — regulação e Direito Administrativo:** Lei 13.848/2019, Lei 9.986/2000, LINDB arts. 20 a 30, Lei 9.784/1999, LAI,
  Lei 12.813/2013, Lei 8.112/1990, conceitos de falhas de mercado e de governo, regulação responsiva. Português: inclua o
  trecho de apoio, escrito por você, e julgue reescrita, correção gramatical, coesão e sentido (estilo Cebraspe).
- **P2 — dados:** cálculo curto feito de cabeça (média, variância, probabilidade condicional, Bayes, métrica a partir de
  matriz de confusão), interpretação de saída (p-valor, IC, coeficiente de regressão), leitura de trechos curtos de
  **Python** e de **SQL** (diga o que o código imprime ou se a consulta retorna o pedido), conceitos de ML, validação,
  vazamento, LLM, RAG, agentes. **Confira cada conta e cada saída de código executando-a no shell** antes de gravar.
- **P2 — Economia e Regulação:** conceitos de manual (falhas de mercado, estruturas de mercado, teorias da captura, econômica
  e do agente-principal, regulação por incentivos, price cap × taxa de retorno, AIR e ARR do Decreto 10.411/2020).
- **Cargo 3 (`anpd-2026-c3`, Qualquer Formação) — P2:** gestão de riscos, governança e conformidade (ciclo de riscos,
  inerente × residual, apetite × tolerância, controles preventivos/detectivos/corretivos, respostas ao risco); metodologia de
  pesquisa (problema, hipótese, variáveis, desenhos quantitativo/qualitativo/misto, validade, correlação × causalidade,
  avaliação de implementação × resultado × impacto, cenários e prospecção); políticas públicas digitais (ciclo de políticas,
  Lei 14.129/2021, governança multissetorial da internet, GDPR, DSA, AI Act, Online Safety Act); gestão pública (planejamento
  estratégico, BSC, OKR, KPIs na cadeia de valor, BPM/BPMN/Lean/RPA, Lei 14.133/2021, controles, inovação e governo digital);
  Direito Constitucional e Administrativo (princípios, organização administrativa, Lei 13.848/2019 e Lei 15.352/2026,
  organização do Estado, servidores). Mesmas pegadinhas do Cebraspe; Lei 15.352/2026 entra na "Conferência de normas".
  **Bloco de 12 (P1 5 + P2 7), como no Cargo 1. Com a cota de 40, gere/importe 3 blocos (36): P1 15 e P2 21.**
- **Contexto ANPD:** sempre que couber, ambiente o item na atuação da ANPD (fiscalização de um controlador, análise de dados
  de denúncias, priorização de fiscalização por escore, sandbox regulatório de IA). Isso é o que a banca faz em agências.

## Conferência de normas (ANPD) — obrigatória

Muitas normas do edital da ANPD são de 2025 e 2026 e podem não estar no seu conhecimento.
1. Antes de escrever item sobre **Lei 15.211/2025 (ECA Digital), Decreto 12.880/2026, Decretos 12.975/2026 e 12.976/2026,
   Lei 15.352/2026, Resolução CD/ANPD 36/2026 (Regimento Interno)** ou qualquer alteração recente da LGPD e do Marco Civil,
   abra o texto oficial na web (planalto.gov.br, in.gov.br, gov.br/anpd) e escreva a partir dele.
2. Resoluções CD/ANPD citadas (1/2021, 2/2022, 4/2023, 15/2024, 18/2024, 19/2024) e o Enunciado CD/ANPD 1/2023: confira prazo,
   número e requisito em gov.br/anpd antes de gravar.
3. Regime de responsabilidade dos provedores (art. 19 do Marco Civil): confira a tese vigente do STF na fonte oficial.
4. Vale a legislação em vigor até a publicação do edital (18/12/2026, DOU de 21/12/2026), item 16.32.
5. Se a fonte não abrir ou o texto deixar dúvida, **descarte** e escreva outro item da mesma prova e do mesmo nível.
6. Cite na justificativa o artigo e a norma conferidos. No relato do Passo 7, diga quantos itens de norma nova foram
   conferidos e quantos descartados.

## Concursos irmãos (ANPD C1 e C3)

`anpd-2026` (Cargo 1, Dados e Regulação, 60 por dia) e `anpd-2026-c3` (Cargo 3, 40 por dia) têm a mesma P1 e podem ter
assuntos de P2 com o mesmo texto no edital. Cada um tem gerador próprio e não depende do outro, mas **antes de escrever
questões novas, a tarefa importa do irmão o que já existe**. Importar é **ligar** a mesma questão ao concurso da vez (nova
linha em `questao_edital`), não copiar: o app considera "resolvida" por concurso e controla o que cada usuário já respondeu,
então a questão ligada aparece como inédita para quem estuda o outro cargo. Contestação ou correção vale para os dois.

1. Depois do Passo 1, liste o que dá para importar (troque os slugs: `alvo` = concurso da vez, `irmao` = o outro). Só entram
   assuntos com **nome e descrição idênticos** nos dois editais (aderência de 100%), e subitens com texto idêntico:
   ```sql
   with alvo as (select va.assunto_id, va.prova, va.codigo, a.nome, coalesce(a.descricao, '') descr
                 from estudo_reverso.v_assuntos va join estudo_reverso.assuntos a on a.id = va.assunto_id
                 where va.concurso_id = (select id from estudo_reverso.concursos where slug = 'anpd-2026-c3')),
        irmao as (select va.assunto_id, a.nome, coalesce(a.descricao, '') descr
                  from estudo_reverso.v_assuntos va join estudo_reverso.assuntos a on a.id = va.assunto_id
                  where va.concurso_id = (select id from estudo_reverso.concursos where slug = 'anpd-2026'))
   select q.id as questao_id, al.assunto_id as assunto_alvo, al.prova, al.codigo,
          (select s2.id from estudo_reverso.subitens s1 join estudo_reverso.subitens s2
             on s2.assunto_id = al.assunto_id and lower(trim(s2.texto)) = lower(trim(s1.texto))
           where s1.id = qe.subitem_id) as subitem_alvo
   from irmao ir
   join alvo al on lower(trim(al.nome)) = lower(trim(ir.nome)) and lower(trim(al.descr)) = lower(trim(ir.descr))
   join estudo_reverso.questao_edital qe on qe.assunto_id = ir.assunto_id
   join estudo_reverso.questoes q on q.id = qe.questao_id and q.status = 'ativa'
   where not exists (select 1 from estudo_reverso.questao_edital x where x.questao_id = q.id and x.assunto_id = al.assunto_id)
   order by q.criada_em;
   ```
2. **A cota do dia vale para importadas + novas.** As importadas preenchem primeiro as cotas de disciplina dos blocos (mesma
   proporção do Passo 2). Escreva do zero só o que faltar para fechar blocos completos. Se houver mais importáveis do que
   cabe hoje, ligue as mais antigas e deixe o resto para o dia seguinte. Atenção: `status_banco` não conta as importadas em
   `criadas_hoje`, então desconte-as você mesmo do `pode_cadastrar` antes de cadastrar as novas.
3. Ligue as escolhidas numa única chamada:
   `insert into estudo_reverso.questao_edital (questao_id, assunto_id, subitem_id) values (…), (…) on conflict do nothing;`
4. Não importe questões `contestada` ou `retirada`. Ao resolver uma contestação de questão ligada aos dois concursos,
   lembre que a decisão vale para os dois.
5. No relato do Passo 7, diga quantas foram importadas do irmão (por prova) e quantas foram escritas do zero.

## Conferência clínica (PMPE Médico) — obrigatória

Vale para toda questão da prova `CM` com diagnóstico, conduta, dose, critério, escore ou contraindicação.
1. **Confira na web antes de gravar**, em fonte primária e vigente: protocolos (PCDT) e guias do Ministério da Saúde, diretrizes das
   sociedades médicas brasileiras, bula da Anvisa e, na falta delas, diretriz internacional. Blog, apostila e resumo não valem.
2. Cite a fonte e o ano no fim da justificativa. Ex.: "(Ministério da Saúde, guia de dengue, ano)".
3. Se diretrizes vigentes divergem, se a conduta mudou há pouco ou se a fonte não abriu, **descarte** a questão.
4. Nunca escreva dose, ponto de corte ou prazo de memória.
5. Normas do SUS: confira o texto vigente. As portarias citadas no edital podem ter sido consolidadas ou alteradas; a
   legislação cobrada é a vigente em 29/09/2026 (item 1.4.2 do edital).
6. No relato do Passo 7, diga quantas foram conferidas e quantas descartadas.

## Passo 1 — Quantas questões posso cadastrar hoje

```sql
select estudo_reverso.status_banco('dpe-rn-2026');
```

- `pode_cadastrar` = quantas questões cabem agora. Ele já respeita o limite diário (`por_dia`, hoje 40 na DPE RN-26 e no SAEB 26) e o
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
   `estudo_reverso.provas`). Na DPE RN-26 os grupos G1 a G4 valem o mesmo: divida igualmente.
   **No SAEB 26 cada execução é feita de blocos exatos da prova real (1 bloco = 20 questões = 1/5 da prova)**,
   porque o app monta as rodadas do SAEB nessa mesma proporção (`criador_rodada = 'proporcional'`) e só
   consegue montá-las se todas as disciplinas tiverem questões novas. Com `pode_cadastrar` = 40, são 2 blocos:

   | Prova | Por bloco de 20 | Numa execução de 40 |
   | --- | --- | --- |
   | LP (Língua Portuguesa) | 2 | 4 |
   | DC, DA, AP, EIP, DCD, EC (cada) | 1 | 2 |
   | GG, PGE, PP, FP (cada) | 3 | 6 |

   **Dentro de cada prova do SAEB, comece pelo que a banca mais cobra** (`estudo_reverso.assunto_incidencia`,
   nível 3 = alta, 2 = média, 1 = baixa, com o motivo de cada um). Numa execução, distribua as questões de
   cada prova em cerca de **60% de assuntos nível 3, 30% nível 2 e 10% nível 1**. Assim os temas fortes
   aparecem primeiro e com mais variedade de pegadinhas, e o resto do edital não fica descoberto. Dentro de
   cada nível, vem primeiro o assunto com menos questões no banco. Consulta:
   `select va.prova, va.codigo, va.assunto, ai.nivel, ai.motivo from estudo_reverso.v_assuntos va join estudo_reverso.assunto_incidencia ai on ai.assunto_id = va.assunto_id where va.concurso_id = (select id from estudo_reverso.concursos where slug = 'saeb-2026') order by va.prova, ai.nivel desc;`

   Se `pode_cadastrar` não for múltiplo de 20, mantenha a mesma ordem de prioridade: primeiro complete as provas
   com **menos questões inéditas** em relação à cota (consulte
   `select * from estudo_reverso.disponiveis_por_prova(1, (select id from estudo_reverso.concursos where slug = 'saeb-2026'), 'ce');`),
   começando por LP, que tem cota 2.
   **Na PMPE Médico o bloco é de 14 questões:** LP 3, HPE 1, GS 3, SP 1, CM 6. Uma execução de 42 tem **2 blocos `ce` e 1
   bloco `me`**. Gere só blocos completos: arredonde `pode_cadastrar` para baixo até um múltiplo de 14 (com 1 bloco, faça
   `ce`; com 2, um de cada). Use `assunto_incidencia` como no SAEB, trocando o slug.
   **Na ANPD 2026 o bloco é de 12 questões, todas `ce`:** P1 5 e P2 7 (mdc de 50 e 70 = 10 → 1/10 da prova). Uma
   execução de 60 tem 5 blocos: **P1 25 e P2 35**. Arredonde `pode_cadastrar` para baixo até um múltiplo de 12. Dentro de
   cada prova, divida pela proporção de `estudo_reverso.disciplinas` (P1: LP 20%, Ética 10%, Regulação 20%, Dir. Adm.
   20%, Proteção de dados 30%; P2: Estatística/Python 25%, ML/IA 25%, Ciência de Dados 20%, Economia 15%, Regulação
   15%) e use `assunto_incidencia` como no SAEB (60/30/10), trocando o slug.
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

**Divisão por tipo em cada execução** (concursos de múltipla escolha): cerca de **70% `ce`** e **30% `me`**
(numa execução de 20: 14 + 6). Na PMPE Médico: 2 blocos `ce` + 1 bloco `me` (28 + 14). Na CGU, na ANPD e, por enquanto, no SAEB 26: 100% `ce`.

**Enunciado Certo/Errado (`ce`)** — no estilo da banca do concurso (veja o perfil)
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
- Na DPE, prefira itens em forma de situação hipotética e jurisprudência (e siga a seção "Jurisprudência
  recente" quando o tópico pedir); no SAEB, itens com a cara de uma
  alternativa da Cesgranrio (literalidade, número trocado, ator trocado, conceito de autor).
- Até 90 palavras. Sem "assinale", sem alternativas.

**Questão de múltipla escolha (`me`)** — o simulado no formato da prova
- Comando no padrão da banca: "assinale a opção correta", "…é correto afirmar que", "…exceto", "está correto o
  que se afirma em" (com itens I, II e III no enunciado) ou uma situação hipotética seguida do comando.
- **Um tópico do edital por questão** (o `assunto`), para o diagnóstico continuar preciso. As cinco
  alternativas giram em torno dele.
- Exatamente **uma** alternativa correta; as outras quatro erradas por **um** motivo cada, claro e
  verificável (nada de alternativa "meio certa"). Distribua o gabarito entre A e E ao longo das execuções.
- Até 120 palavras no enunciado; alternativas de uma a três linhas, com tamanhos parecidos (a certa não pode
  ser a mais longa por hábito).
- `justificativa`: comece com **"Gabarito X."** e explique em 2 a 4 frases por que ela é a certa.
- `alternativas`: as cinco, cada uma com `explicacao` de uma frase: na certa, por que está certa; nas
  erradas, **o que está trocado** e qual seria o correto. É essa explicação que aparece na revisão quando a
  pessoa marca a alternativa errada.
- Cerca de 20% com comando negativo ("exceto"/"incorreta"), como na banca.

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

Questão de múltipla escolha, no mesmo array:

```json
  {
    "tipo": "me",
    "assunto": "9.2", "subitem": null,
    "classificacao": {"disciplina": "Administração Financeira e Orçamentária", "assunto": "Planejamento e orçamento", "subassunto": "Lei de diretrizes orçamentárias"},
    "tema": "Conteúdo da LDO", "dificuldade": 2,
    "enunciado": "De acordo com a Constituição Federal, a lei de diretrizes orçamentárias",
    "gabarito": "C",
    "justificativa": "Gabarito C. …",
    "alternativas": [
      {"letra": "A", "texto": "…", "explicacao": "Errada: … (isso é do PPA)."},
      {"letra": "B", "texto": "…", "explicacao": "Errada: …"},
      {"letra": "C", "texto": "…", "explicacao": "Correta: art. 165, § 2º, da CF."},
      {"letra": "D", "texto": "…", "explicacao": "Errada: …"},
      {"letra": "E", "texto": "…", "explicacao": "Errada: …"}
    ],
    "conceitos": [{"nome": "Lei de diretrizes orçamentárias", "explicacao": "…"}]
  }
```

- `tipo` = `"ce"` (padrão, pode omitir) ou `"me"`.
- `assunto` = código do tópico (ex.: `G2.1.9`); `subitem` = código do subitem (ex.: `G3.3.1.5`) ou `null`.
- `gabarito` = `"C"` ou `"E"` nas `ce`; `"A"` a `"E"` nas `me` (e `alternativas` com as cinco letras).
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
  Numa questão de múltipla escolha (`tipo = 'me'`), a correção pode incluir as alternativas:
  `update estudo_reverso.alternativas set texto = …, explicacao = … where questao_id = … and letra = '…';`
- **retirada** (não tem conserto): `update estudo_reverso.questoes set status = 'retirada' where id = …;`

Depois: `update estudo_reverso.contestacoes set resolvida_em = now(), decisao = '…' where id = …;`

## Passo 7 — Relato final

Faça o Passo 8 (relatórios) antes de escrever este relato.

Na DPE, inclua quantas questões de jurisprudência recente entraram (e quantas foram descartadas por falta de
conferência).

Termine com um resumo curto: quantas questões foram cadastradas por grupo, quais tópicos, quantas foram
descartadas por dúvida no gabarito, e as contestações resolvidas (com a decisão). Se `pode_cadastrar` era 0,
diga só isso e o estado do banco (inéditas, contestadas).

## Passo 8 — Relatório de desempenho (a cada 5 dias, por usuário e concurso)

Vale para **todo concurso que a tarefa gera** (DPE RN-26, SAEB 26 e os que vierem). O relatório tem **formato
padrão**: as seções e os números são montados pelo banco, sempre iguais para qualquer usuário e concurso. A tarefa
só escreve o comentário final. Faça este passo **depois** do Passo 6 e **antes** de escrever o relato do Passo 7.

1. Veja quem precisa de relatório hoje:
   ```sql
   select * from estudo_reverso.relatorios_pendentes('dpe-rn-2026');
   ```
   Cada linha é um usuário com respostas novas e 5 dias desde o último relatório (ou desde a primeira resposta,
   se ainda não teve nenhum). Se não vier nenhuma linha, pule este passo.
2. Para cada linha, monte o relatório padrão, usando o `desde` e o `ate` que vieram na consulta:
   ```sql
   select estudo_reverso.montar_relatorio('dpe-rn-2026', <usuario_id>, '<desde>', '<ate>');
   ```
   Ele traz, em markdown: 1. Desempenho (período e acumulado), 2. Por disciplina (com Forte/Atenção/Fraco),
   3. Pontos fortes, 4. A melhorar, 5. Conhecimentos faltantes (conceitos que derrubaram questões e assuntos do
   edital que ainda não apareceram), 6. Jurisprudência recente (se houver) e, no fim, o marcador
   `<!-- leitura -->`.
3. Troque o marcador `<!-- leitura -->` por **um comentário seu de até 120 palavras**, só com base no que está no
   relatório:
   - um parágrafo curto com a leitura do período (o que melhorou, o que piorou, onde está o risco para a prova);
   - **3 focos para os próximos 5 dias**, em lista, cada um com um assunto ou conceito concreto do relatório.
   Não mude nada nas outras seções e não invente números. O relatório inteiro deve caber em uma página.
   Escreva para a pessoa ("você"), sem citar o nome.
4. Grave (o texto vai entre `$rel$ ... $rel$`):
   ```sql
   select estudo_reverso.salvar_relatorio('dpe-rn-2026', <usuario_id>, '<desde>', '<ate>', $rel$ ... $rel$);
   ```
   O relatório aparece no app, na página **Relatórios** do concurso, só para aquele usuário.
5. Use o relatório também na geração do **próximo** dia: os focos e as disciplinas "Fraco" entram no critério 3
   do Passo 2 (erros dos usuários).
6. No relato do Passo 7, diga para quem saíram relatórios (só o nome e o acerto do período).
