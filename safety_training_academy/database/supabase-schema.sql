-- SAFETY Training Academy — Supabase / PostgreSQL
-- À exécuter dans Supabase > SQL Editor avec un projet neuf.
-- Important : ne jamais exposer la clé service_role dans le navigateur.

create extension if not exists pgcrypto;

do $$ begin
  create type public.app_role as enum ('student','instructor','secretary','admin');
exception when duplicate_object then null; end $$;
do $$ begin
  create type public.payment_status as enum ('pending','under_review','paid','rejected','refunded');
exception when duplicate_object then null; end $$;
do $$ begin
  create type public.enrollment_status as enum ('pending','active','completed','cancelled');
exception when duplicate_object then null; end $$;
do $$ begin
  create type public.certificate_status as enum ('locked','eligible','issued','revoked');
exception when duplicate_object then null; end $$;

-- Profil associé à l'identité Supabase Auth.
create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  phone text,
  country text,
  role public.app_role not null default 'student',
  preferred_language text not null default 'fr' check (preferred_language in ('fr','en')),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  insert into public.profiles(id, full_name)
  values (new.id, coalesce(new.raw_user_meta_data->>'full_name',''))
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

-- Fonction de rôle sécurisée : les étudiants ne peuvent pas s'attribuer un rôle admin.
create or replace function public.current_app_role()
returns public.app_role language sql stable security definer set search_path = public
as $$
  select role from public.profiles where id = auth.uid()
$$;

create or replace function public.is_staff()
returns boolean language sql stable security definer set search_path = public
as $$
  select coalesce(public.current_app_role() in ('instructor','secretary','admin'), false)
$$;

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path = public
as $$
  select coalesce(public.current_app_role() = 'admin', false)
$$;

-- Empêche un utilisateur connecté de s'attribuer un rôle privilégié.
-- Les changements de rôle doivent être faits par un admin ou par l'opérateur
-- de confiance depuis le SQL Editor / un backend protégé.
create or replace function public.protect_profile_role()
returns trigger language plpgsql security definer set search_path = public
as $$
begin
  if new.role is distinct from old.role
     and auth.uid() is not null
     and not public.is_admin() then
    raise exception 'Only an administrator can change account roles';
  end if;
  new.updated_at := now();
  return new;
end;
$$;
drop trigger if exists protect_profile_role_trigger on public.profiles;
create trigger protect_profile_role_trigger
before update on public.profiles
for each row execute procedure public.protect_profile_role();

create table if not exists public.categories (
  id uuid primary key default gen_random_uuid(),
  name_fr text not null,
  name_en text,
  slug text not null unique,
  description_fr text,
  description_en text,
  sort_order int not null default 0,
  is_active boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.courses (
  id uuid primary key default gen_random_uuid(),
  category_id uuid references public.categories(id) on delete set null,
  title_fr text not null,
  title_en text,
  slug text not null unique,
  summary_fr text,
  summary_en text,
  description_fr text,
  description_en text,
  learning_outcomes jsonb not null default '[]'::jsonb,
  practical_available boolean not null default false,
  certification_theory_fee_xaf bigint not null default 0 check (certification_theory_fee_xaf >= 0),
  certification_practical_fee_xaf bigint not null default 0 check (certification_practical_fee_xaf >= 0),
  registration_fee_xaf bigint not null default 50000 check (registration_fee_xaf >= 0),
  cover_image_path text,
  is_published boolean not null default false,
  created_by uuid references public.profiles(id) on delete set null,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.modules (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title_fr text not null,
  title_en text,
  description_fr text,
  sort_order int not null default 0,
  is_published boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.lessons (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  title_fr text not null,
  title_en text,
  body_fr text,
  body_en text,
  video_url text,
  image_paths jsonb not null default '[]'::jsonb,
  resource_paths jsonb not null default '[]'::jsonb,
  sort_order int not null default 0,
  estimated_minutes int,
  is_published boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.enrollments (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid not null references public.courses(id) on delete restrict,
  path_type text not null check (path_type in ('theory','theory_practical')),
  status public.enrollment_status not null default 'pending',
  access_granted boolean not null default false,
  enrolled_at timestamptz not null default now(),
  completed_at timestamptz,
  unique(student_id, course_id)
);

create table if not exists public.lesson_progress (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  lesson_id uuid not null references public.lessons(id) on delete cascade,
  completed boolean not null default false,
  completed_at timestamptz,
  unique(student_id, lesson_id)
);

create table if not exists public.quizzes (
  id uuid primary key default gen_random_uuid(),
  module_id uuid not null references public.modules(id) on delete cascade,
  title_fr text not null,
  instructions_fr text,
  is_published boolean not null default false,
  created_at timestamptz not null default now()
);

create table if not exists public.quiz_questions (
  id uuid primary key default gen_random_uuid(),
  quiz_id uuid not null references public.quizzes(id) on delete cascade,
  prompt_fr text not null,
  options jsonb not null default '[]'::jsonb,
  correct_answer jsonb not null,
  explanation_fr text,
  points numeric(6,2) not null default 1,
  sort_order int not null default 0
);

-- Examen final : les questions et réponses correctes ne sont accessibles qu'au personnel.
create table if not exists public.final_exams (
  id uuid primary key default gen_random_uuid(),
  course_id uuid not null references public.courses(id) on delete cascade,
  title_fr text not null,
  duration_minutes int not null default 60,
  is_published boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.final_exam_questions (
  id uuid primary key default gen_random_uuid(),
  exam_id uuid not null references public.final_exams(id) on delete cascade,
  prompt_fr text not null,
  options jsonb not null default '[]'::jsonb,
  correct_answer jsonb not null,
  explanation_fr text,
  points numeric(6,2) not null default 1,
  sort_order int not null default 0
);
create table if not exists public.exam_attempts (
  id uuid primary key default gen_random_uuid(),
  student_id uuid not null references public.profiles(id) on delete cascade,
  exam_id uuid not null references public.final_exams(id) on delete restrict,
  answers jsonb not null default '{}'::jsonb,
  score numeric(5,2),
  passed boolean,
  submitted_at timestamptz,
  graded_at timestamptz,
  created_at timestamptz not null default now()
);

-- Paramètres privés : le seuil de réussite ne doit pas être lisible par les étudiants.
create table if not exists public.private_settings (
  setting_key text primary key,
  setting_value jsonb not null,
  updated_at timestamptz not null default now()
);
insert into public.private_settings(setting_key,setting_value)
values ('exam_pass_mark_out_of_20','16'::jsonb),('registration_fee_xaf','50000'::jsonb)
on conflict (setting_key) do nothing;

create table if not exists public.invoices (
  id uuid primary key default gen_random_uuid(),
  invoice_number text not null unique,
  student_id uuid not null references public.profiles(id) on delete restrict,
  enrollment_id uuid references public.enrollments(id) on delete set null,
  invoice_type text not null check (invoice_type in ('registration','certification','other')),
  description text not null,
  amount_xaf bigint not null check (amount_xaf >= 0),
  status public.payment_status not null default 'pending',
  issued_at timestamptz not null default now(),
  due_at timestamptz,
  paid_at timestamptz
);

create table if not exists public.payments (
  id uuid primary key default gen_random_uuid(),
  invoice_id uuid not null references public.invoices(id) on delete restrict,
  student_id uuid not null references public.profiles(id) on delete restrict,
  method text not null check (method in ('orange_money','mtn_momo','moov_money','wave','mpesa','bank_transfer','interac','card','cash_branch','other')),
  status public.payment_status not null default 'pending',
  provider_reference text,
  proof_path text,
  submitted_at timestamptz not null default now(),
  verified_by uuid references public.profiles(id) on delete set null,
  verified_at timestamptz,
  verification_note text
);

create table if not exists public.certificates (
  id uuid primary key default gen_random_uuid(),
  certificate_number text not null unique,
  student_id uuid not null references public.profiles(id) on delete restrict,
  enrollment_id uuid not null references public.enrollments(id) on delete restrict,
  status public.certificate_status not null default 'locked',
  certificate_type text not null check (certificate_type in ('theory','theory_practical')),
  file_path text,
  verification_token uuid not null default gen_random_uuid() unique,
  issued_at timestamptz,
  created_at timestamptz not null default now()
);

create table if not exists public.discussions (
  id uuid primary key default gen_random_uuid(),
  author_id uuid not null references public.profiles(id) on delete cascade,
  course_id uuid references public.courses(id) on delete set null,
  title text not null,
  body text not null,
  is_visible boolean not null default true,
  created_at timestamptz not null default now()
);
create table if not exists public.discussion_replies (
  id uuid primary key default gen_random_uuid(),
  discussion_id uuid not null references public.discussions(id) on delete cascade,
  author_id uuid not null references public.profiles(id) on delete cascade,
  body text not null,
  is_visible boolean not null default true,
  created_at timestamptz not null default now()
);

create table if not exists public.partners (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  logo_path text,
  website_url text,
  sort_order int not null default 0,
  is_active boolean not null default true
);
create table if not exists public.announcements (
  id uuid primary key default gen_random_uuid(),
  message_fr text not null,
  message_en text,
  is_active boolean not null default true,
  starts_at timestamptz,
  ends_at timestamptz,
  sort_order int not null default 0
);

-- RLS partout.
alter table public.profiles enable row level security;
alter table public.categories enable row level security;
alter table public.courses enable row level security;
alter table public.modules enable row level security;
alter table public.lessons enable row level security;
alter table public.enrollments enable row level security;
alter table public.lesson_progress enable row level security;
alter table public.quizzes enable row level security;
alter table public.quiz_questions enable row level security;
alter table public.final_exams enable row level security;
alter table public.final_exam_questions enable row level security;
alter table public.exam_attempts enable row level security;
alter table public.private_settings enable row level security;
alter table public.invoices enable row level security;
alter table public.payments enable row level security;
alter table public.certificates enable row level security;
alter table public.discussions enable row level security;
alter table public.discussion_replies enable row level security;
alter table public.partners enable row level security;
alter table public.announcements enable row level security;

-- Profils : chaque personne lit son profil; personnel autorisé selon rôle.
create policy "profile read own or admin" on public.profiles for select
using (id = auth.uid() or public.is_admin());
create policy "profile update own safe fields" on public.profiles for update
using (id = auth.uid() or public.is_admin())
with check (id = auth.uid() or public.is_admin());

-- Catalogue public.
create policy "categories visible" on public.categories for select
using (is_active or public.is_admin());
create policy "courses published visible" on public.courses for select
using (is_published or public.is_staff());
create policy "modules visible" on public.modules for select
using (is_published and exists(select 1 from public.courses c where c.id=course_id and c.is_published) or public.is_staff());
create policy "lessons enrolled only" on public.lessons for select
using (
  public.is_staff() or (
    is_published and exists (
      select 1 from public.modules m
      join public.enrollments e on e.course_id=m.course_id
      where m.id=module_id and e.student_id=auth.uid()
        and e.status in ('active','completed') and e.access_granted=true
    )
  )
);
create policy "partners visible" on public.partners for select using (is_active or public.is_admin());
create policy "announcements visible" on public.announcements for select
using (is_active and (starts_at is null or starts_at<=now()) and (ends_at is null or ends_at>=now()) or public.is_admin());

-- Progression et inscriptions.
create policy "enrollments own read" on public.enrollments for select
using (student_id=auth.uid() or public.is_admin() or public.current_app_role()='instructor');
create policy "lesson progress own read" on public.lesson_progress for select
using (student_id=auth.uid() or public.is_staff());
create policy "lesson progress own insert" on public.lesson_progress for insert
with check (student_id=auth.uid() and exists(
  select 1 from public.lessons l join public.modules m on m.id=l.module_id
  join public.enrollments e on e.course_id=m.course_id
  where l.id=lesson_id and e.student_id=auth.uid() and e.access_granted=true and e.status in ('active','completed')
));
create policy "lesson progress own update" on public.lesson_progress for update
using (student_id=auth.uid()) with check (student_id=auth.uid());

-- Quiz/exam: personnel seulement pour la banque de questions et corrigés.
create policy "quiz visible to staff" on public.quizzes for select using (public.is_staff());
create policy "quiz questions staff only" on public.quiz_questions for select using (public.is_staff());
create policy "final exams staff only" on public.final_exams for select using (public.is_staff());
create policy "final exam questions staff only" on public.final_exam_questions for select using (public.is_staff());
create policy "exam attempts own read" on public.exam_attempts for select
using (student_id=auth.uid() or public.is_staff());

-- Paramètres privés : uniquement admin. Ne jamais exposer le seuil au client étudiant.
create policy "private settings admin only" on public.private_settings for select using (public.is_admin());

-- Factures, paiements, certificats.
create policy "invoice own read" on public.invoices for select
using (student_id=auth.uid() or public.current_app_role() in ('secretary','admin'));
create policy "payment own read" on public.payments for select
using (student_id=auth.uid() or public.current_app_role() in ('secretary','admin'));
create policy "certificate own issued read" on public.certificates for select
using ((student_id=auth.uid() and status='issued') or public.current_app_role() in ('secretary','admin'));

-- Communauté : utilisateurs authentifiés peuvent lire et publier; personnel/admin modère.
create policy "discussion read visible" on public.discussions for select
using (is_visible or public.is_staff());
create policy "discussion authenticated create" on public.discussions for insert
to authenticated with check (author_id=auth.uid());
create policy "discussion author update or staff" on public.discussions for update
using (author_id=auth.uid() or public.is_staff())
with check (author_id=auth.uid() or public.is_staff());
create policy "replies read visible" on public.discussion_replies for select
using (is_visible or public.is_staff());
create policy "replies authenticated create" on public.discussion_replies for insert
to authenticated with check (author_id=auth.uid());
create policy "replies author update or staff" on public.discussion_replies for update
using (author_id=auth.uid() or public.is_staff())
with check (author_id=auth.uid() or public.is_staff());

-- Écriture des contenus et opérations financières : via backend privilégié uniquement.
-- Pas de politique INSERT/UPDATE publique pour paiements, factures, certificats,
-- tentatives d'examen, cours, modules, leçons ou banque de questions.
-- Les Netlify Functions doivent vérifier l'identité et utiliser la service role key
-- uniquement côté serveur, jamais dans le navigateur.

-- Accès administrateur initial :
-- 1) Créer ton compte via Supabase Auth.
-- 2) Dans SQL Editor, exécuter (remplacer par l'UUID de ton utilisateur) :
-- update public.profiles set role='admin' where id='UUID-DE-TON-COMPTE';
