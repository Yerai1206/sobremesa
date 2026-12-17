-- Run only against an empty, disposable PostgreSQL test database.
\set ON_ERROR_STOP on
create role anon;
create role authenticated;
create schema auth;
create table auth.users(id uuid primary key,email text,email_confirmed_at timestamptz);
create table auth.sessions(id uuid primary key,user_id uuid references auth.users on delete cascade,created_at timestamptz default now(),not_after timestamptz);
create function auth.uid() returns uuid language sql as $$select current_setting('fixture.uid')::uuid$$;
create function auth.jwt() returns jsonb language sql as $$select jsonb_build_object('session_id',current_setting('fixture.sid'))$$;
\ir ../migrations/202612160001_accounts_and_households.sql
insert into auth.users values ('12345678-1000-4000-8000-000000000001','a@example.test',now()),('12345678-1000-4000-8000-000000000002','b@example.test',now());
insert into auth.sessions(id,user_id) select id,id from auth.users;
set role authenticated;
set fixture.uid='12345678-1000-4000-8000-000000000001';
set fixture.sid='12345678-1000-4000-8000-000000000001';
do $$
declare h uuid;inv text;result jsonb;
begin
 h:=(public.sobremesa_home('create',null,'Casa')#>>'{}')::uuid;
 inv:=public.sobremesa_home('invite',h,'b@example.test')#>>'{}';
 perform public.sobremesa_document('shopping',h,0,'["arroz"]');
 perform public.sobremesa_document('diario',null,0,'"personal"');
 perform set_config('fixture.uid','12345678-1000-4000-8000-000000000002',false);
 perform set_config('fixture.sid','12345678-1000-4000-8000-000000000002',false);
 begin perform public.sobremesa_document('shopping',h);raise exception 'Acceso antes de aceptar';exception when insufficient_privilege then null;end;
 perform public.sobremesa_home('join',null,inv);
 result:=public.sobremesa_document('shopping',h);
 if result->'value'<>'["arroz"]'::jsonb then raise exception 'Compra compartida incorrecta';end if;
 if public.sobremesa_document('diario',null)->>'value' is not null then raise exception 'Diario visible a otro miembro';end if;
 begin perform public.sobremesa_home('invite',h,'c@example.test');raise exception 'Invitación por miembro';exception when insufficient_privilege then null;end;
end $$;
