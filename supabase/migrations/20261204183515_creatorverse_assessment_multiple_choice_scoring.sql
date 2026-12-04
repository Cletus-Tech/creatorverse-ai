create or replace function public.submit_academic_assessment(p_attempt_id uuid,p_answers jsonb)
returns jsonb language plpgsql security definer
set search_path to pg_catalog,public,auth
as $$
declare
 v_user uuid:=auth.uid();
 v_attempt public.academic_assessment_attempts%rowtype;
 q record;
 v_answer jsonb;
 v_clean jsonb:='{}'::jsonb;
 v_score numeric(8,2):=0;
 v_max numeric(8,2):=0;
 v_answer_set text[];
 v_correct_set text[];
begin
 if v_user is null then raise exception 'Sign in to submit this assessment'; end if;
 if jsonb_typeof(coalesce(p_answers,'{}'::jsonb))<>'object' then raise exception 'Answers must be an object'; end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;
 if not found then raise exception 'Assessment attempt not found'; end if;
 if v_attempt.status<>'in_progress' then raise exception 'This attempt has already been submitted or expired'; end if;
 if now()>v_attempt.expires_at then
  update public.academic_assessment_attempts set status='expired',submitted_at=now(),answers='{}'::jsonb where id=p_attempt_id;
  return jsonb_build_object('status','expired','score',0,'max_score',0,'message','Time expired before submission');
 end if;
 for q in select aq.id,aq.points,aq.question_type,ak.correct_answer from public.academic_assessment_questions aq join public.academic_assessment_answer_keys ak on ak.question_id=aq.id where aq.assessment_id=v_attempt.assessment_id and aq.published=true order by aq.sort_order loop
  v_max:=v_max+q.points;v_answer:=p_answers->q.id::text;
  if v_answer is not null then
   v_clean:=v_clean||jsonb_build_object(q.id::text,v_answer);
   if q.question_type='multiple_choice' and jsonb_typeof(v_answer)='array' and jsonb_typeof(q.correct_answer)='array' then
    select coalesce(array_agg(v order by v),array[]::text[]) into v_answer_set from jsonb_array_elements_text(v_answer) as a(v);
    select coalesce(array_agg(v order by v),array[]::text[]) into v_correct_set from jsonb_array_elements_text(q.correct_answer) as c(v);
    if v_answer_set=v_correct_set then v_score:=v_score+q.points;end if;
   elsif q.question_type<>'multiple_choice' and v_answer=q.correct_answer then v_score:=v_score+q.points;
   end if;
  end if;
 end loop;
 update public.academic_assessment_attempts set answers=v_clean,score=v_score,max_score=v_max,status='submitted',submitted_at=now() where id=p_attempt_id;
 return jsonb_build_object('status','submitted','score',v_score,'max_score',v_max,'percentage',case when v_max>0 then round(v_score/v_max*100,2) else 0 end,'submitted_at',now());
end;$$;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from anon,public;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
