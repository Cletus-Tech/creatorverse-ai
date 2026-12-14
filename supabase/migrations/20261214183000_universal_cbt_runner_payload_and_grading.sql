-- CreatorVerse CBT runner, autosave, server-side grading and proctoring.
-- All privileged implementation functions live in a non-exposed schema.
create schema if not exists academic_private;
revoke all on schema academic_private from public,anon,authenticated;
grant usage on schema academic_private to authenticated;

alter table public.academic_assessments
 add column if not exists audience text not null default 'prevarsity',
 add column if not exists randomize_questions boolean not null default false,
 add column if not exists randomize_options boolean not null default false,
 add column if not exists proctoring_mode text not null default 'none',
 add column if not exists require_camera boolean not null default false,
 add column if not exists require_fullscreen boolean not null default false,
 add column if not exists max_focus_losses integer not null default 3,
 add column if not exists max_proctoring_violations integer not null default 5,
 add column if not exists auto_submit_on_violation boolean not null default false,
 add column if not exists question_limit integer;
update public.academic_assessments set require_camera=true,require_fullscreen=true,auto_submit_on_violation=true,max_focus_losses=1,max_proctoring_violations=1 where proctoring_mode='strict';
update public.academic_assessments set require_camera=true where proctoring_mode='face_presence' and require_camera=false;
do $$
begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_audience_check') then
  alter table public.academic_assessments add constraint academic_assessments_audience_check check(audience in ('prevarsity','university','all'));
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_proctoring_mode_check') then
  alter table public.academic_assessments add constraint academic_assessments_proctoring_mode_check check(proctoring_mode in ('none','focus_only','face_presence','strict'));
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_proctoring_requirements_check') then
  alter table public.academic_assessments add constraint academic_assessments_proctoring_requirements_check
   check(((proctoring_mode not in ('face_presence','strict')) or require_camera) and (proctoring_mode<>'strict' or require_fullscreen));
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_strict_auto_submit_check') then
  alter table public.academic_assessments add constraint academic_assessments_strict_auto_submit_check check(proctoring_mode<>'strict' or auto_submit_on_violation);
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_violation_limits_check') then
  alter table public.academic_assessments add constraint academic_assessments_violation_limits_check
   check(max_focus_losses between 0 and 20 and max_proctoring_violations between 1 and 20);
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_question_limit_check') then
  alter table public.academic_assessments add constraint academic_assessments_question_limit_check
   check(question_limit is null or question_limit between 1 and 500);
 end if;
end;
$$;

alter table public.academic_assessment_attempts
 add column if not exists question_order jsonb not null default '[]'::jsonb,
 add column if not exists option_order jsonb not null default '{}'::jsonb,
 add column if not exists last_saved_at timestamptz,
 add column if not exists proctoring_status text not null default 'not_required',
 add column if not exists proctoring_violation_count integer not null default 0,
 add column if not exists focus_loss_count integer not null default 0,
 add column if not exists last_proctoring_event_at timestamptz,
 add column if not exists grading_status text not null default 'auto_graded',
 add column if not exists graded_by uuid references auth.users(id) on delete set null,
 add column if not exists graded_at timestamptz,
 add column if not exists grader_feedback text;
do $$
begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_attempts'::regclass and conname='academic_assessment_attempts_grading_status_check') then
  alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_grading_status_check check(grading_status in ('auto_graded','pending_review','graded'));
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_attempts'::regclass and conname='academic_assessment_attempts_proctoring_status_check') then
  alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_proctoring_status_check check(proctoring_status in ('not_required','pending','active','warning','flagged','completed'));
 end if;
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_attempts'::regclass and conname='academic_assessment_attempts_proctoring_counts_check') then
  alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_proctoring_counts_check check(proctoring_violation_count>=0 and focus_loss_count>=0);
 end if;
 alter table public.academic_assessment_attempts drop constraint if exists academic_assessment_attempts_status_check;
 alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_status_check
  check(status in ('in_progress','submitted','expired','flagged'));
end;
$$;

create table if not exists public.academic_assessment_proctoring_events (
 id uuid primary key default gen_random_uuid(),
 attempt_id uuid not null references public.academic_assessment_attempts(id) on delete cascade,
 assessment_id uuid not null references public.academic_assessments(id) on delete cascade,
 user_id uuid not null references auth.users(id) on delete cascade,
 event_type text not null check(event_type in ('camera_started','camera_stopped','camera_permission_denied','camera_error','face_present','face_missing','multiple_faces','face_looking_away','focus_lost','focus_returned','fullscreen_exited','fullscreen_restored')),
 details jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now()
);
do $$
begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_proctoring_events'::regclass and conname='academic_assessment_proctoring_events_type_check') then
  alter table public.academic_assessment_proctoring_events add constraint academic_assessment_proctoring_events_type_check
   check(event_type in ('camera_started','camera_stopped','camera_permission_denied','camera_error','face_present','face_missing','multiple_faces','face_looking_away','focus_lost','focus_returned','fullscreen_exited','fullscreen_restored'));
 end if;
end;
$$;
create index if not exists academic_assessment_proctoring_events_attempt_idx
 on public.academic_assessment_proctoring_events(attempt_id,created_at desc);
alter table public.academic_assessment_proctoring_events enable row level security;
drop policy if exists academic_assessment_proctoring_events_own_read on public.academic_assessment_proctoring_events;
drop policy if exists academic_assessment_proctoring_events_admin_read on public.academic_assessment_proctoring_events;
create policy academic_assessment_proctoring_events_admin_read on public.academic_assessment_proctoring_events
 for select to authenticated
 using(exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select on public.academic_assessment_proctoring_events to authenticated;

create or replace function academic_private.submit_academic_assessment(p_attempt_id uuid,p_answers jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;
 q record;v_answer jsonb;v_answers jsonb;v_clean jsonb:='{}'::jsonb;
 v_score numeric(8,2):=0;v_max numeric(8,2):=0;v_answer_set text[];v_correct_set text[];
 v_expired boolean;v_final_status text;v_manual boolean:=false;v_grading_status text;
 v_tolerance numeric;
begin
 if v_user is null then raise exception 'Sign in to submit this assessment';end if;
 if jsonb_typeof(coalesce(p_answers,'{}'::jsonb))<>'object' then raise exception 'Answers must be an object';end if;
 if octet_length(coalesce(p_answers,'{}'::jsonb)::text)>250000 then raise exception 'Submission payload is too large';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status='flagged' then return jsonb_build_object('status','flagged','message','This attempt has been locked and sent for administrator review');end if;
 if v_attempt.status<>'in_progress' then raise exception 'This attempt has already been submitted or expired';end if;
 v_expired:=now()>v_attempt.expires_at;v_final_status:=case when v_expired then 'expired' else 'submitted' end;
 v_answers:=coalesce(v_attempt.answers,'{}'::jsonb)||coalesce(p_answers,'{}'::jsonb);
 for q in
  select aq.id,aq.points,aq.question_type,aq.options,aq.question_payload,ak.correct_answer,ak.accepted_answers,ak.answer_tolerance
  from public.academic_assessment_questions aq
  join public.academic_assessment_answer_keys ak on ak.question_id=aq.id
  where aq.assessment_id=v_attempt.assessment_id and aq.published=true
   and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=aq.id::text))
  order by case when jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 then aq.sort_order else array_position(array(select jsonb_array_elements_text(v_attempt.question_order)),aq.id::text) end
 loop
  v_max:=v_max+q.points;v_answer:=v_answers->q.id::text;
  if v_answer is not null and v_answer<>'null'::jsonb then v_clean:=v_clean||jsonb_build_object(q.id::text,v_answer);end if;
  if v_answer is not null and v_answer<>'null'::jsonb then
   if q.question_type in ('essay','code','image_based','audio_based','video_based')
     or (q.question_type='hotspot' and jsonb_typeof(q.correct_answer)<>'object')
     or (q.question_type='passage' and jsonb_array_length(coalesce(q.options,'[]'::jsonb))=0) then
    v_manual:=true;
   elsif q.question_type='multiple_choice' and jsonb_typeof(v_answer)='array' and jsonb_typeof(q.correct_answer)='array' then
    select coalesce(array_agg(value order by value),array[]::text[]) into v_answer_set from jsonb_array_elements_text(v_answer);
    select coalesce(array_agg(value order by value),array[]::text[]) into v_correct_set from jsonb_array_elements_text(q.correct_answer);
    if v_answer_set=v_correct_set then v_score:=v_score+q.points;end if;
   elsif q.question_type in ('numerical','mathematical')
     and jsonb_typeof(v_answer)='string' and jsonb_typeof(q.correct_answer)='string'
     and (v_answer#>>'{}') ~ '^-?[0-9]+([.][0-9]+)?$'
     and (q.correct_answer#>>'{}') ~ '^-?[0-9]+([.][0-9]+)?$' then
    v_tolerance:=coalesce(q.answer_tolerance,0);
    if abs((v_answer#>>'{}')::numeric-(q.correct_answer#>>'{}')::numeric)<=v_tolerance then v_score:=v_score+q.points;end if;
   elsif q.question_type in ('fill_blank','short_text') and jsonb_typeof(v_answer)='string' and jsonb_typeof(q.correct_answer)='string'
     and (lower(btrim(v_answer#>>'{}'))=lower(btrim(q.correct_answer#>>'{}')) or
      exists(select 1 from jsonb_array_elements_text(coalesce(q.accepted_answers,'[]'::jsonb)) a(value)
       where lower(btrim(a.value))=lower(btrim(v_answer#>>'{}')))) then
    v_score:=v_score+q.points;
   elsif q.question_type='hotspot' and jsonb_typeof(v_answer)='object' and jsonb_typeof(q.correct_answer)='object'
     and jsonb_typeof(v_answer->'x')='number' and jsonb_typeof(v_answer->'y')='number'
     and jsonb_typeof(q.correct_answer->'x')='number' and jsonb_typeof(q.correct_answer->'y')='number' then
    v_tolerance:=coalesce(q.answer_tolerance,5);
    if sqrt(power((v_answer->>'x')::numeric-(q.correct_answer->>'x')::numeric,2)+power((v_answer->>'y')::numeric-(q.correct_answer->>'y')::numeric,2))<=v_tolerance then v_score:=v_score+q.points;end if;
   elsif q.question_type='true_false' and jsonb_typeof(v_answer)='string'
     and lower(v_answer#>>'{}')=lower(q.correct_answer#>>'{}') then
    v_score:=v_score+q.points;
   elsif q.question_type in ('single_choice','passage') and v_answer=q.correct_answer then
    v_score:=v_score+q.points;
   elsif q.question_type in ('matching','ordering') and v_answer=q.correct_answer then
    v_score:=v_score+q.points;
   elsif q.question_type='mathematical' and v_answer=q.correct_answer then
    v_score:=v_score+q.points;
   end if;
  end if;
 end loop;
 v_grading_status:=case when v_manual then 'pending_review' else 'auto_graded' end;
 update public.academic_assessment_attempts
 set answers=v_clean,score=v_score,max_score=v_max,status=v_final_status,submitted_at=now(),
  grading_status=v_grading_status,
  proctoring_status=case when proctoring_status in ('not_required','flagged') then proctoring_status else 'completed' end
 where id=p_attempt_id;
 return jsonb_build_object('status',v_final_status,'grading_status',v_grading_status,'score',case when v_manual then null else v_score end,'max_score',v_max,
  'percentage',case when not v_manual and v_max>0 then round(v_score/v_max*100,2) else null end,
  'message',case when v_manual then 'Your responses have been submitted. Some questions require examiner grading.' else null end,
  'submitted_at',now());
end;
$$;

create or replace function academic_private.start_academic_assessment(p_assessment_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid();v_assessment public.academic_assessments%rowtype;v_attempt public.academic_assessment_attempts%rowtype;
 v_attempt_count integer;v_question_count integer;v_question_order jsonb:='[]'::jsonb;v_option_order jsonb:='{}'::jsonb;
begin
 if v_user is null then raise exception 'Sign in to start this assessment';end if;
 perform pg_advisory_xact_lock(hashtextextended(v_user::text||':'||p_assessment_id::text,0));
 select * into v_assessment from public.academic_assessments where id=p_assessment_id and published=true;
 if not found then raise exception 'This assessment is not available';end if;
 if v_assessment.opens_at is not null and now()<v_assessment.opens_at then raise exception 'This assessment has not opened yet';end if;
 if v_assessment.closes_at is not null and now()>v_assessment.closes_at then raise exception 'This assessment has closed';end if;
 if v_assessment.audience='university' and not exists(
  select 1 from public.academic_student_profiles p where p.user_id=v_user and p.verification_status='verified'
   and p.profile_completed=true and p.student_status='current'
 ) then raise exception 'A verified current university student profile is required for this assessment';end if;
 select * into v_attempt from public.academic_assessment_attempts
 where assessment_id=p_assessment_id and user_id=v_user and status='in_progress'
 order by started_at desc limit 1 for update;
 if found then
  if now()<=v_attempt.expires_at then
   if v_assessment.proctoring_mode='strict' and coalesce(v_attempt.last_proctoring_event_at,v_attempt.started_at)<now()-interval '25 seconds' then
    perform academic_private.submit_academic_assessment(v_attempt.id,'{}'::jsonb);
    update public.academic_assessment_attempts set status='flagged',proctoring_status='flagged',grading_status='pending_review',submitted_at=coalesce(submitted_at,now()) where id=v_attempt.id;
    return jsonb_build_object('status','flagged','attempt_id',v_attempt.id,'message','Strict proctoring heartbeat was interrupted. This attempt was locked for administrator review.');
   end if;
   return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,
    'duration_minutes',v_assessment.duration_minutes,'answers',v_attempt.answers,'resumed',true,
    'proctoring_mode',v_assessment.proctoring_mode,'require_camera',v_assessment.require_camera,
    'require_fullscreen',v_assessment.require_fullscreen,'max_focus_losses',v_assessment.max_focus_losses,
    'max_proctoring_violations',v_assessment.max_proctoring_violations,
    'auto_submit_on_violation',v_assessment.auto_submit_on_violation,'proctoring_status',v_attempt.proctoring_status);
  end if;
  perform academic_private.submit_academic_assessment(v_attempt.id,'{}'::jsonb);
 end if;
 select count(*) into v_attempt_count from public.academic_assessment_attempts where assessment_id=p_assessment_id and user_id=v_user;
 if v_attempt_count>=v_assessment.attempts_allowed then raise exception 'You have used all allowed attempts';end if;
 select count(*) into v_question_count from public.academic_assessment_questions q
 join public.academic_assessment_answer_keys k on k.question_id=q.id
 where q.assessment_id=p_assessment_id and q.published=true;
 if v_question_count=0 then raise exception 'This assessment has no fully prepared questions';end if;
 select coalesce(jsonb_agg(chosen.id::text order by chosen.position),'[]'::jsonb) into v_question_order
 from (
  select q.id,row_number() over(order by case when v_assessment.randomize_questions then random() else q.sort_order::double precision end,q.id) as position
  from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id
  where q.assessment_id=p_assessment_id and q.published=true
  order by case when v_assessment.randomize_questions then random() else q.sort_order::double precision end,q.id
  limit least(coalesce(v_assessment.question_limit,v_question_count),500)
 ) chosen;
 select coalesce(jsonb_object_agg(q.id::text,coalesce(opts.ordering,'[]'::jsonb)),'{}'::jsonb) into v_option_order
 from public.academic_assessment_questions q
 cross join lateral (
  select coalesce(jsonb_agg(x.ord order by case when v_assessment.randomize_options then random() else x.ord::double precision end),'[]'::jsonb) as ordering
  from jsonb_array_elements(q.options) with ordinality x(value,ord)
 ) opts
 where q.assessment_id=p_assessment_id and q.published=true
  and exists(select 1 from jsonb_array_elements_text(v_question_order) chosen where chosen.value=q.id::text);
 insert into public.academic_assessment_attempts(assessment_id,user_id,expires_at,question_order,option_order,proctoring_status)
 values(p_assessment_id,v_user,now()+make_interval(mins=>v_assessment.duration_minutes),v_question_order,v_option_order,
  case when v_assessment.proctoring_mode='none' then 'not_required' else 'pending' end)
 returning * into v_attempt;
 return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,
  'duration_minutes',v_assessment.duration_minutes,'answers',v_attempt.answers,'resumed',false,
  'proctoring_mode',v_assessment.proctoring_mode,'require_camera',v_assessment.require_camera,
  'require_fullscreen',v_assessment.require_fullscreen,'max_focus_losses',v_assessment.max_focus_losses,
  'max_proctoring_violations',v_assessment.max_proctoring_violations,
  'auto_submit_on_violation',v_assessment.auto_submit_on_violation,'proctoring_status',v_attempt.proctoring_status);
end;
$$;

create or replace function academic_private.get_academic_assessment_questions(p_attempt_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_question_id uuid;v_q record;
 v_question_order uuid[];v_option_order text[];v_options jsonb;v_payload jsonb;v_match_options jsonb;v_randomize_options boolean;
 v_result jsonb:='[]'::jsonb;v_index integer:=0;
begin
 if v_user is null then raise exception 'Sign in to load assessment questions';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This assessment attempt is not active';end if;
 if now()>v_attempt.expires_at then raise exception 'Assessment time has expired';end if;
 select randomize_options into v_randomize_options from public.academic_assessments where id=v_attempt.assessment_id;
 if jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 then
  select array_agg(q.id order by q.sort_order) into v_question_order
  from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id
  where q.assessment_id=v_attempt.assessment_id and q.published=true;
 else
  select array_agg(x::uuid) into v_question_order from jsonb_array_elements_text(v_attempt.question_order) as a(x);
 end if;
 foreach v_question_id in array v_question_order loop
  select q.id,q.prompt,q.question_type,q.options,q.question_payload,q.points into v_q
  from public.academic_assessment_questions q
  join public.academic_assessment_answer_keys k on k.question_id=q.id
  where q.id=v_question_id and q.assessment_id=v_attempt.assessment_id and q.published=true;
  if found then
   v_index:=v_index+1;
   select array_agg(x) into v_option_order
   from jsonb_array_elements_text(coalesce(v_attempt.option_order->v_question_id::text,'[]'::jsonb)) as a(x);
   if v_option_order is not null and cardinality(v_option_order)>0 then
    select coalesce(jsonb_agg(o.value order by array_position(v_option_order,o.ord::text)),'[]'::jsonb) into v_options
    from jsonb_array_elements(v_q.options) with ordinality as o(value,ord);
   else v_options:=v_q.options;end if;
   v_payload:=coalesce(v_q.question_payload,'{}'::jsonb)-'rubric'-'accepted_answers'-'tolerance'-'hotspot_target'-'correct_answer'-'answer_tolerance';
   if coalesce(v_randomize_options,false) and jsonb_typeof(v_payload->'match_options')='array' then
    select coalesce(jsonb_agg(x.value order by random()),'[]'::jsonb) into v_match_options from jsonb_array_elements(v_payload->'match_options') x(value);
    v_payload:=jsonb_set(v_payload,'{match_options}',v_match_options,true);
   end if;
   v_result:=v_result||jsonb_build_array(jsonb_build_object(
    'id',v_q.id,'prompt',v_q.prompt,'question_type',v_q.question_type,'options',v_options,
    'question_payload',v_payload,'points',v_q.points,'sort_order',v_index
   ));
  end if;
 end loop;
 return v_result;
end;
$$;

create or replace function academic_private.save_academic_assessment_answer(p_attempt_id uuid,p_question_id uuid,p_answer jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_answers jsonb;v_type text;
begin
 if v_user is null then raise exception 'Sign in to save your answer';end if;
 if octet_length(coalesce(p_answer,'null'::jsonb)::text)>50000 then raise exception 'Answer is too large';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This assessment attempt is not active';end if;
 if now()>v_attempt.expires_at then
  perform academic_private.submit_academic_assessment(p_attempt_id,'{}'::jsonb);
  return jsonb_build_object('status','expired');
 end if;
 select question_type into v_type from public.academic_assessment_questions q
 where q.id=p_question_id and q.assessment_id=v_attempt.assessment_id and q.published=true
  and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(
   select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=p_question_id::text
  ));
 if not found then raise exception 'Question does not belong to this assessment attempt';end if;
 if p_answer is not null and p_answer<>'null'::jsonb then
  if v_type='multiple_choice' and jsonb_typeof(p_answer)<>'array' then raise exception 'Select one or more options';end if;
  if v_type in ('single_choice','true_false') and jsonb_typeof(p_answer)<>'string' then raise exception 'Select one option';end if;
  if v_type='matching' and jsonb_typeof(p_answer)<>'object' then raise exception 'Matching answer has an invalid format';end if;
  if v_type='ordering' and jsonb_typeof(p_answer)<>'array' then raise exception 'Ordering answer has an invalid format';end if;
 end if;
 v_answers:=jsonb_set(coalesce(v_attempt.answers,'{}'::jsonb),array[p_question_id::text],coalesce(p_answer,'null'::jsonb),true);
 update public.academic_assessment_attempts set answers=v_answers,last_saved_at=now() where id=p_attempt_id;
 return jsonb_build_object('status','saved','saved_at',now());
end;
$$;

create or replace function academic_private.record_academic_assessment_proctoring_event(
 p_attempt_id uuid,p_event_type text,p_details jsonb default '{}'::jsonb
)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_assessment public.academic_assessments%rowtype;
 v_bad boolean:=false;v_focus integer;v_violations integer;v_flag boolean:=false;v_status text;v_submit jsonb;
begin
 if v_user is null then raise exception 'Sign in to record examination monitoring';end if;
 if p_event_type not in ('camera_started','camera_stopped','camera_permission_denied','camera_error','face_present','face_missing','multiple_faces','face_looking_away','focus_lost','focus_returned','fullscreen_exited','fullscreen_restored') then
  raise exception 'Unsupported proctoring event';
 end if;
 if octet_length(coalesce(p_details,'{}'::jsonb)::text)>2000 then raise exception 'Proctoring event details are too large';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then return jsonb_build_object('status',v_attempt.status,'violation_count',v_attempt.proctoring_violation_count);end if;
 if now()>v_attempt.expires_at then
  v_submit:=academic_private.submit_academic_assessment(p_attempt_id,'{}'::jsonb);
  return jsonb_build_object('status','expired','submission',v_submit);
 end if;
 select * into v_assessment from public.academic_assessments where id=v_attempt.assessment_id;
 v_bad:=p_event_type in ('camera_stopped','camera_permission_denied','camera_error','face_missing','multiple_faces','face_looking_away','focus_lost','fullscreen_exited');
 v_focus:=v_attempt.focus_loss_count+case when p_event_type='focus_lost' then 1 else 0 end;
 v_violations:=v_attempt.proctoring_violation_count+case when v_bad then 1 else 0 end;
 v_flag:=v_assessment.auto_submit_on_violation and
  ((v_assessment.max_focus_losses>0 and v_focus>=v_assessment.max_focus_losses) or v_violations>=v_assessment.max_proctoring_violations);
 insert into public.academic_assessment_proctoring_events(attempt_id,assessment_id,user_id,event_type,details)
 values(p_attempt_id,v_attempt.assessment_id,v_user,p_event_type,coalesce(p_details,'{}'::jsonb));
 v_status:=case when v_flag then 'flagged' when v_bad then 'warning'
  when p_event_type in ('camera_started','face_present','focus_returned','fullscreen_restored') then 'active'
  else v_attempt.proctoring_status end;
 update public.academic_assessment_attempts set focus_loss_count=v_focus,proctoring_violation_count=v_violations,
  proctoring_status=v_status where id=p_attempt_id;
 if v_flag then
  v_submit:=academic_private.submit_academic_assessment(p_attempt_id,'{}'::jsonb);
  update public.academic_assessment_attempts set status='flagged',proctoring_status='flagged',grading_status='pending_review',submitted_at=coalesce(submitted_at,now())
  where id=p_attempt_id;
 end if;
 return jsonb_build_object('status',case when v_flag then 'flagged' else 'in_progress' end,
  'proctoring_status',v_status,'focus_loss_count',v_focus,'violation_count',v_violations,
  'auto_submitted',v_flag,'submission',v_submit);
end;
$$;

drop policy if exists academic_assessment_attempts_own_read on public.academic_assessment_attempts;

create or replace function academic_private.get_my_academic_assessment_history()
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare v_user uuid:=auth.uid();v_result jsonb;
begin
 if v_user is null then raise exception 'Sign in to view your assessment history';end if;
 select coalesce(jsonb_agg(jsonb_build_object(
  'id',a.id,'assessment_id',a.assessment_id,'title',a.title,'assessment_type',a.assessment_type,
  'status',a.status,'grading_status',a.grading_status,'score',case when a.status='flagged' or a.grading_status='pending_review' then null else a.score end,
  'max_score',a.max_score,'percentage',case when a.status<>'flagged' and a.grading_status<>'pending_review' and coalesce(a.max_score,0)>0 then round(a.score/a.max_score*100,2) else null end,
  'started_at',a.started_at,'submitted_at',a.submitted_at,'proctoring_status',a.proctoring_status,
  'proctoring_violation_count',a.proctoring_violation_count,'focus_loss_count',a.focus_loss_count
 ) order by a.started_at desc),'[]'::jsonb) into v_result
 from (
  select t.*,e.title,e.assessment_type from public.academic_assessment_attempts t
  join public.academic_assessments e on e.id=t.assessment_id
  where t.user_id=v_user order by t.started_at desc limit 30
 ) a;
 return v_result;
end;
$$;

create or replace function academic_private.admin_grade_academic_assessment_attempt(
 p_attempt_id uuid,p_question_scores jsonb,p_feedback text default null
)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;
 v_item record;v_question record;v_manual_score numeric(8,2):=0;
 v_count integer:=0;v_expected integer:=0;v_final numeric(8,2);
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then
  raise exception 'Administrator access required';
 end if;
 if jsonb_typeof(p_question_scores)<>'object' then raise exception 'Question scores must be an object keyed by question ID';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status not in ('submitted','expired','flagged') or v_attempt.grading_status<>'pending_review' then
  raise exception 'This attempt is not awaiting manual grading';
 end if;
 select count(*) into v_expected
 from public.academic_assessment_questions q
 where q.assessment_id=v_attempt.assessment_id and q.published=true
  and (q.question_type in ('essay','code','image_based','audio_based','video_based') or (q.question_type='hotspot' and exists(select 1 from public.academic_assessment_answer_keys hk where hk.question_id=q.id and jsonb_typeof(hk.correct_answer)<>'object')) or (q.question_type='passage' and jsonb_array_length(coalesce(q.options,'[]'::jsonb))=0))
  and v_attempt.answers ? q.id::text and v_attempt.answers->q.id::text<>'null'::jsonb
  and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(
   select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=q.id::text
  ));
 for v_item in select key,value from jsonb_each(p_question_scores) loop
  begin
   select q.id,q.points,q.question_type,ak.correct_answer,q.options into v_question from public.academic_assessment_questions q
   join public.academic_assessment_answer_keys ak on ak.question_id=q.id
   where q.id=v_item.key::uuid and q.assessment_id=v_attempt.assessment_id and q.published=true
    and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(
     select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=q.id::text
    ));
  exception when invalid_text_representation then
   raise exception 'A submitted score references an invalid question ID';
  end;
  if not found or not (v_question.question_type in ('essay','code','image_based','audio_based','video_based') or (v_question.question_type='hotspot' and jsonb_typeof(v_question.correct_answer)<>'object') or (v_question.question_type='passage' and jsonb_array_length(coalesce(v_question.options,'[]'::jsonb))=0)) then
   raise exception 'A submitted score references an invalid manual question';
  end if;
  if not (v_attempt.answers ? v_question.id::text) or v_attempt.answers->v_question.id::text='null'::jsonb then
   raise exception 'A question without a candidate response cannot be graded';
  end if;
  if jsonb_typeof(v_item.value)<>'number' then raise exception 'Every score must be numeric';end if;
  if (v_item.value#>>'{}')::numeric<0 or (v_item.value#>>'{}')::numeric>v_question.points then
   raise exception 'A manual score is outside its permitted range';
  end if;
  v_manual_score:=v_manual_score+(v_item.value#>>'{}')::numeric;v_count:=v_count+1;
 end loop;
 if v_count<>v_expected then raise exception 'Grade every submitted manual response before finalising this result';end if;
 v_final:=coalesce(v_attempt.score,0)+v_manual_score;
 update public.academic_assessment_attempts set score=v_final,grading_status='graded',
  status=case when status='flagged' then 'submitted' else status end,
  graded_by=v_user,graded_at=now(),grader_feedback=nullif(btrim(p_feedback),'')
 where id=p_attempt_id;
 return jsonb_build_object('status','graded','score',v_final,'max_score',v_attempt.max_score,
  'percentage',case when coalesce(v_attempt.max_score,0)>0 then round(v_final/v_attempt.max_score*100,2) else 0 end,'graded_at',now());
end;
$$;

-- Public RPC entry points are invoker wrappers; privileged logic is not exposed in public.
create or replace function public.start_academic_assessment(p_assessment_id uuid)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.start_academic_assessment(p_assessment_id);
$$;
create or replace function public.get_academic_assessment_questions(p_attempt_id uuid)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.get_academic_assessment_questions(p_attempt_id);
$$;
create or replace function public.save_academic_assessment_answer(p_attempt_id uuid,p_question_id uuid,p_answer jsonb)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.save_academic_assessment_answer(p_attempt_id,p_question_id,p_answer);
$$;
create or replace function public.submit_academic_assessment(p_attempt_id uuid,p_answers jsonb)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.submit_academic_assessment(p_attempt_id,p_answers);
$$;
create or replace function public.record_academic_assessment_proctoring_event(p_attempt_id uuid,p_event_type text,p_details jsonb default '{}'::jsonb)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.record_academic_assessment_proctoring_event(p_attempt_id,p_event_type,p_details);
$$;
create or replace function public.get_my_academic_assessment_history()
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.get_my_academic_assessment_history();
$$;
create or replace function public.admin_grade_academic_assessment_attempt(p_attempt_id uuid,p_question_scores jsonb,p_feedback text default null)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_grade_academic_assessment_attempt(p_attempt_id,p_question_scores,p_feedback);
$$;

revoke all on function academic_private.start_academic_assessment(uuid) from public,anon;
revoke all on function academic_private.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function academic_private.save_academic_assessment_answer(uuid,uuid,jsonb) from public,anon;
revoke all on function academic_private.submit_academic_assessment(uuid,jsonb) from public,anon;
revoke all on function academic_private.record_academic_assessment_proctoring_event(uuid,text,jsonb) from public,anon;
revoke all on function academic_private.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;
revoke all on function academic_private.get_my_academic_assessment_history() from public,anon;
grant execute on function academic_private.start_academic_assessment(uuid) to authenticated;
grant execute on function academic_private.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function academic_private.save_academic_assessment_answer(uuid,uuid,jsonb) to authenticated;
grant execute on function academic_private.submit_academic_assessment(uuid,jsonb) to authenticated;
grant execute on function academic_private.record_academic_assessment_proctoring_event(uuid,text,jsonb) to authenticated;
grant execute on function academic_private.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;
grant execute on function academic_private.get_my_academic_assessment_history() to authenticated;

revoke all on function public.start_academic_assessment(uuid) from public,anon;
revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.save_academic_assessment_answer(uuid,uuid,jsonb) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
revoke all on function public.record_academic_assessment_proctoring_event(uuid,text,jsonb) from public,anon;
revoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;
revoke all on function public.get_my_academic_assessment_history() from public,anon;
grant execute on function public.start_academic_assessment(uuid) to authenticated;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.save_academic_assessment_answer(uuid,uuid,jsonb) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
grant execute on function public.record_academic_assessment_proctoring_event(uuid,text,jsonb) to authenticated;
grant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;
grant execute on function public.get_my_academic_assessment_history() to authenticated;
