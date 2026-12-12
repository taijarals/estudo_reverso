-- Modo de correção escolhido ao começar a rodada no app:
--   final    = tudo oculto até o fim (padrão, como antes)
--   gabarito = depois de cada resposta, mostra se acertou e o gabarito
--   completa = gabarito + justificativa + conceitos-chave
alter table estudo_reverso.rodadas
  add column if not exists correcao text not null default 'final'
  check (correcao in ('final', 'gabarito', 'completa'));
