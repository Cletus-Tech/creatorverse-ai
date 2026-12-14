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
end;$;

revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;\nrevoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;\ngrant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;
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
end;$;

revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;\nrevoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;\ngrant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;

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
end;$;

revoke all on function public.get_academic_assessment_questions(uuid) from public,anon;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from public,anon;
grant execute on function public.get_academic_assessment_questions(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;\nrevoke all on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) from public,anon;\ngrant execute on function public.admin_grade_academic_assessment_attempt(uuid,jsonb,text) to authenticated;
