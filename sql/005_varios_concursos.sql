-- Vários concursos, cada um com o próprio painel.
alter table estudo_reverso.concursos add column if not exists rotulo text;
alter table estudo_reverso.concursos add column if not exists ordem int not null default 0;

update estudo_reverso.concursos set rotulo = 'CGU-26', ordem = 1 where slug = 'cgu-2026';

insert into estudo_reverso.concursos (slug, nome, rotulo, ordem) values
  ('dpe-rn-2026',   'DPE RN 2026',   'DPE RN-26',   2),
  ('sefaz-ba-2027', 'SEFAZ BA 2027', 'SEFAZ BA-27', 3),
  ('saeb-2026',     'SAEB 2026',     'SAEB 26',     4)
on conflict (slug) do update set rotulo = excluded.rotulo, ordem = excluded.ordem;
