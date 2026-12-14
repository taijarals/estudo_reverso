-- Incidência por assunto: o quanto a banca costuma cobrar cada assunto do edital.
--   3 = alta (cai quase sempre / tema quente), 2 = média, 1 = baixa.
-- Serve para (a) o gerador começar pelos assuntos mais cobrados sem abandonar a cobertura e
-- (b) o criador proporcional de rodadas e a revisão começarem pelo mais importante.
-- Concurso sem incidência cadastrada = comportamento de antes (todos os assuntos valem o mesmo).

create table if not exists estudo_reverso.assunto_incidencia (
  assunto_id    int primary key references estudo_reverso.assuntos(id) on delete cascade,
  nivel         smallint not null check (nivel between 1 and 3),
  motivo        text,
  atualizado_em timestamptz not null default now()
);
alter table estudo_reverso.assunto_incidencia enable row level security;

-- SAEB 26 (Cesgranrio). Base: provas do CNU 2024, Bloco 7 (Cesgranrio), manhã (20 questões) e tarde
-- (50), o peso de cada disciplina no edital SAEB 04/2026 e as normas baianas citadas nominalmente no
-- Anexo I (a banca costuma cobrar o que o edital cita pelo número).
with alta(codigo, motivo) as (values
  ('1.1', 'Interpretação: núcleo das provas de Português da Cesgranrio'),
  ('1.2', 'Coesão e conectivos: cobrados junto com reescrita'),
  ('1.4', 'Reescrita, pontuação, regência e concordância: maioria das questões de gramática'),
  ('2.3', 'Direitos e garantias: tema mais cobrado de Constitucional'),
  ('2.5', 'Administração Pública e servidores (arts. 37 a 41)'),
  ('2.7', 'Legislativo e fiscalização orçamentária: CNU 2024 B7 (composição da Câmara)'),
  ('3.2', 'Princípios administrativos'),
  ('3.8', 'Organização administrativa: CNU 2024 B7 (DL 200/1967)'),
  ('3.12', 'Atos administrativos'),
  ('3.16', 'Lei estadual 6.677/1994 citada no edital'),
  ('3.17', 'Licitações (Lei 14.133 e Lei estadual 14.634): CNU 2024 B7'),
  ('4.5', 'Weber e burocracia: clássico da Cesgranrio'),
  ('4.6', 'Burocrático x gerencial'),
  ('4.11', 'Reforma do Estado'),
  ('4.12', 'OS (Lei estadual 15.176/2026) e MROSC: normas novas citadas no edital'),
  ('5.1', 'Art. 37 da CF'),
  ('5.3', 'Improbidade e Lei Anticorrupção'),
  ('5.5', 'Acesso à informação: 2 questões no CNU 2024 B7'),
  ('6.9', 'Estatuto da Igualdade Racial'),
  ('6.13', 'Lei Maria da Penha'),
  ('6.14', 'Estatuto da Igualdade Racial da Bahia (Lei 13.182/2014)'),
  ('7.2.1.3', 'Plano Real e tripé macroeconômico'),
  ('8.12', 'Gestão documental: 4 questões no CNU 2024 B7'),
  ('8.13.17', 'Liderança: 2 questões no CNU 2024 B7'),
  ('8.15.2', 'Transformação digital/governo digital: 3 questões no CNU 2024 B7'),
  ('8.15.3', 'LGPD: tema quente'),
  ('8.16.1', 'Planejamento estratégico, BSC e OKR: CNU 2024 B7'),
  ('8.16.2', 'Projetos e riscos em projetos: CNU 2024 B7'),
  ('9.1', 'Só 4 itens para 15 questões'),
  ('9.2', 'PPA, LDO e LOA: também no CNU 2024 B7 (LDO)'),
  ('9.3', 'Lei estadual 13.214/2014 citada no edital'),
  ('9.4', 'Decreto estadual 22.770/2024 citado no edital'),
  ('10.1', 'Conceitos e tipologias (simbólica, regulatória): CNU 2024 B7'),
  ('10.2', 'Atores, burocracia e decisão: CNU 2024 B7'),
  ('10.3', 'Modelos (múltiplos fluxos, racionalidade): CNU 2024 B7'),
  ('10.8', 'Avaliação e estatística: 4 questões no CNU 2024 B7'),
  ('11.1', 'Orçamento: conceitos, princípios e tipos (orçamento impositivo, estatais)'),
  ('11.2', 'Funções do Estado e política fiscal: CNU 2024 B7'),
  ('11.5', 'Classificação de receitas e despesas: CNU 2024 B7'),
  ('11.6', 'Créditos e descentralização: CNU 2024 B7'),
  ('11.7', 'LRF: manhã e tarde do CNU 2024 B7')
),
media(codigo, motivo) as (values
  ('1.6', ''), ('1.7', ''), ('1.9', ''),
  ('2.2', 'Isonomia e separação de Poderes: CNU 2024 B7'), ('2.4', ''), ('2.6', ''), ('2.12', 'Constituição da Bahia'),
  ('3.4', 'LINDB'), ('3.5', ''), ('3.6', ''), ('3.10', ''), ('3.13', 'Lei estadual 12.209/2011'), ('3.14', ''),
  ('3.15', ''), ('3.18', ''), ('3.19', 'Controle e TCE-BA'),
  ('4.1', 'Tipos de dominação (Weber)'), ('4.2', 'Presidencialismo: CNU 2024 B7'), ('4.7', ''), ('4.8', ''), ('4.9', ''),
  ('4.14', ''), ('4.16', ''),
  ('5.2', 'Gestão de riscos: 3 questões no CNU 2024 B7'), ('5.4', ''), ('5.6', 'Programa Bahia de Integridade'),
  ('5.7', 'Decreto estadual 24.441/2026'),
  ('6.1', ''), ('6.2', 'Presidencialismo'), ('6.3', 'Direitos humanos (PNDH): CNU 2024 B7'), ('6.4', ''),
  ('6.7', 'Grupos vulnerabilizados: CNU 2024 B7'), ('6.8', 'Constituição da Bahia, Do Negro'), ('6.10', ''),
  ('7.1.1', ''), ('7.1.2', ''), ('7.1.3', ''), ('7.1.4', ''), ('7.2.1.5', 'Falhas de mercado e política fiscal: CNU 2024 B7'),
  ('7.2.1.6', ''), ('7.2.2.1', ''), ('7.2.2.4', ''), ('7.2.2.6', ''),
  ('8.1', 'Estrutura matricial: CNU 2024 B7'), ('8.5', 'Racionalidade: CNU 2024 B7'), ('8.9', ''), ('8.10', ''),
  ('8.13.3', ''), ('8.13.6', ''), ('8.13.14', 'Capacitação: CNU 2024 B7'), ('8.13.15', ''), ('8.13.18', ''),
  ('8.13.19', 'Negociação: CNU 2024 B7'), ('8.13.20', 'Estatuto dos Servidores da BA'), ('8.13.22', ''),
  ('8.13.23', 'IA no trabalho: tema quente'), ('8.14.2', 'Patrimônio: CNU 2024 B7'), ('8.14.3', ''), ('8.14.4', ''),
  ('8.14.5', 'Estoques: CNU 2024 B7'), ('8.14.6', ''), ('8.14.7', 'Logística reversa: CNU 2024 B7'),
  ('8.14.10', 'Compras sustentáveis'), ('8.15.1', ''), ('8.15.4', 'IA generativa: tema quente'), ('8.16.3', 'Maturidade de processos: CNU 2024 B7'),
  ('10.4', ''), ('10.5', ''), ('10.6', ''), ('10.7', ''),
  ('11.3', 'Dívida fundada: CNU 2024 B7'), ('11.4', ''), ('11.8', 'Orçamento impositivo/emendas: CNU 2024 B7')
),
todos as (
  select a.codigo, 3 as nivel, a.motivo from alta a
  union all select m.codigo, 2, nullif(m.motivo, '') from media m
)
insert into estudo_reverso.assunto_incidencia (assunto_id, nivel, motivo)
select va.assunto_id, coalesce(t.nivel, 1), t.motivo
from estudo_reverso.v_assuntos va
join estudo_reverso.concursos c on c.id = va.concurso_id and c.slug = 'saeb-2026'
left join todos t on t.codigo = va.codigo
on conflict (assunto_id) do update set nivel = excluded.nivel, motivo = excluded.motivo, atualizado_em = now();

-- Criador proporcional: dentro de cada prova, o rodízio de assuntos continua (um de cada antes de repetir),
-- mas a ordem passa a ser: incidência (alta primeiro), depois o que a pessoa menos treinou, depois pontos em jogo.
create or replace function estudo_reverso.escolher_proporcional(p_usuario integer, p_concurso smallint, p_n integer,
                                                                p_tipo text default 'ce')
 returns table (numero int, questao_id bigint, prova text, assunto_id int)
 language plpgsql volatile as $function$
#variable_conflict use_column
declare v_bloco int; v_faltam text;
begin
  select sum(cota_bloco) into v_bloco from estudo_reverso.disponiveis_por_prova(p_usuario, p_concurso, p_tipo);
  if coalesce(v_bloco, 0) = 0 or p_n < v_bloco or p_n % v_bloco <> 0 or p_n > 100 then
    raise exception 'TAMANHO_INVALIDO:%', v_bloco;
  end if;

  select string_agg(d.prova, ',' order by d.ordem) into v_faltam
    from estudo_reverso.disponiveis_por_prova(p_usuario, p_concurso, p_tipo) d
   where d.disponiveis < d.cota_bloco * (p_n / v_bloco);
  if v_faltam is not null then raise exception 'SEM_QUESTOES_PROVA:%', v_faltam; end if;

  return query
  with cotas as (
    select d.prova_id, d.prova, d.ordem, d.cota_bloco * (p_n / v_bloco) as cota
    from estudo_reverso.disponiveis_por_prova(p_usuario, p_concurso, p_tipo) d
  ),
  feitas as (
    select distinct re.questao_id from estudo_reverso.respostas re
    join estudo_reverso.rodadas r on r.id = re.rodada_id where r.usuario_id = p_usuario
  ),
  vistas as (
    select v.assunto_id, count(*) as n from estudo_reverso.v_questoes v
    where v.usuario_id = p_usuario and v.concurso_id = p_concurso and v.resultado is not null
    group by v.assunto_id
  ),
  cand as (
    select distinct on (b.questao_id) b.questao_id, b.assunto_id, va.prova_id,
           coalesce(vi.n, 0) as vistas, coalesce(pr.pontos_em_jogo, 1) as pts, coalesce(ai.nivel, 2) as incid
    from estudo_reverso.v_banco b
    join estudo_reverso.v_assuntos va on va.assunto_id = b.assunto_id
    join estudo_reverso.questoes q on q.id = b.questao_id and q.tipo = coalesce(p_tipo, 'ce')
    left join vistas vi on vi.assunto_id = b.assunto_id
    left join estudo_reverso.v_prioridades pr on pr.usuario_id = p_usuario and pr.assunto_id = b.assunto_id
    left join estudo_reverso.assunto_incidencia ai on ai.assunto_id = b.assunto_id
    where b.concurso_id = p_concurso and b.status = 'ativa'
      and b.questao_id not in (select fe.questao_id from feitas fe)
  ),
  ordenadas as (
    select c.*, row_number() over (partition by c.assunto_id order by random()) as rn,
           c.pts * (0.6 + random() * 0.8) as nota
    from cand c
  ),
  por_prova as (
    select o.*, row_number() over (partition by o.prova_id order by o.rn, o.incid desc, o.vistas, o.nota desc) as pos
    from ordenadas o
  )
  select (row_number() over (order by ct.ordem, pp.pos))::int, pp.questao_id, ct.prova, pp.assunto_id
  from por_prova pp join cotas ct on ct.prova_id = pp.prova_id
  where pp.pos <= ct.cota
  order by ct.ordem, pp.pos;
end $function$;
