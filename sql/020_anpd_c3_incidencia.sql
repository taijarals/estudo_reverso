-- Incidência da ANPD 2026 — Cargo 3. Rode depois de importar o edital. Assunto sem linha = média (2).
-- P1 igual à do Cargo 1 (018). P2: ESTIMATIVA pelo padrão do Cebraspe e pelo foco do edital (primeiro concurso do órgão).
with inc(codigo, nivel, motivo) as (values
  ('P1.1.1', 3, 'Cebraspe: interpretação abre quase todo bloco de Português'),
  ('P1.1.5', 3, 'Cebraspe: morfossintaxe, pontuação, concordância e crase em quase toda prova'),
  ('P1.1.6', 3, 'Cebraspe: reescrita (manutenção de sentido e correção) é item fixo'),
  ('P1.1.2', 1, 'Pouco cobrado isoladamente pelo Cebraspe'),
  ('P1.1.3', 1, 'Ortografia isolada é rara no Cebraspe'),
  ('P1.2.3', 3, 'Edital cita artigos da Lei 12.813/2013 e da Lei 9.784/1999 (impedimento e suspeição)'),
  ('P1.3.1', 3, 'Falhas de mercado e de governo: base de toda prova de agência'),
  ('P1.3.2', 3, 'Lei 13.848/2019 citada pelo número; literalidade frequente no Cebraspe'),
  ('P1.3.9', 3, 'Regulação responsiva: modelo adotado pela ANPD na fiscalização'),
  ('P1.3.13', 3, 'LINDB arts. 20 a 30: queridinha do Cebraspe em provas de controle e regulação'),
  ('P1.3.7', 1, 'Assunto estreito, vizinho de P1.3.5 e P1.3.6'),
  ('P1.4.2', 3, 'Ato administrativo: presença constante no Cebraspe'),
  ('P1.4.8', 3, 'Lei 9.784/1999: literalidade frequente e base do processo sancionador'),
  ('P1.4.10', 3, 'LAI e decretos citados pelo número; tema próximo da proteção de dados'),
  ('P1.4.1', 1, 'Conceito e fontes: pouco cobrado'),
  ('P1.4.5', 1, 'Repete o conteúdo de P1.4.1 (princípios)'),
  ('P1.5.2', 3, 'LGPD: núcleo do órgão; 12 subitens no edital'),
  ('P1.5.3', 3, 'ECA Digital (Lei 15.211/2025) e Decreto 12.880/2026: competência nova da ANPD; 12 subitens'),
  ('P1.5.4', 3, 'Marco Civil e Decretos 12.975 e 12.976/2026: competências novas da ANPD e Tema do STF'),
  ('P1.5.5', 3, 'Competências da ANPD e Regimento Interno (Res. CD/ANPD 36/2026)'),
  ('P2.1.1', 3, 'Ciclo de gestão de riscos (ISO 31000/COSO): base de toda prova de riscos do Cebraspe'),
  ('P2.1.2', 3, 'Riscos a direitos e grupos vulneráveis: foco da ANPD (RIPD, ECA Digital)'),
  ('P2.1.4', 3, 'Respostas ao risco (evitar, mitigar, transferir, aceitar): clássico de banca'),
  ('P2.2.3', 3, 'Métodos quantitativos, qualitativos e mistos: conceitual e frequente'),
  ('P2.2.4', 3, 'Correlação × causalidade, regressão e validade: recorrente no Cebraspe'),
  ('P2.2.5', 3, 'Avaliação de políticas (implementação, resultado, impacto): presença constante'),
  ('P2.3.2', 3, 'Lei 14.129/2021 citada pelo número; literalidade frequente'),
  ('P2.3.4', 3, 'Políticas de dados, crianças e IA: núcleo da ANPD'),
  ('P2.3.6', 3, 'GDPR, DSA, AI Act, Online Safety Act e Austrália: comparação de marcos é tendência'),
  ('P2.4.1', 3, 'Planejamento estratégico, BSC, OKR e KPIs: 5 subitens, clássico de gestão pública'),
  ('P2.4.3', 3, 'BPM, BPMN, Lean e RPA: recorrente no Cebraspe'),
  ('P2.4.4', 3, 'Lei 14.133/2021, contratos e controles: literalidade frequente'),
  ('P2.4.6', 3, 'Governo digital, dados e IA generativa no setor público: tendência recente'),
  ('P2.5.3', 3, 'Lei 13.848/2019 e Lei 15.352/2026 (agência): norma nova citada pelo número'),
  ('P2.5.1', 3, 'Princípios e poderes: presença constante no Cebraspe'),
  ('P2.3.3', 1, 'Governança multissetorial da internet: cobrança pontual'),
  ('P2.3.7', 1, 'Repete avaliação de políticas (P2.2.5)'),
  ('P2.4.2', 1, 'Gestão de projetos genérica: cobrança rara em agência'),
  ('P2.5.4', 1, 'Organização do Estado: cobrança rara para o cargo')
)
insert into estudo_reverso.assunto_incidencia (assunto_id, nivel, motivo)
select va.assunto_id, inc.nivel, inc.motivo
from inc join estudo_reverso.v_assuntos va on va.codigo = inc.codigo
join estudo_reverso.concursos c on c.id = va.concurso_id and c.slug = 'anpd-2026-c3'
on conflict (assunto_id) do update set nivel = excluded.nivel, motivo = excluded.motivo, atualizado_em = now();
