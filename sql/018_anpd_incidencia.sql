-- Incidência da ANPD 2026. Rode depois de importar o edital. Assunto sem linha = média (2).
-- É o primeiro concurso da ANPD: não há prova anterior do órgão. Os níveis são ESTIMATIVA, pelo padrão do
-- Cebraspe em agências reguladoras e na CGU 2026 (Ciência de Dados) e pelo foco do edital (normas citadas pelo
-- número, assuntos com muitos subitens, competências da própria ANPD). Revise quando sair a prova.
with inc(codigo, nivel, motivo) as (values
  -- P1 — Língua Portuguesa
  ('P1.1.1', 3, 'Cebraspe: interpretação abre quase todo bloco de Português'),
  ('P1.1.5', 3, 'Cebraspe: morfossintaxe, pontuação, concordância e crase em quase toda prova'),
  ('P1.1.6', 3, 'Cebraspe: reescrita (manutenção de sentido e correção) é item fixo'),
  ('P1.1.2', 1, 'Pouco cobrado isoladamente pelo Cebraspe'),
  ('P1.1.3', 1, 'Ortografia isolada é rara no Cebraspe'),
  -- P1 — Ética
  ('P1.2.3', 3, 'Edital cita artigos da Lei 12.813/2013 e da Lei 9.784/1999 (impedimento e suspeição)'),
  -- P1 — Regulação
  ('P1.3.1', 3, 'Falhas de mercado e de governo: base de toda prova de agência'),
  ('P1.3.2', 3, 'Lei 13.848/2019 citada pelo número; literalidade frequente no Cebraspe'),
  ('P1.3.9', 3, 'Regulação responsiva: modelo adotado pela ANPD na fiscalização'),
  ('P1.3.13', 3, 'LINDB arts. 20 a 30: queridinha do Cebraspe em provas de controle e regulação'),
  ('P1.3.7', 1, 'Assunto estreito, vizinho de P1.3.5 e P1.3.6'),
  -- P1 — Direito Administrativo
  ('P1.4.2', 3, 'Ato administrativo: presença constante no Cebraspe'),
  ('P1.4.8', 3, 'Lei 9.784/1999: literalidade frequente e base do processo sancionador'),
  ('P1.4.10', 3, 'LAI e decretos citados pelo número; tema próximo da proteção de dados'),
  ('P1.4.1', 1, 'Conceito e fontes: pouco cobrado'),
  ('P1.4.5', 1, 'Repete o conteúdo de P1.4.1 (princípios)'),
  -- P1 — Proteção de dados, crianças e plataformas
  ('P1.5.2', 3, 'LGPD: núcleo do órgão; 12 subitens no edital'),
  ('P1.5.3', 3, 'ECA Digital (Lei 15.211/2025) e Decreto 12.880/2026: competência nova da ANPD; 12 subitens'),
  ('P1.5.4', 3, 'Marco Civil e Decretos 12.975 e 12.976/2026: competências novas da ANPD e Tema do STF'),
  ('P1.5.5', 3, 'Competências da ANPD e Regimento Interno (Res. CD/ANPD 36/2026)'),
  -- P2 — Estatística, programação e análise
  ('P2.1.2', 3, 'CGU 2026 e Cebraspe: inferência, IC e testes em toda prova de dados'),
  ('P2.1.3', 3, 'Regressão e correlação × causalidade: recorrente no Cebraspe'),
  ('P2.1.4', 3, 'Python: leitura e depuração de código, como na CGU 2026'),
  ('P2.1.5', 3, 'Preparação de dados e vazamento: recorrente no Cebraspe'),
  -- P2 — Aprendizado de máquina e IA
  ('P2.2.2', 3, 'Validação, vazamento, viés × variância: recorrente no Cebraspe'),
  ('P2.2.3', 3, 'Métricas e custos de FP/FN, desempenho por grupos: foco regulatório'),
  ('P2.2.5', 3, 'PLN, embeddings, LLMs, RAG e alucinação: tendência das provas de 2025 e 2026'),
  ('P2.2.6', 2, 'Agentes de IA: assunto novo nos editais; cobrança ainda incerta'),
  -- P2 — Ciência de dados
  ('P2.3.5', 3, 'SQL: presença certa em prova de dados do Cebraspe'),
  ('P2.3.8', 3, 'Mineração de dados: 6 subitens, clássico do Cebraspe'),
  ('P2.3.11', 3, 'BI, DW, modelagem dimensional e governança de dados: 8 subitens'),
  ('P2.3.1', 1, 'Dado × informação × conhecimento: conceitual e curto'),
  ('P2.3.9', 1, 'Repete o conteúdo de Aprendizado de Máquina (P2.2)'),
  -- P2 — Economia e Regulação
  ('P2.4.1', 3, 'Falhas de mercado e estruturas de mercado: base da economia da regulação'),
  ('P2.4.3', 3, 'Teorias da captura, econômica e agente-principal'),
  ('P2.5.5', 3, 'Fiscalização responsiva, incentivos, sandbox: prática da ANPD'),
  ('P2.5.6', 3, 'AIR, ARR e Decreto 10.411/2020 citado pelo número'),
  ('P2.5.4', 1, 'Tendências de desregulamentação: cobrança rara')
)
insert into estudo_reverso.assunto_incidencia (assunto_id, nivel, motivo)
select va.assunto_id, inc.nivel, inc.motivo
from inc join estudo_reverso.v_assuntos va on va.codigo = inc.codigo
join estudo_reverso.concursos c on c.id = va.concurso_id and c.slug = 'anpd-2026'
on conflict (assunto_id) do update set nivel = excluded.nivel, motivo = excluded.motivo, atualizado_em = now();
