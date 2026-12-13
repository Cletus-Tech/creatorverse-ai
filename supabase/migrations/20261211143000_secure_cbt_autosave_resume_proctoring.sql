alter table public.academic_assessments
 add column if not exists audience text not null default 'prevarsity',
 add column if not exists randomize_questions boolean not null default false,
 add column if not exists randomize_options boolean not null default false,
 add column if not exists proctoring_mode text not null default 'none',
 add column if not exists require_camera boolean not null default false,
 add column if not exists require_fullscreen boolean not null default false,
 add column if not exists max_focus_losses integer not null default 3,
 add column if not exists max_proctoring_violations integer not null default 5,
 add column if not exists auto_submit_on_violation boolean not null default false;
do $$ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_audience_check') then alter table public.academic_assessments add constraint academic_assessments_audience_check check(audience in ('prevarsity','university','all')); end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_proctoring_mode_check') then alter table public.academic_assessments add constraint academic_assessments_proctoring_mode_check check(proctoring_mode in ('none','focus_only','face_presence','strict')); end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_proctoring_requirements_check') then alter table public.academic_assessments add constraint academic_assessments_proctoring_requirements_check check((proctoring_mode not in ('face_presence','strict') or require_camera=true) and (proctoring_mode<>'strict' or require_fullscreen=true)); end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_violation_limits_check') then alter table public.academic_assessments add constraint academic_assessments_violation_limits_check check(max_focus_losses between 0 and 20 and max_proctoring_violations between 1 and 20); end if;
end $$;
alter table public.academic_assessment_attempts
 add column if not exists question_order jsonb not null default '[]'::jsonb,
 add column if not exists option_order jsonb not null default '{}'::jsonb,
 add column if not exists last_saved_at timestamptz,
 add column if not exists proctoring_status text not null default 'not_required',
 add column if not exists proctoring_violation_count integer not null default 0,
 add column if not exists focus_loss_count integer not null default 0;
alter table public.academic_assessment_attempts drop constraint if exists academic_assessment_attempts_status_check;
alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_status_check check(status in ('in_progress','submitted','expired','flagged'));
do $$ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_attempts'::regclass and conname='academic_assessment_attempts_proctoring_status_check') then alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_proctoring_status_check check(proctoring_status in ('not_required','pending','active','warning','flagged','completed')); end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_attempts'::regclass and conname='academic_assessment_attempts_proctoring_counts_check') then alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_proctoring_counts_check check(proctoring_violation_count>=0 and focus_loss_count>=0); end if;
end $$;
create table if not exists public.academic_assessment_proctoring_events (
 id uuid primary key default gen_random_uuid(),attempt_id uuid not null references public.academic_assessment_attempts(id) on delete cascade,
 assessment_id uuid not null references public.academic_assessments(id) on delete cascade,user_id uuid not null references auth.users(id) on delete cascade,
 event_type text not null check(event_type in ('camera_started','camera_stopped','camera_permission_denied','camera_error','face_present','face_missing','multiple_faces','face_looking_away','focus_lost','focus_returned','fullscreen_exited','fullscreen_restored')),
 details jsonb not null default '{}'::jsonb,created_at timestamptz not null default now()
);
create index if not exists academic_assessment_proctoring_events_attempt_idx on public.academic_assessment_proctoring_events(attempt_id,created_at);
create index if not exists academic_assessment_proctoring_events_user_idx on public.academic_assessment_proctoring_events(user_id,created_at desc);
alter table public.academic_assessment_proctoring_events enable row level security;
drop policy if exists academic_assessment_proctoring_events_own_read on public.academic_assessment_proctoring_events;
create policy academic_assessment_proctoring_events_own_read on public.academic_assessment_proctoring_events for select to authenticated using(user_id=(select auth.uid()));
drop policy if exists academic_assessment_proctoring_events_admin_read on public.academic_assessment_proctoring_events;
create policy academic_assessment_proctoring_events_admin_read on public.academic_assessment_proctoring_events for select to authenticated using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select on public.academic_assessment_proctoring_events to authenticated;
drop policy if exists academic_assessment_questions_public_read on public.academic_assessment_questions;

create or replace function public.submit_academic_assessment(p_attempt_id uuid,p_answers jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;q record;v_answer jsonb;v_answers jsonb;v_clean jsonb:='{}'::jsonb;v_score numeric(8,2):=0;v_max numeric(8,2):=0;v_answer_set text[];v_correct_set text[];v_expired boolean;v_final_status text;
begin
 if v_user is null then raise exception 'Sign in to submit this assessment'; end if;
 if jsonb_typeof(coalesce(p_answers,'{}'::jsonb))<>'object' then raise exception 'Answers must be an object'; end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found'; end if;
 if v_attempt.status='flagged' then raise exception 'This attempt has been flagged for administrator review'; end if;
 if v_attempt.status<>'in_progress' then raise exception 'This attempt has already been submitted or expired'; end if;
 v_expired:=now()>v_attempt.expires_at;v_final_status:=case when v_expired then 'expired' else 'submitted' end;
 v_answers:=coalesce(v_attempt.answers,'{}'::jsonb)||coalesce(p_answers,'{}'::jsonb);
 for q in select aq.id,aq.points,aq.question_type,ak.correct_answer from public.academic_assessment_questions aq join public.academic_assessment_answer_keys ak on ak.question_id=aq.id
  where aq.assessment_id=v_attempt.assessment_id and aq.published=true and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=aq.id::text))
  order by case when jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 then aq.sort_order else array_position(array(select jsonb_array_elements_text(v_attempt.question_order)),aq.id::text) end
 loop
  v_max:=v_max+q.points;v_answer:=v_answers->q.id::text;
  if v_answer is not null and v_answer<>'null'::jsonb then
   v_clean:=v_clean||jsonb_build_object(q.id::text,v_answer);
   if q.question_type='multiple_choice' and jsonb_typeof(v_answer)='array' and jsonb_typeof(q.correct_answer)='array' then
    select coalesce(array_agg(v order by v),array[]::text[]) into v_answer_set from jsonb_array_elements_text(v_answer) as a(v);
    select coalesce(array_agg(v order by v),array[]::text[]) into v_correct_set from jsonb_array_elements_text(q.correct_answer) as c(v);
    if v_answer_set=v_correct_set then v_score:=v_score+q.points;end if;
   elsif q.question_type<>'multiple_choice' and v_answer=q.correct_answer then v_score:=v_score+q.points;end if;
  end if;
 end loop;
 update public.academic_assessment_attempts set answers=v_clean,score=v_score,max_score=v_max,status=v_final_status,submitted_at=now(),proctoring_status=case when proctoring_status='not_required' then 'not_required' else 'completed' end where id=p_attempt_id;
 return jsonb_build_object('status',v_final_status,'score',v_score,'max_score',v_max,'percentage',case when v_max>0 then round(v_score/v_max*100,2) else 0 end,'submitted_at',now());
end;
$$;

create or replace function public.start_academic_assessment(p_assessment_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_assessment public.academic_assessments%rowtype;v_attempt public.academic_assessment_attempts%rowtype;v_attempt_count integer;v_question_count integer;v_question_order jsonb:='[]'::jsonb;v_option_order jsonb:='{}'::jsonb;
begin
 if v_user is null then raise exception 'Sign in to start this assessment';end if;
 select * into v_assessment from public.academic_assessments where id=p_assessment_id and published=true;if not found then raise exception 'This assessment is not available';end if;
 if v_assessment.opens_at is not null and now()<v_assessment.opens_at then raise exception 'This assessment has not opened yet';end if;
 if v_assessment.closes_at is not null and now()>v_assessment.closes_at then raise exception 'This assessment has closed';end if;
 if v_assessment.audience='university' and not exists(select 1 from public.academic_student_profiles p where p.user_id=v_user and p.verification_status='verified' and p.profile_completed=true and p.student_status='current') then raise exception 'A verified current university student profile is required for this assessment';end if;
 select * into v_attempt from public.academic_assessment_attempts where assessment_id=p_assessment_id and user_id=v_user and status='in_progress' order by started_at desc limit 1 for update;
 if found then
  if now()<=v_attempt.expires_at then return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,'duration_minutes',v_assessment.duration_minutes,'answers',v_attempt.answers,'resumed',true,'proctoring_mode',v_assessment.proctoring_mode,'require_camera',v_assessment.require_camera,'require_fullscreen',v_assessment.require_fullscreen,'max_focus_losses',v_assessment.max_focus_losses,'max_proctoring_violations',v_assessment.max_proctoring_violations,'auto_submit_on_violation',v_assessment.auto_submit_on_violation,'proctoring_status',v_attempt.proctoring_status);end if;
  perform public.submit_academic_assessment(v_attempt.id,'{}'::jsonb);
 end if;
 select count(*) into v_attempt_count from public.academic_assessment_attempts where assessment_id=p_assessment_id and user_id=v_user;if v_attempt_count>=v_assessment.attempts_allowed then raise exception 'You have used all allowed attempts';end if;
 select count(*) into v_question_count from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.assessment_id=p_assessment_id and q.published=true;if v_question_count=0 then raise exception 'This assessment has no fully prepared questions';end if;
 select coalesce(jsonb_agg(q.id::text order by case when v_assessment.randomize_questions then random() else q.sort_order::double precision end),'[]'::jsonb) into v_question_order from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.assessment_id=p_assessment_id and q.published=true;
 select coalesce(jsonb_object_agg(q.id::text,coalesce(opts.ordering,'[]'::jsonb)),'{}'::jsonb) into v_option_order from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id cross join lateral(select coalesce(jsonb_agg(x.ord order by case when v_assessment.randomize_options then random() else x.ord::double precision end),'[]'::jsonb) ordering from jsonb_array_elements(q.options) with ordinality x(value,ord)) opts where q.assessment_id=p_assessment_id and q.published=true;
 insert into public.academic_assessment_attempts(assessment_id,user_id,expires_at,question_order,option_order,proctoring_status) values(p_assessment_id,v_user,now()+make_interval(mins=>v_assessment.duration_minutes),v_question_order,v_option_order,case when v_assessment.proctoring_mode='none' then 'not_required' else 'pending' end) returning * into v_attempt;
 return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,'duration_minutes',v_assessment.duration_minutes,'answers',v_attempt.answers,'resumed',false,'proctoring_mode',v_assessment.proctoring_mode,'require_camera',v_assessment.require_camera,'require_fullscreen',v_assessment.require_fullscreen,'max_focus_losses',v_assessment.max_focus_losses,'max_proctoring_violations',v_assessment.max_proctoring_violations,'auto_submit_on_violation',v_assessment.auto_submit_on_violation,'proctoring_status',v_attempt.proctoring_status);
end;
$$;

create or replace function public.get_academic_assessment_questions(p_attempt_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_question_id uuid;v_q record;v_question_order uuid[];v_option_order text[];v_options jsonb;v_result jsonb:='[]'::jsonb;v_index integer:=0;
begin
 if v_user is null then raise exception 'Sign in to load assessment questions';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This assessment attempt is not active';end if;
 if now()>v_attempt.expires_at then perform public.submit_academic_assessment(p_attempt_id,'{}'::jsonb);raise exception 'Assessment time has expired';end if;
 if jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 then
  select array_agg(q.id order by q.sort_order) into v_question_order from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.assessment_id=v_attempt.assessment_id and q.published=true;
 else select array_agg(x::uuid) into v_question_order from jsonb_array_elements_text(v_attempt.question_order) as a(x);end if;
 foreach v_question_id in array v_question_order loop
  select q.id,q.prompt,q.question_type,q.options,q.points into v_q from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.id=v_question_id and q.assessment_id=v_attempt.assessment_id and q.published=true;
  if found then
   v_index:=v_index+1;select array_agg(x) into v_option_order from jsonb_array_elements_text(coalesce(v_attempt.option_order->v_question_id::text,'[]'::jsonb)) as a(x);
   if v_option_order is not null and cardinality(v_option_order)>0 then select coalesce(jsonb_agg(o.value order by array_position(v_option_order,o.ord::text)),'[]'::jsonb) into v_options from jsonb_array_elements(v_q.options) with ordinality as o(value,ord);else v_options:=v_q.options;end if;
   v_result:=v_result||jsonb_build_array(jsonb_build_object('id',v_q.id,'prompt',v_q.prompt,'question_type',v_q.question_type,'options',v_options,'points',v_q.points,'sort_order',v_index));
  end if;
 end loop;return v_result;
end;
$$;

create or replace function public.save_academic_assessment_answer(p_attempt_id uuid,p_question_id uuid,p_answer jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_answers jsonb;
begin
 if v_user is null then raise exception 'Sign in to save your answer';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This assessment attempt is not active';end if;
 if now()>v_attempt.expires_at then perform public.submit_academic_assessment(p_attempt_id,'{}'::jsonb);return jsonb_build_object('status','expired');end if;
 if not exists(select 1 from public.academic_assessment_questions q where q.id=p_question_id and q.assessment_id=v_attempt.assessment_id and q.published=true and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=p_question_id::text))) then raise exception 'Question does not belong to this assessment attempt';end if;
 v_answers:=jsonb_set(coalesce(v_attempt.answers,'{}'::jsonb),array[p_question_id::text],coalesce(p_answer,'null'::jsonb),true);
 update public.academic_assessment_attempts set answers=v_answers,last_saved_at=now() where id=p_attempt_id;return jsonb_build_object('status','saved','saved_at',now());
end;
$$;

create or replace function public.record_academic_assessment_proctoring_event(p_attempt_id uuid,p_event_type text,p_details jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_assessment public.academic_assessments%rowtype;v_bad boolean:=false;v_focus integer;v_violations integer;v_flag boolean:=false;v_status text;
begin
 if v_user is null then raise exception 'Sign in to record examination monitoring';end if;
 if p_event_type not in ('camera_started','camera_stopped','camera_permission_denied','camera_error','face_present','face_missing','multiple_faces','face_looking_away','focus_lost','focus_returned','fullscreen_exited','fullscreen_restored') then raise exception 'Unsupported proctoring event';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then return jsonb_build_object('status',v_attempt.status,'violation_count',v_attempt.proctoring_violation_count);end if;
 if now()>v_attempt.expires_at then perform public.submit_academic_assessment(p_attempt_id,'{}'::jsonb);return jsonb_build_object('status','expired');end if;
 select * into v_assessment from public.academic_assessments where id=v_attempt.assessment_id;
 v_bad:=p_event_type in ('camera_stopped','camera_permission_denied','camera_error','face_missing','multiple_faces','face_looking_away','focus_lost','fullscreen_exited');
 v_focus:=v_attempt.focus_loss_count+case when p_event_type='focus_lost' then 1 else 0 end;v_violations:=v_attempt.proctoring_violation_count+case when v_bad then 1 else 0 end;
 v_flag:=v_assessment.auto_submit_on_violation and ((v_focus>=v_assessment.max_focus_losses and v_assessment.max_focus_losses>0) or v_violations>=v_assessment.max_proctoring_violations);
 insert into public.academic_assessment_proctoring_events(attempt_id,assessment_id,user_id,event_type,details) values(p_attempt_id,v_attempt.assessment_id,v_user,p_event_type,coalesce(p_details,'{}'::jsonb));
 v_status:=case when v_flag then 'flagged' when v_bad then 'warning' when p_event_type='camera_started' then 'active' else v_attempt.proctoring_status end;
 update public.academic_assessment_attempts set focus_loss_count=v_focus,proctoring_violation_count=v_violations,proctoring_status=v_status,status=case when v_flag then 'flagged' else status end,submitted_at=case when v_flag then now() else submitted_at end where id=p_attempt_id;
 return jsonb_build_object('status',case when v_flag then 'flagged' else 'in_progress' end,'proctoring_status',v_status,'focus_loss_count',v_focus,'violation_count',v_violations,'auto_flagged',v_flag);
end;
$$;

revoke all on function public.start_academic_assessment(uuid) from public,anon;
revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.save_academic_assessment_answer(uuid,uuid,jsonb) from public,anon;
revoke all on function public.record_academic_assessment_proctoring_event(uuid,text,jsonb) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.start_academic_assessment(uuid) to authenticated;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.save_academic_assessment_answer(uuid,uuid,jsonb) to authenticated;
grant execute on function public.record_academic_assessment_proctoring_event(uuid,text,jsonb) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
