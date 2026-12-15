-- Incidência da PMPE Médico. Rode depois de importar o edital.
-- Base: PM-GO 2022, 2º Tenente Médico Clínica Geral (Instituto AOCP, 50 questões, 40 de Medicina) = "PM-GO 2022".
-- Aquela prova não tinha Gestão de Saúde nem Saúde Pública: nessas, os níveis são ESTIMATIVA. Assunto sem linha = média (2).
with inc(codigo, nivel, motivo) as (values
  ('1.1', 3, 'PM-GO 2022: sentido e interpretação do texto'),
  ('1.4', 3, 'PM-GO 2022: 2 questões de relação entre orações'),
  ('1.7', 3, 'PM-GO 2022: pronomes'),
  ('1.9', 3, 'PM-GO 2022: sintaxe'),
  ('1.10', 3, 'PM-GO 2022: pronome relativo "que"'),
  ('2.1', 3, 'PM-GO 2022 cobrou a colonização do estado'),
  ('2.5', 3, 'PM-GO 2022 cobrou quilombos do estado'),
  ('3.3', 3, 'Lei 8.080 recorrente na AOCP (SES-SC 2026)'),
  ('3.4', 3, 'Estimativa: decreto citado pelo número no edital'),
  ('3.8', 3, 'Estimativa: vigilância e notificação compulsória'),
  ('3.17', 3, 'Estimativa: Lei 14.133 citada pelo número no edital'),
  ('4.5', 3, 'Estimativa: portaria citada pelo número no edital'),
  ('4.7', 3, 'Estimativa: portaria citada pelo número no edital'),
  ('5.2', 3, 'PM-GO 2022: insuficiência cardíaca, HAS, TSV, flutter, CHA2DS2-VASc, miocardite'),
  ('5.3', 2, 'PM-GO 2022 cobrou pneumonia, DPOC e asma, que NÃO estão neste item do edital da PMPE'),
  ('5.4', 3, 'PM-GO 2022: pancreatite (2), cirrose, Child-Pugh, hemorragia digestiva, DII, gastrite'),
  ('5.5', 3, 'PM-GO 2022: síndrome nefrótica e nefrolitíase'),
  ('5.6', 3, 'PM-GO 2022: hipo e hipertireoidismo, cetoacidose'),
  ('5.7', 3, 'PM-GO 2022: gota, artrite reumatoide, espondilite'),
  ('5.8', 3, 'PM-GO 2022: dengue, hepatite B, caxumba, ITU e pneumonias'),
  ('5.16', 3, 'PM-GO 2022: 3 casos (paracetamol, benzodiazepínico, codeína)'),
  ('5.17', 3, 'PM-GO 2022: AVC (2)'),
  ('5.18', 2, 'PM-GO 2022: Parkinson e Alzheimer'),
  ('5.19', 2, 'PM-GO 2022: delirium'),
  ('5.1', 1, 'Não apareceu na PM-GO 2022'),
  ('5.12', 1, 'Não apareceu na PM-GO 2022'),
  ('5.14', 1, 'Não apareceu na PM-GO 2022'),
  ('5.15', 1, 'Não apareceu na PM-GO 2022')
)
insert into estudo_reverso.assunto_incidencia (assunto_id, nivel, motivo)
select va.assunto_id, inc.nivel, inc.motivo
from inc join estudo_reverso.v_assuntos va on va.codigo = inc.codigo
join estudo_reverso.concursos c on c.id = va.concurso_id and c.slug = 'pmpe-medico-2026'
on conflict (assunto_id) do update set nivel = excluded.nivel, motivo = excluded.motivo, atualizado_em = now();
