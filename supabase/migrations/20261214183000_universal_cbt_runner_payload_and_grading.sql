-- Extend the secure runner to return safe presentation payloads and defer subjective grading.
alter table public.academic_assessment_attempts
 add column if not exists grading_status text not null default 'auto_graded',
 add column if not exists graded_by uuid references auth.users(id) on delete set null,
 add column if not exists graded_at timestamptz,
 add column if not exists grader_feedback text;
do $$ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessment_attempts'::regclass and conname='academic_assessment_attempts_grading_status_check') then
  alter table public.academic_assessment_attempts add constraint academic_assessment_attempts_grading_status_check check(grading_status in ('auto_graded','pending_review','graded'));
 end if;
end $$;

alter table public.academic_assessments add column if not exists question_limit integer;
do $ begin
 if not exists(select 1 from pg_constraint where conrelid='public.academic_assessments'::regclass and conname='academic_assessments_question_limit_check') then
  alter table public.academic_assessments add constraint academic_assessments_question_limit_check check(question_limit is null or question_limit between 1 and 500);
 end if;
end $;

create or replace function public.start_academic_assessment(p_assessment_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $
declare
 v_user uuid:=auth.uid();v_assessment public.academic_assessments%rowtype;v_attempt public.academic_assessment_attempts%rowtype;
 v_attempt_count integer;v_question_count integer;v_question_order jsonb:='[]'::jsonb;v_option_order jsonb:='{}'::jsonb;
begin
 if v_user is null then raise exception 'Sign in to start this assessment';end if;
 select * into v_assessment from public.academic_assessments where id=p_assessment_id and published=true;
 if not found then raise exception 'This assessment is not available';end if;
 if v_assessment.opens_at is not null and now()<v_assessment.opens_at then raise exception 'This assessment has not opened yet';end if;
 if v_assessment.closes_at is not null and now()>v_assessment.closes_at then raise exception 'This assessment has closed';end if;
 if v_assessment.audience='university' and not exists(select 1 from public.academic_student_profiles p where p.user_id=v_user and p.verification_status='verified' and p.profile_completed=true and p.student_status='current') then
  raise exception 'A verified current university student profile is required for this assessment';
 end if;
 select * into v_attempt from public.academic_assessment_attempts where assessment_id=p_assessment_id and user_id=v_user and status='in_progress' order by started_at desc limit 1 for update;
 if found then
  if now()<=v_attempt.expires_at then return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,'duration_minutes',v_assessment.duration_minutes,'answers',v_attempt.answers,'resumed',true,'proctoring_mode',v_assessment.proctoring_mode,'require_camera',v_assessment.require_camera,'require_fullscreen',v_assessment.require_fullscreen,'max_focus_losses',v_assessment.max_focus_losses,'max_proctoring_violations',v_assessment.max_proctoring_violations,'auto_submit_on_violation',v_assessment.auto_submit_on_violation,'proctoring_status',v_attempt.proctoring_status);
  end if;
  perform public.submit_academic_assessment(v_attempt.id,'{}'::jsonb);
 end if;
 select count(*) into v_attempt_count from public.academic_assessment_attempts where assessment_id=p_assessment_id and user_id=v_user;
 if v_attempt_count>=v_assessment.attempts_allowed then raise exception 'You have used all allowed attempts';end if;
 select count(*) into v_question_count from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.assessment_id=p_assessment_id and q.published=true;
 if v_question_count=0 then raise exception 'This assessment has no fully prepared questions';end if;
 select coalesce(jsonb_agg(chosen.id::text order by chosen.position),'[]'::jsonb) into v_question_order
 from (select q.id,row_number() over(order by case when v_assessment.randomize_questions then random() else q.sort_order::double precision end) as position
  from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id
  where q.assessment_id=p_assessment_id and q.published=true
  order by case when v_assessment.randomize_questions then random() else q.sort_order::double precision end
  limit coalesce(v_assessment.question_limit,500)) chosen;
 select coalesce(jsonb_object_agg(q.id::text,coalesce(opts.ordering,'[]'::jsonb)),'{}'::jsonb) into v_option_order
 from public.academic_assessment_questions q
 cross join lateral(select coalesce(jsonb_agg(x.ord order by case when v_assessment.randomize_options then random() else x.ord::double precision end),'[]'::jsonb) ordering
  from jsonb_array_elements(q.options) with ordinality x(value,ord)) opts
 where q.assessment_id=p_assessment_id and q.published=true
  and exists(select 1 from jsonb_array_elements_text(v_question_order) chosen where chosen.value=q.id::text);
 insert into public.academic_assessment_attempts(assessment_id,user_id,expires_at,question_order,option_order,proctoring_status)
 values(p_assessment_id,v_user,now()+make_interval(mins=>v_assessment.duration_minutes),v_question_order,v_option_order,
  case when v_assessment.proctoring_mode='none' then 'not_required' else 'pending' end) returning * into v_attempt;
 return jsonb_build_object('attempt_id',v_attempt.id,'started_at',v_attempt.started_at,'expires_at',v_attempt.expires_at,
  'duration_minutes',v_assessment.duration_minutes,'answers',v_attempt.answers,'resumed',false,'proctoring_mode',v_assessment.proctoring_mode,
  'require_camera',v_assessment.require_camera,'require_fullscreen',v_assessment.require_fullscreen,'max_focus_losses',v_assessment.max_focus_losses,
  'max_proctoring_violations',v_assessment.max_proctoring_violations,'auto_submit_on_violation',v_assessment.auto_submit_on_violation,'proctoring_status',v_attempt.proctoring_status);
end;$$;

create or replace function public.get_academic_assessment_questions(p_attempt_id uuid)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_question_id uuid;v_q record;
 v_question_order uuid[];v_option_order text[];v_options jsonb;v_result jsonb:='[]'::jsonb;v_index integer:=0;
begin
 if v_user is null then raise exception 'Sign in to load assessment questions';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This assessment attempt is not active';end if;
 if now()>v_attempt.expires_at then perform public.submit_academic_assessment(p_attempt_id,'{}'::jsonb);raise exception 'Assessment time has expired';end if;
 if jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 then
  select array_agg(q.id order by q.sort_order) into v_question_order from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id where q.assessment_id=v_attempt.assessment_id and q.published=true;
 else select array_agg(x::uuid) into v_question_order from jsonb_array_elements_text(v_attempt.question_order) as a(x);end if;
 foreach v_question_id in array v_question_order loop
  select q.id,q.prompt,q.question_type,q.options,q.question_payload,q.points into v_q
  from public.academic_assessment_questions q join public.academic_assessment_answer_keys k on k.question_id=q.id
  where q.id=v_question_id and q.assessment_id=v_attempt.assessment_id and q.published=true;
  if found then
   v_index:=v_index+1;
   select array_agg(x) into v_option_order from jsonb_array_elements_text(coalesce(v_attempt.option_order->v_question_id::text,'[]'::jsonb)) as a(x);
   if v_option_order is not null and cardinality(v_option_order)>0 then
    select coalesce(jsonb_agg(o.value order by array_position(v_option_order,o.ord::text)),'[]'::jsonb) into v_options
    from jsonb_array_elements(v_q.options) with ordinality as o(value,ord);
   else v_options:=v_q.options;end if;
   v_result:=v_result||jsonb_build_array(jsonb_build_object('id',v_q.id,'prompt',v_q.prompt,'question_type',v_q.question_type,'options',v_options,'question_payload',coalesce(v_q.question_payload,'{}'::jsonb)-'rubric','points',v_q.points,'sort_order',v_index));
  end if;
 end loop;
 return v_result;
end;$$;

create or replace function public.submit_academic_assessment(p_attempt_id uuid,p_answers jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;q record;v_answer jsonb;v_answers jsonb;
 v_clean jsonb:='{}'::jsonb;v_score numeric(8,2):=0;v_max numeric(8,2):=0;v_answer_set text[];v_correct_set text[];
 v_expired boolean;v_final_status text;v_manual boolean:=false;v_grading_status text;
begin
 if v_user is null then raise exception 'Sign in to submit this assessment';end if;
 if jsonb_typeof(coalesce(p_answers,'{}'::jsonb))<>'object' then raise exception 'Answers must be an object';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status='flagged' then raise exception 'This attempt has been flagged for administrator review';end if;
 if v_attempt.status<>'in_progress' then raise exception 'This attempt has already been submitted or expired';end if;
 v_expired:=now()>v_attempt.expires_at;v_final_status:=case when v_expired then 'expired' else 'submitted' end;
 v_answers:=coalesce(v_attempt.answers,'{}'::jsonb)||coalesce(p_answers,'{}'::jsonb);
 for q in
  select aq.id,aq.points,aq.question_type,aq.question_payload,ak.correct_answer from public.academic_assessment_questions aq
  join public.academic_assessment_answer_keys ak on ak.question_id=aq.id
  where aq.assessment_id=v_attempt.assessment_id and aq.published=true
   and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=aq.id::text))
  order by case when jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 then aq.sort_order else array_position(array(select jsonb_array_elements_text(v_attempt.question_order)),aq.id::text) end
 loop
  v_max:=v_max+q.points;v_answer:=v_answers->q.id::text;
  if v_answer is not null and v_answer<>'null'::jsonb then v_clean:=v_clean||jsonb_build_object(q.id::text,v_answer);end if;
  if q.question_type in ('essay','code','hotspot','image_based','audio_based','video_based') and v_answer is not null and v_answer<>'null'::jsonb then v_manual:=true;
  elsif v_answer is not null and v_answer<>'null'::jsonb then
   if q.question_type='multiple_choice' and jsonb_typeof(v_answer)='array' and jsonb_typeof(q.correct_answer)='array' then
    select coalesce(array_agg(v order by v),array[]::text[]) into v_answer_set from jsonb_array_elements_text(v_answer) as a(v);
    select coalesce(array_agg(v order by v),array[]::text[]) into v_correct_set from jsonb_array_elements_text(q.correct_answer) as c(v);
    if v_answer_set=v_correct_set then v_score:=v_score+q.points;end if;
   elsif q.question_type='numerical' and jsonb_typeof(v_answer)='string' and jsonb_typeof(q.correct_answer)='string'
    and (v_answer#>>'{}') ~ '^-?[0-9]+(\.[0-9]+)?
  end if;
 end loop;
 v_grading_status:=case when v_manual then 'pending_review' else 'auto_graded' end;
 update public.academic_assessment_attempts set answers=v_clean,score=v_score,max_score=v_max,status=v_final_status,
  submitted_at=now(),grading_status=v_grading_status,proctoring_status=case when proctoring_status='not_required' then 'not_required' else 'completed' end
 where id=p_attempt_id;
 return jsonb_build_object('status',v_final_status,'grading_status',v_grading_status,'score',v_score,'max_score',v_max,
  'percentage',case when not v_manual and v_max>0 then round(v_score/v_max*100,2) else null end,
  'message',case when v_manual then 'Your responses have been submitted. Some questions require examiner grading.' else null end,'submitted_at',now());
end;$$;
create or replace function public.admin_grade_academic_assessment_attempt(p_attempt_id uuid,p_question_scores jsonb,p_feedback text default null)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_item record;v_question record;
 v_manual_score numeric(8,2):=0;v_manual_max numeric(8,2):=0;v_count integer:=0;v_expected integer:=0;v_final numeric(8,2);
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then raise exception 'Administrator access required';end if;
 if jsonb_typeof(p_question_scores)<>'object' then raise exception 'Question scores must be an object keyed by question ID';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status not in ('submitted','expired') or v_attempt.grading_status<>'pending_review' then raise exception 'This attempt is not awaiting manual grading';end if;
 select count(*),coalesce(sum(points),0) into v_expected,v_manual_max from public.academic_assessment_questions
 where assessment_id=v_attempt.assessment_id and published=true and question_type in ('essay','code','hotspot','image_based','audio_based','video_based')\n  and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=id::text));
 for v_item in select key,value from jsonb_each(p_question_scores) loop
  select id,points,question_type into v_question from public.academic_assessment_questions
   where id=v_item.key::uuid and assessment_id=v_attempt.assessment_id and published=true\n    and (jsonb_array_length(coalesce(v_attempt.question_order,'[]'::jsonb))=0 or exists(select 1 from jsonb_array_elements_text(v_attempt.question_order) x where x.value=id::text));
  if not found or v_question.question_type not in ('essay','code','hotspot','image_based','audio_based','video_based') then raise exception 'A submitted score references an invalid manual question';end if;
  if jsonb_typeof(v_item.value)<>'number' then raise exception 'Every score must be numeric';end if;
  if (v_item.value#>>'{}')::numeric<0 or (v_item.value#>>'{}')::numeric>v_question.points then raise exception 'A manual score is outside its permitted range';end if;
  v_manual_score:=v_manual_score+(v_item.value#>>'{}')::numeric;v_count:=v_count+1;
 end loop;
 if v_count<>v_expected then raise exception 'Grade every manual question before finalising this result';end if;
 v_final:=coalesce(v_attempt.score,0)+v_manual_score;
 update public.academic_assessment_attempts set score=v_final,grading_status='graded',graded_by=v_user,graded_at=now(),grader_feedback=nullif(btrim(p_feedback),'')
 where id=p_attempt_id;
 return jsonb_build_object('status','graded','score',v_final,'max_score',v_attempt.max_score,
  'percentage',case when coalesce(v_attempt.max_score,0)>0 then round(v_final/v_attempt.max_score*100,2) else 0 end,'graded_at',now());
end;$$;

revoke all on function public.start_academic_assessment(uuid) from public,anon;
grant execute on function public.start_academic_assessment(uuid) to authenticated;
revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
revoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;
grant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;
 and (q.correct_answer#>>'{}') ~ '^-?[0-9]+(\.[0-9]+)?
  end if;
 end loop;
 v_grading_status:=case when v_manual then 'pending_review' else 'auto_graded' end;
 update public.academic_assessment_attempts set answers=v_clean,score=v_score,max_score=v_max,status=v_final_status,
  submitted_at=now(),grading_status=v_grading_status,proctoring_status=case when proctoring_status='not_required' then 'not_required' else 'completed' end
 where id=p_attempt_id;
 return jsonb_build_object('status',v_final_status,'grading_status',v_grading_status,'score',v_score,'max_score',v_max,
  'percentage',case when not v_manual and v_max>0 then round(v_score/v_max*100,2) else null end,
  'message',case when v_manual then 'Your responses have been submitted. Some questions require examiner grading.' else null end,'submitted_at',now());
end;$$;
create or replace function public.admin_grade_academic_assessment_attempt(p_attempt_id uuid,p_question_scores jsonb,p_feedback text default null)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_item record;v_question record;
 v_manual_score numeric(8,2):=0;v_manual_max numeric(8,2):=0;v_count integer:=0;v_expected integer:=0;v_final numeric(8,2);
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then raise exception 'Administrator access required';end if;
 if jsonb_typeof(p_question_scores)<>'object' then raise exception 'Question scores must be an object keyed by question ID';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status not in ('submitted','expired') or v_attempt.grading_status<>'pending_review' then raise exception 'This attempt is not awaiting manual grading';end if;
 select count(*),coalesce(sum(points),0) into v_expected,v_manual_max from public.academic_assessment_questions
 where assessment_id=v_attempt.assessment_id and published=true and question_type in ('essay','code','hotspot','image_based','audio_based','video_based');
 for v_item in select key,value from jsonb_each(p_question_scores) loop
  select id,points,question_type into v_question from public.academic_assessment_questions
   where id=v_item.key::uuid and assessment_id=v_attempt.assessment_id and published=true;
  if not found or v_question.question_type not in ('essay','code','hotspot','image_based','audio_based','video_based') then raise exception 'A submitted score references an invalid manual question';end if;
  if jsonb_typeof(v_item.value)<>'number' then raise exception 'Every score must be numeric';end if;
  if (v_item.value#>>'{}')::numeric<0 or (v_item.value#>>'{}')::numeric>v_question.points then raise exception 'A manual score is outside its permitted range';end if;
  v_manual_score:=v_manual_score+(v_item.value#>>'{}')::numeric;v_count:=v_count+1;
 end loop;
 if v_count<>v_expected then raise exception 'Grade every manual question before finalising this result';end if;
 v_final:=coalesce(v_attempt.score,0)+v_manual_score;
 update public.academic_assessment_attempts set score=v_final,grading_status='graded',graded_by=v_user,graded_at=now(),grader_feedback=nullif(btrim(p_feedback),'')
 where id=p_attempt_id;
 return jsonb_build_object('status','graded','score',v_final,'max_score',v_attempt.max_score,
  'percentage',case when coalesce(v_attempt.max_score,0)>0 then round(v_final/v_attempt.max_score*100,2) else 0 end,'graded_at',now());
end;$$;

revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
revoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;
grant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;

    and abs((v_answer#>>'{}')::numeric-(q.correct_answer#>>'{}')::numeric)<=coalesce(nullif(q.question_payload->>'tolerance','')::numeric,0) then
    v_score:=v_score+q.points;
   elsif q.question_type in ('fill_blank','short_text') and jsonb_typeof(v_answer)='string' and jsonb_typeof(q.correct_answer)='string'
    and (lower(btrim(v_answer#>>'{}'))=lower(btrim(q.correct_answer#>>'{}')) or
     exists(select 1 from jsonb_array_elements_text(coalesce(q.question_payload->'accepted_answers','[]'::jsonb)) a(value) where lower(btrim(a.value))=lower(btrim(v_answer#>>'{}')))) then
    v_score:=v_score+q.points;
   elsif v_answer=q.correct_answer then v_score:=v_score+q.points;end if;
  end if;
 end loop;
 v_grading_status:=case when v_manual then 'pending_review' else 'auto_graded' end;
 update public.academic_assessment_attempts set answers=v_clean,score=v_score,max_score=v_max,status=v_final_status,
  submitted_at=now(),grading_status=v_grading_status,proctoring_status=case when proctoring_status='not_required' then 'not_required' else 'completed' end
 where id=p_attempt_id;
 return jsonb_build_object('status',v_final_status,'grading_status',v_grading_status,'score',v_score,'max_score',v_max,
  'percentage',case when not v_manual and v_max>0 then round(v_score/v_max*100,2) else null end,
  'message',case when v_manual then 'Your responses have been submitted. Some questions require examiner grading.' else null end,'submitted_at',now());
end;$$;
create or replace function public.admin_grade_academic_assessment_attempt(p_attempt_id uuid,p_question_scores jsonb,p_feedback text default null)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $
declare
 v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_item record;v_question record;
 v_manual_score numeric(8,2):=0;v_manual_max numeric(8,2):=0;v_count integer:=0;v_expected integer:=0;v_final numeric(8,2);
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then raise exception 'Administrator access required';end if;
 if jsonb_typeof(p_question_scores)<>'object' then raise exception 'Question scores must be an object keyed by question ID';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id for update;
 if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status not in ('submitted','expired') or v_attempt.grading_status<>'pending_review' then raise exception 'This attempt is not awaiting manual grading';end if;
 select count(*),coalesce(sum(points),0) into v_expected,v_manual_max from public.academic_assessment_questions
 where assessment_id=v_attempt.assessment_id and published=true and question_type in ('essay','code','hotspot','image_based','audio_based','video_based');
 for v_item in select key,value from jsonb_each(p_question_scores) loop
  select id,points,question_type into v_question from public.academic_assessment_questions
   where id=v_item.key::uuid and assessment_id=v_attempt.assessment_id and published=true;
  if not found or v_question.question_type not in ('essay','code','hotspot','image_based','audio_based','video_based') then raise exception 'A submitted score references an invalid manual question';end if;
  if jsonb_typeof(v_item.value)<>'number' then raise exception 'Every score must be numeric';end if;
  if (v_item.value#>>'{}')::numeric<0 or (v_item.value#>>'{}')::numeric>v_question.points then raise exception 'A manual score is outside its permitted range';end if;
  v_manual_score:=v_manual_score+(v_item.value#>>'{}')::numeric;v_count:=v_count+1;
 end loop;
 if v_count<>v_expected then raise exception 'Grade every manual question before finalising this result';end if;
 v_final:=coalesce(v_attempt.score,0)+v_manual_score;
 update public.academic_assessment_attempts set score=v_final,grading_status='graded',graded_by=v_user,graded_at=now(),grader_feedback=nullif(btrim(p_feedback),'')
 where id=p_attempt_id;
 return jsonb_build_object('status','graded','score',v_final,'max_score',v_attempt.max_score,
  'percentage',case when coalesce(v_attempt.max_score,0)>0 then round(v_final/v_attempt.max_score*100,2) else 0 end,'graded_at',now());
end;$$;

revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
revoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;
grant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;
