create table if not exists public.academic_assessments (
 id uuid primary key default gen_random_uuid(),title text not null,description text,
 assessment_type text not null default 'practice' check(assessment_type in ('practice','mock','cbt')),
 exam_board_id uuid references public.academic_exam_boards(id) on delete set null,
 subject_id uuid references public.academic_exam_subjects(id) on delete set null,
 topic_id uuid references public.academic_exam_topics(id) on delete set null,
 course_id uuid references public.academic_courses(id) on delete set null,
 duration_minutes integer not null default 30 check(duration_minutes between 1 and 300),
 attempts_allowed integer not null default 1 check(attempts_allowed between 1 and 20),
 opens_at timestamptz,closes_at timestamptz,published boolean not null default false,
 created_by uuid references auth.users(id) on delete set null,created_at timestamptz not null default now(),updated_at timestamptz not null default now()
);
create table if not exists public.academic_assessment_questions (
 id uuid primary key default gen_random_uuid(),assessment_id uuid not null references public.academic_assessments(id) on delete cascade,
 prompt text not null,question_type text not null default 'single_choice' check(question_type in ('single_choice','multiple_choice','short_text')),
 options jsonb not null default '[]'::jsonb,points numeric(6,2) not null default 1 check(points>0),sort_order integer not null default 0,published boolean not null default false,created_at timestamptz not null default now()
);
create table if not exists public.academic_assessment_answer_keys (
 question_id uuid primary key references public.academic_assessment_questions(id) on delete cascade,
 correct_answer jsonb not null,explanation text,updated_by uuid references auth.users(id) on delete set null,updated_at timestamptz not null default now()
);
create table if not exists public.academic_assessment_attempts (
 id uuid primary key default gen_random_uuid(),assessment_id uuid not null references public.academic_assessments(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,started_at timestamptz not null default now(),expires_at timestamptz not null,
 submitted_at timestamptz,score numeric(8,2),max_score numeric(8,2),status text not null default 'in_progress' check(status in ('in_progress','submitted','expired')),
 answers jsonb not null default '{}'::jsonb,created_at timestamptz not null default now()
);
create index if not exists academic_assessments_context_idx on public.academic_assessments(published,assessment_type,subject_id,course_id);
create index if not exists academic_assessment_questions_idx on public.academic_assessment_questions(assessment_id,published,sort_order);
create index if not exists academic_assessment_attempts_user_idx on public.academic_assessment_attempts(user_id,assessment_id,started_at desc);
alter table public.academic_assessments enable row level security;
alter table public.academic_assessment_questions enable row level security;
alter table public.academic_assessment_answer_keys enable row level security;
alter table public.academic_assessment_attempts enable row level security;
grant select on public.academic_assessments,public.academic_assessment_questions to anon,authenticated;
grant insert,update,delete on public.academic_assessments,public.academic_assessment_questions to authenticated;
grant select,insert,update,delete on public.academic_assessment_answer_keys to authenticated;
grant select on public.academic_assessment_attempts to authenticated;
create policy academic_assessments_public_read on public.academic_assessments for select to anon,authenticated using(published);
create policy academic_assessments_admin_manage on public.academic_assessments for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_assessment_questions_public_read on public.academic_assessment_questions for select to anon,authenticated using(published and exists(select 1 from public.academic_assessments a where a.id=assessment_id and a.published));
create policy academic_assessment_questions_admin_manage on public.academic_assessment_questions for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_assessment_answer_keys_admin_manage on public.academic_assessment_answer_keys for all to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_assessment_attempts_own_read on public.academic_assessment_attempts for select to authenticated using(user_id=(select auth.uid()));
create policy academic_assessment_attempts_admin_read on public.academic_assessment_attempts for select to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create or replace function public.start_academic_assessment(p_assessment_id uuid) returns jsonb language plpgsql security definer set search_path to pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_assessment public.academic_assessments%rowtype;v_attempt_count integer;v_question_count integer;v_attempt public.academic_assessment_attempts%rowtype;
begin
 if v_user is null then raise exception 'Sign in to start this assessment';end if;
 select * into v_assessment from public.academic_assessments where id=p_assessment_id and published=true;
 if not found then raise exception 'This assessment is not available';end if;
 if v_assessment.opens_at is not null and now()<v_assessment.opens_at then raise exception 'This assessment has not opened yet';end if;
 if v_assessment.closes_at is not null and now()>v_assessment.closes_at then raise exception 'This assessment has closed';end if;
 select count(*) into v_attempt_count from public.academic_assessment_attempts where assessment_id=p_assessment_id and user_id=v_user;
 if v_attempt_count>=v_assessment.attempts_allowed then raise exception 'You have used all allowed attempts';end if;
 select count(*) into v_question_count from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.assessment_id=p_assessment_id and q.published=true;
 if v_question_count=0 then raise exception 'This assessment has no fully prepared questions';end if;
 insert into public.academic_assessment_attempts(assessment_id,user_id,expires_at) values(p_assessment_id,v_user,now()+make_interval(mins=>v_assessment.duration_minutes)) returning * into v_attempt;
 return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,'duration_minutes',v_assessment.duration_minutes);
end;$$;
create or replace function public.submit_academic_assessment(p_attempt_id uuid,p_answers jsonb) returns jsonb language plpgsql security definer set search_path to pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;q record;v_answer jsonb;v_clean jsonb:='{}'::jsonb;v_score numeric(8,2):=0;v_max numeric(8,2):=0;
begin
 if v_user is null then raise exception 'Sign in to submit this assessment';end if;
 if jsonb_typeof(coalesce(p_answers,'{}'::jsonb))<>'object' then raise exception 'Answers must be an object';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This attempt has already been submitted or expired';end if;
 if now()>v_attempt.expires_at then update public.academic_assessment_attempts set status='expired',submitted_at=now(),answers='{}'::jsonb where id=p_attempt_id;return jsonb_build_object('status','expired','score',0,'max_score',0,'message','Time expired before submission');end if;
 for q in select aq.id,aq.points,ak.correct_answer from public.academic_assessment_questions aq join public.academic_assessment_answer_keys ak on ak.question_id=aq.id where aq.assessment_id=v_attempt.assessment_id and aq.published=true order by aq.sort_order loop
  v_max:=v_max+q.points;v_answer:=p_answers->q.id::text;
  if v_answer is not null then v_clean:=v_clean||jsonb_build_object(q.id::text,v_answer);if v_answer=q.correct_answer then v_score:=v_score+q.points;end if;end if;
 end loop;
 update public.academic_assessment_attempts set answers=v_clean,score=v_score,max_score=v_max,status='submitted',submitted_at=now() where id=p_attempt_id;
 return jsonb_build_object('status','submitted','score',v_score,'max_score',v_max,'percentage',case when v_max>0 then round(v_score/v_max*100,2) else 0 end,'submitted_at',now());
end;$$;
revoke all on function public.start_academic_assessment(uuid) from public;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public;
grant execute on function public.start_academic_assessment(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
