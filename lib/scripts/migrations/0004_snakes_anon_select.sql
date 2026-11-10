-- Modo visitante: quem usa o app sem conta precisa ler a ficha das espécies.
--
-- O visitante não tem sessão no Supabase (não usamos login anônimo), então as
-- consultas saem com o papel `anon`. Hoje a RLS de `snakes` só libera
-- usuários autenticados: com a anon key, a tabela volta vazia, e a
-- identificação, as alternativas da ficha e o catálogo não acham espécie
-- nenhuma.
--
-- Esta migration libera SOMENTE leitura, SOMENTE para `anon`, SOMENTE na
-- tabela `snakes`. É conteúdo público (a ficha de cada espécie). Nenhuma
-- policy de INSERT/UPDATE/DELETE é criada, e nenhuma outra tabela muda: o
-- mapa comunitário (`snake_historic`), os perfis e os alertas continuam
-- exigindo conta.
--
-- As imagens das espécies vêm do bucket público `snake-species` e já
-- carregam sem sessão.
--
-- Rode este script uma vez no SQL Editor do Supabase. É idempotente.

drop policy if exists "snakes_select_anon" on public.snakes;

create policy "snakes_select_anon"
  on public.snakes
  for select
  to anon
  using (true);

-- O Supabase já concede SELECT ao `anon` por padrão; repetido aqui para a
-- policy funcionar mesmo num projeto em que o grant tenha sido revogado.
grant select on public.snakes to anon;
