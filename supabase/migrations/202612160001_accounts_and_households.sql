-- Apply to a Supabase project with email confirmation enabled.
begin;
create schema if not exists sobremesa_private;
revoke all on schema sobremesa_private from public, anon, authenticated;
create table sobremesa_private.homes(id uuid primary key default gen_random_uuid(), name text not null, owner_id uuid references auth.users on delete set null);
create table sobremesa_private.members(home_id uuid references sobremesa_private.homes on delete cascade, user_id uuid references auth.users on delete cascade, primary key(home_id,user_id));
create table sobremesa_private.invites(token uuid primary key default gen_random_uuid(),home_id uuid references sobremesa_private.homes on delete cascade, email text not null,expires timestamptz not null default now()+interval '2 days');
create table sobremesa_private.documents(user_id uuid references auth.users on delete cascade,home_id uuid references sobremesa_private.homes on delete cascade, section text not null, revision bigint not null, body jsonb, check(num_nonnulls(user_id,home_id)=1));
create unique index private_document on sobremesa_private.documents(user_id,section) where user_id is not null;
create unique index shared_document on sobremesa_private.documents(home_id,section) where home_id is not null;
alter table sobremesa_private.homes enable row level security;
alter table sobremesa_private.members enable row level security;
alter table sobremesa_private.invites enable row level security;
alter table sobremesa_private.documents enable row level security;

create function sobremesa_private.actor() returns uuid language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 if not exists(select 1 from auth.sessions s join auth.users a on a.id=s.user_id where a.id=u and a.email_confirmed_at is not null and s.id=(auth.jwt()->>'session_id')::uuid and (s.not_after is null or s.not_after>now())) then raise exception 'Se requiere una sesión verificada' using errcode='42501';end if;
 return u;
end $$;

create function public.sobremesa_home(action text, home uuid default null, value text default '') returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=sobremesa_private.actor(); h uuid; token uuid;
begin
 case action
 when 'list' then return (select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'name',a.name,'admin',a.owner_id=u)),'[]') from sobremesa_private.homes a join sobremesa_private.members m on m.home_id=a.id where m.user_id=u);
 when 'create' then
 if length(trim(value)) not between 1 and 120 then raise exception 'Nombre no válido';end if;
 insert into sobremesa_private.homes(name,owner_id) values(trim(value),u) returning id into h;
 insert into sobremesa_private.members values(h,u);return to_jsonb(h);
 when 'invite' then
 if not exists(select 1 from sobremesa_private.homes where id=home and owner_id=u) then raise insufficient_privilege;end if;
 insert into sobremesa_private.invites(home_id,email) values(home,lower(trim(value))) returning invites.token into token;return to_jsonb(token);
 when 'join' then
 delete from sobremesa_private.invites where invites.token=value::uuid and expires>now() and email=(select lower(a.email) from auth.users a where a.id=u) returning home_id into h;
 if h is null then raise insufficient_privilege;end if;
 insert into sobremesa_private.members values(h,u) on conflict do nothing;return to_jsonb(h);
 else raise exception 'Acción desconocida';
 end case;
end $$;

create function public.sobremesa_document(section_name text, home uuid default null, expected bigint default null, payload jsonb default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=sobremesa_private.actor(); doc sobremesa_private.documents%rowtype;
begin
 if length(section_name) not between 1 and 160 then raise exception 'Sección no válida';end if;
 if home is not null and (section_name not in ('shopping','meals','budget','pantry') or not exists(select 1 from sobremesa_private.members where home_id=home and user_id=u)) then raise insufficient_privilege;end if;
 perform pg_advisory_xact_lock(hashtextextended(coalesce(home,u)::text||section_name,0));
 select * into doc from sobremesa_private.documents d where d.section=section_name and ((home is null and d.user_id=u) or d.home_id=home);
 if expected is not null and expected=coalesce(doc.revision,0) then
 if octet_length(coalesce(payload::text,''))>16000000 then raise exception 'Sección demasiado grande';end if;
 if doc.revision is null then
 insert into sobremesa_private.documents values(case when home is null then u end,home,section_name,1,payload) returning * into doc;
 else update sobremesa_private.documents d set revision=d.revision+1,body=payload where d.section=section_name and ((home is null and d.user_id=u) or d.home_id=home) returning * into doc;
 end if;
 return jsonb_build_object('revision',doc.revision,'value',doc.body,'conflict',false);
 end if;
 return jsonb_build_object('revision',coalesce(doc.revision,0),'value',doc.body,'conflict',expected is not null);
end $$;

create function public.sobremesa_session(action text, target uuid default null) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=sobremesa_private.actor();
begin
 case action
 when 'list' then return (select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'created',s.created_at,'current',s.id=(auth.jwt()->>'session_id')::uuid)),'[]') from auth.sessions s where s.user_id=u and (s.not_after is null or s.not_after>now()));
 when 'revoke' then delete from auth.sessions where user_id=u and id=target;
 when 'delete' then
 update sobremesa_private.homes h set owner_id=(select m.user_id from sobremesa_private.members m where m.home_id=h.id and m.user_id<>u order by m.user_id limit 1) where h.owner_id=u;
 delete from sobremesa_private.homes where owner_id is null;
 delete from auth.users where id=u;
 else raise exception 'Acción desconocida';end case;
 return 'true'::jsonb;
end $$;
create function public.sobremesa_sections() returns jsonb language sql security definer set search_path='' as $$
 select coalesce(jsonb_agg(d.section),'[]') from sobremesa_private.documents d where d.user_id=sobremesa_private.actor()
$$;
revoke all on function public.sobremesa_sections() from public,anon;
grant execute on function public.sobremesa_sections() to authenticated;
revoke all on function public.sobremesa_home(text,uuid,text),public.sobremesa_document(text,uuid,bigint,jsonb),public.sobremesa_session(text,uuid) from public,anon;
grant execute on function public.sobremesa_home(text,uuid,text),public.sobremesa_document(text,uuid,bigint,jsonb),public.sobremesa_session(text,uuid) to authenticated;
commit;
