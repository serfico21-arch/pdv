-- FCosta Gestor 2.6.8: cópia na internet
-- FCosta Gestor: cópia de segurança na internet (gestor 2.6.8)
-- Cada instalação tem um código secreto. O banco guarda só o "resumo" (hash) do código.
-- Ninguém lê as tabelas direto: só pelas funções abaixo, com o código certo
-- (ou com a senha do administrador).

create table if not exists public.gestor_nuvem (
  chave_hash text not null,
  slot text not null check (slot in ('atual','anterior')),
  envio text not null,
  partes int not null,
  tamanho bigint,
  resumo jsonb,
  versao_app text,
  lic_id text,
  loja text,
  salvo_em timestamptz not null default now(),
  primary key (chave_hash, slot)
);
create table if not exists public.gestor_nuvem_partes (
  chave_hash text not null,
  envio text not null,
  n int not null,
  dados text not null,
  criado timestamptz not null default now(),
  primary key (chave_hash, envio, n)
);
create table if not exists public.gestor_nuvem_config (
  nome text primary key,
  valor text not null
);
alter table public.gestor_nuvem enable row level security;
alter table public.gestor_nuvem_partes enable row level security;
alter table public.gestor_nuvem_config enable row level security;
revoke all on public.gestor_nuvem, public.gestor_nuvem_partes, public.gestor_nuvem_config from anon, authenticated;

create or replace function public.gn_hash(p text) returns text
language sql immutable set search_path = public, extensions as $$
  select encode(extensions.digest('fcosta-nuvem:' || coalesce(p,''), 'sha256'), 'hex')
$$;
revoke all on function public.gn_hash(text) from public, anon, authenticated;

create or replace function public.gn_chave_ok(p text) returns text
language plpgsql set search_path = public, extensions as $$
begin
  if p is null or length(p) < 20 or length(p) > 80 then
    raise exception 'codigo invalido';
  end if;
  return public.gn_hash(p);
end $$;
revoke all on function public.gn_chave_ok(text) from public, anon, authenticated;

create or replace function public.gn_admin_ok(p text) returns void
language plpgsql set search_path = public, extensions as $$
begin
  if p is null or not exists (select 1 from public.gestor_nuvem_config
      where nome = 'admin_hash' and valor = public.gn_hash('adm:' || p)) then
    perform pg_sleep(1);
    raise exception 'senha do administrador errada';
  end if;
end $$;
revoke all on function public.gn_admin_ok(text) from public, anon, authenticated;

-- envia uma parte (até ~1,5 MB de texto)
create or replace function public.gestor_nuvem_parte(p_chave text, p_envio text, p_n int, p_dados text)
returns void language plpgsql security definer set search_path = public, extensions as $$
declare h text := public.gn_chave_ok(p_chave);
begin
  if p_envio !~ '^[A-Za-z0-9_-]{6,40}$' or p_n < 0 or p_n > 199 or length(p_dados) > 1600000 then
    raise exception 'parte invalida';
  end if;
  if pg_total_relation_size('public.gestor_nuvem_partes') > 350000000 then
    raise exception 'espaco da nuvem cheio';
  end if;
  insert into public.gestor_nuvem_partes(chave_hash, envio, n, dados)
  values (h, p_envio, p_n, p_dados)
  on conflict (chave_hash, envio, n) do update set dados = excluded.dados, criado = now();
end $$;

-- fecha o envio: vira a cópia "atual"; a de outro dia vira "anterior"
create or replace function public.gestor_nuvem_concluir(p_chave text, p_envio text, p_partes int, p_tamanho bigint,
  p_resumo jsonb, p_versao text, p_lic text, p_loja text)
returns jsonb language plpgsql security definer set search_path = public, extensions as $$
declare
  h text := public.gn_chave_ok(p_chave);
  a public.gestor_nuvem%rowtype;
  tot_novo numeric; tot_atual numeric;
  hoje date := (now() at time zone 'America/Sao_Paulo')::date;
begin
  if (select count(*) from public.gestor_nuvem_partes where chave_hash = h and envio = p_envio and n < p_partes) <> p_partes then
    raise exception 'faltam partes';
  end if;
  select * into a from public.gestor_nuvem where chave_hash = h and slot = 'atual';
  if found and a.envio <> p_envio then
    tot_novo  := coalesce((p_resumo->>'produtos')::numeric,0) + coalesce((p_resumo->>'vendas')::numeric,0) + coalesce((p_resumo->>'movimentos')::numeric,0);
    tot_atual := coalesce((a.resumo->>'produtos')::numeric,0) + coalesce((a.resumo->>'vendas')::numeric,0) + coalesce((a.resumo->>'movimentos')::numeric,0);
    -- outro dia, ou a nova tem bem menos dados: guarda a atual como "anterior"
    if (a.salvo_em at time zone 'America/Sao_Paulo')::date <> hoje or (tot_atual > 50 and tot_novo < tot_atual * 0.7) then
      delete from public.gestor_nuvem_partes where chave_hash = h
        and envio = (select g.envio from public.gestor_nuvem g where g.chave_hash = h and g.slot = 'anterior');
      delete from public.gestor_nuvem where chave_hash = h and slot = 'anterior';
      update public.gestor_nuvem set slot = 'anterior' where chave_hash = h and slot = 'atual';
    else
      delete from public.gestor_nuvem where chave_hash = h and slot = 'atual';
      delete from public.gestor_nuvem_partes where chave_hash = h and envio = a.envio
        and envio not in (select g.envio from public.gestor_nuvem g where g.chave_hash = h);
    end if;
  elsif found then
    delete from public.gestor_nuvem where chave_hash = h and slot = 'atual';
  end if;
  insert into public.gestor_nuvem(chave_hash, slot, envio, partes, tamanho, resumo, versao_app, lic_id, loja)
  values (h, 'atual', p_envio, p_partes, p_tamanho, p_resumo, left(p_versao,20), left(p_lic,40), left(p_loja,120));
  -- limpa partes que não pertencem a nenhuma cópia guardada (e envios abandonados há mais de 1 dia)
  delete from public.gestor_nuvem_partes p
   where p.chave_hash = h and p.envio <> p_envio
     and p.envio not in (select g.envio from public.gestor_nuvem g where g.chave_hash = h)
     and p.criado < now() - interval '2 hours';
  delete from public.gestor_nuvem_partes p where p.chave_hash = h and p.envio = p_envio and p.n >= p_partes;
  return jsonb_build_object('ok', true, 'salvo_em', now());
end $$;

-- lista as cópias de um código
create or replace function public.gestor_nuvem_info(p_chave text)
returns table(slot text, salvo_em timestamptz, partes int, tamanho bigint, resumo jsonb, versao_app text, lic_id text, loja text)
language plpgsql security definer set search_path = public, extensions as $$
declare h text := public.gn_chave_ok(p_chave);
begin
  return query select g.slot, g.salvo_em, g.partes, g.tamanho, g.resumo, g.versao_app, g.lic_id, g.loja
    from public.gestor_nuvem g where g.chave_hash = h order by g.slot = 'atual' desc;
end $$;

-- lê uma parte de uma cópia
create or replace function public.gestor_nuvem_ler(p_chave text, p_slot text, p_n int)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare h text := public.gn_chave_ok(p_chave); r text;
begin
  select p.dados into r from public.gestor_nuvem g
    join public.gestor_nuvem_partes p on p.chave_hash = g.chave_hash and p.envio = g.envio
   where g.chave_hash = h and g.slot = p_slot and p.n = p_n;
  return r;
end $$;

-- ADMINISTRADOR: lista as cópias de todos os clientes
create or replace function public.gestor_nuvem_admin_lista(p_senha text)
returns table(cliente text, slot text, salvo_em timestamptz, partes int, tamanho bigint, resumo jsonb, versao_app text, lic_id text, loja text)
language plpgsql security definer set search_path = public, extensions as $$
begin
  perform public.gn_admin_ok(p_senha);
  return query select g.chave_hash, g.slot, g.salvo_em, g.partes, g.tamanho, g.resumo, g.versao_app, g.lic_id, g.loja
    from public.gestor_nuvem g order by g.loja, g.lic_id, g.slot = 'atual' desc;
end $$;

-- ADMINISTRADOR: lê uma parte da cópia de um cliente
create or replace function public.gestor_nuvem_admin_ler(p_senha text, p_cliente text, p_slot text, p_n int)
returns text language plpgsql security definer set search_path = public, extensions as $$
declare r text;
begin
  perform public.gn_admin_ok(p_senha);
  select p.dados into r from public.gestor_nuvem g
    join public.gestor_nuvem_partes p on p.chave_hash = g.chave_hash and p.envio = g.envio
   where g.chave_hash = p_cliente and g.slot = p_slot and p.n = p_n;
  return r;
end $$;

revoke all on function public.gestor_nuvem_parte(text,text,int,text) from public;
revoke all on function public.gestor_nuvem_concluir(text,text,int,bigint,jsonb,text,text,text) from public;
revoke all on function public.gestor_nuvem_info(text) from public;
revoke all on function public.gestor_nuvem_ler(text,text,int) from public;
revoke all on function public.gestor_nuvem_admin_lista(text) from public;
revoke all on function public.gestor_nuvem_admin_ler(text,text,text,int) from public;
grant execute on function public.gestor_nuvem_parte(text,text,int,text) to anon, authenticated;
grant execute on function public.gestor_nuvem_concluir(text,text,int,bigint,jsonb,text,text,text) to anon, authenticated;
grant execute on function public.gestor_nuvem_info(text) to anon, authenticated;
grant execute on function public.gestor_nuvem_ler(text,text,int) to anon, authenticated;
grant execute on function public.gestor_nuvem_admin_lista(text) to anon, authenticated;
grant execute on function public.gestor_nuvem_admin_ler(text,text,text,int) to anon, authenticated;


select 'PRONTO: copia na internet ligada' as resultado;
-- (a senha do administrador é gravada à parte, só o resumo dela fica no banco)
