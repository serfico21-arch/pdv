-- FCosta Gestor 2.7.1: avisos do administrador para uma loja
-- Precisa do banco-nuvem.sql já rodado. Não mexe em nenhuma tabela que já existe.
-- A loja é reconhecida pelo código secreto FCN- (o banco guarda só o resumo dele).
-- Pode rodar mais de uma vez sem perder avisos.

create table if not exists public.gestor_avisos (
  id uuid primary key default gen_random_uuid(),
  chave_hash text not null,
  titulo text not null default '' check (length(titulo) <= 80),
  texto text not null check (length(texto) between 1 and 1500),
  criado_em timestamptz not null default now(),
  entregue_em timestamptz,
  ciente_em timestamptz,
  ciente_quem text,
  cancelado_em timestamptz
);
create index if not exists gestor_avisos_loja on public.gestor_avisos (chave_hash, criado_em);
alter table public.gestor_avisos enable row level security;
revoke all on public.gestor_avisos from public, anon, authenticated;

-- LOJA: lê só os próprios avisos que ainda não foram apagados
create or replace function public.gestor_avisos_ler(p_chave text)
returns table(id uuid, titulo text, texto text, criado_em timestamptz)
language plpgsql security definer set search_path = public, extensions as $$
declare h text := public.gn_chave_ok(p_chave);
begin
  update public.gestor_avisos a set entregue_em = now()
   where a.chave_hash = h and a.entregue_em is null and a.ciente_em is null and a.cancelado_em is null;
  return query select a.id, a.titulo, a.texto, a.criado_em from public.gestor_avisos a
   where a.chave_hash = h and a.ciente_em is null and a.cancelado_em is null
   order by a.criado_em limit 20;
end $$;

-- LOJA: "Estou ciente" (só vale para aviso da própria loja; repetir não muda o primeiro registro)
create or replace function public.gestor_aviso_ciente(p_chave text, p_id uuid, p_quem text, p_em timestamptz)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare h text := public.gn_chave_ok(p_chave);
begin
  update public.gestor_avisos a
     set ciente_em = least(greatest(coalesce(p_em, now()), a.criado_em), now()), ciente_quem = left(p_quem, 60),
         entregue_em = coalesce(a.entregue_em, now())
   where a.id = p_id and a.chave_hash = h and a.ciente_em is null;
end $$;

-- ADMINISTRADOR
create or replace function public.gestor_aviso_admin_enviar(p_senha text, p_cliente text, p_titulo text, p_texto text)
returns uuid language plpgsql security definer set search_path = public, extensions as $$
declare r uuid;
begin
  perform public.gn_admin_ok(p_senha);
  if not exists (select 1 from public.gestor_nuvem g where g.chave_hash = p_cliente) then
    raise exception 'loja nao encontrada';
  end if;
  insert into public.gestor_avisos(chave_hash, titulo, texto)
  values (p_cliente, coalesce(btrim(p_titulo), ''), btrim(p_texto)) returning id into r;
  return r;
end $$;

create or replace function public.gestor_avisos_admin_lista(p_senha text)
returns table(id uuid, loja text, lic_id text, titulo text, texto text, criado_em timestamptz,
  entregue_em timestamptz, ciente_em timestamptz, ciente_quem text, cancelado_em timestamptz)
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform public.gn_admin_ok(p_senha);
  return query select a.id, g.loja, g.lic_id, a.titulo, a.texto, a.criado_em, a.entregue_em, a.ciente_em, a.ciente_quem, a.cancelado_em
    from public.gestor_avisos a
    left join public.gestor_nuvem g on g.chave_hash = a.chave_hash and g.slot = 'atual'
   order by a.criado_em desc limit 100;
end $$;

create or replace function public.gestor_aviso_admin_cancelar(p_senha text, p_id uuid)
returns void language plpgsql security definer set search_path = public, extensions as $$
begin
  perform public.gn_admin_ok(p_senha);
  update public.gestor_avisos a set cancelado_em = now() where a.id = p_id and a.ciente_em is null and a.cancelado_em is null;
end $$;

revoke all on function public.gestor_avisos_ler(text) from public;
revoke all on function public.gestor_aviso_ciente(text,uuid,text,timestamptz) from public;
revoke all on function public.gestor_aviso_admin_enviar(text,text,text,text) from public;
revoke all on function public.gestor_avisos_admin_lista(text) from public;
revoke all on function public.gestor_aviso_admin_cancelar(text,uuid) from public;
grant execute on function public.gestor_avisos_ler(text) to anon, authenticated;
grant execute on function public.gestor_aviso_ciente(text,uuid,text,timestamptz) to anon, authenticated;
grant execute on function public.gestor_aviso_admin_enviar(text,text,text,text) to anon, authenticated;
grant execute on function public.gestor_avisos_admin_lista(text) to anon, authenticated;
grant execute on function public.gestor_aviso_admin_cancelar(text,uuid) to anon, authenticated;

notify pgrst, 'reload schema';
select 'PRONTO: avisos ligados' as resultado;
