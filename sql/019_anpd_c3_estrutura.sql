-- ANPD 2026 — Cargo 3: Especialista em Regulação de Proteção de Dados, Formação: Qualquer Formação (anpd-2026-c3).
-- Concurso irmão do anpd-2026 (Cargo 1): mesma P1 (50 itens) e mesma regra de eliminação (NP1 ≥ 10, NP2 ≥ 21, total ≥ 36).
-- Rodada proporcional com bloco de 12 (P1 5 + P2 7). As questões de assuntos idênticos são ligadas entre os irmãos
-- (veja "Concursos irmãos (ANPD C1 e C3)" nas regras de geração).
update estudo_reverso.concursos set rotulo = 'ANPD-26 C1' where slug = 'anpd-2026';

insert into estudo_reverso.concursos (slug, nome, rotulo, cargo, banca, data_prova, pontos_total, minimo_total,
                                      penaliza_erro, criador_rodada, ordem)
values ('anpd-2026-c3', 'ANPD 2026 — Cargo 3', 'ANPD-26 C3',
        'Especialista em Regulação de Proteção de Dados — Qualquer Formação', 'Cebraspe', '2027-04-18', 120, 36,
        true, 'proporcional', 7)
on conflict (slug) do nothing;

insert into estudo_reverso.provas (concurso_id, codigo, nome, itens, peso, minimo, ordem)
select c.id, v.codigo, v.nome, v.itens, 1, v.minimo, v.ordem
from estudo_reverso.concursos c,
     (values ('P1', 'Conhecimentos Básicos', 50, 10, 1),
             ('P2', 'Conhecimentos Específicos (Qualquer Formação)', 70, 21, 2)) v(codigo, nome, itens, minimo, ordem)
where c.slug = 'anpd-2026-c3'
on conflict (concurso_id, codigo) do update
  set nome = excluded.nome, itens = excluded.itens, minimo = excluded.minimo, ordem = excluded.ordem;

-- P1 com a mesma proporção do Cargo 1; P2 estimada pelo tamanho do conteúdo.
insert into estudo_reverso.disciplinas (prova_id, codigo, nome, proporcao, ordem)
select p.id, v.codigo, v.nome, v.proporcao, v.ordem
from estudo_reverso.provas p
join estudo_reverso.concursos c on c.id = p.concurso_id and c.slug = 'anpd-2026-c3'
join (values ('P1', 'P1.1', 'Língua Portuguesa', 0.20, 1),
             ('P1', 'P1.2', 'Ética Pública e Responsabilidade Profissional', 0.10, 2),
             ('P1', 'P1.3', 'Noções de Regulação e Agências Reguladoras', 0.20, 3),
             ('P1', 'P1.4', 'Noções de Direito Administrativo', 0.20, 4),
             ('P1', 'P1.5', 'Proteção de Dados Pessoais, Crianças e Adolescentes no Ambiente Digital e Plataformas Digitais', 0.30, 5),
             ('P2', 'P2.1', 'Gestão de Riscos, Governança e Conformidade', 0.20, 1),
             ('P2', 'P2.2', 'Metodologia de Pesquisa e Produção de Conhecimento', 0.20, 2),
             ('P2', 'P2.3', 'Políticas Públicas Digitais', 0.20, 3),
             ('P2', 'P2.4', 'Gestão Pública', 0.25, 4),
             ('P2', 'P2.5', 'Direito Constitucional e Administrativo', 0.15, 5)) v(prova, codigo, nome, proporcao, ordem)
  on v.prova = p.codigo
on conflict (prova_id, codigo) do update set nome = excluded.nome, proporcao = excluded.proporcao, ordem = excluded.ordem;

-- 40 por dia (as importadas do Cargo 1 contam na cota).
insert into estudo_reverso.geracao_config (concurso_id, ativo, por_dia)
select id, true, 40 from estudo_reverso.concursos where slug = 'anpd-2026-c3'
on conflict (concurso_id) do nothing;

-- Depois de publicar o JSON no GitHub:
-- select estudo_reverso.importar_edital_json('https://raw.githubusercontent.com/taijarals/estudo_reverso/main/dados/editais/anpd-2026-c3.json');
-- e, em seguida, o 020.
