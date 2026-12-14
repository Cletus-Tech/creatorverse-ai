-- CreatorVerse Universal CBT question bank foundation.
-- Additive only. Answer keys stay outside the student-readable question payload.
create schema if not exists academic_private;
revoke all on schema academic_private from public, anon, authenticated;
grant usage on schema academic_private to authenticated;

create table if not exists public.academic_question_bank_items (
 id uuid primary key default gen_random_uuid(),
 audience text not null default 'all' check (audience in ('prevarsity','university','all')),
 exam_board_id uuid references public.academic_exam_boards(id) on delete set null,
 subject_id uuid references public.academic_exam_subjects(id) on delete set null,
 topic_id uuid references public.academic_exam_topics(id) on delete set null,
 course_id uuid references public.academic_courses(id) on delete set null,
 source_name text, source_year text, external_reference text,
 prompt text not null,
 question_type text not null check (question_type in (
  'single_choice','multiple_choice','true_false','fill_blank','short_text','essay',
  'matching','ordering','numerical','passage','image_based','audio_based','video_based',
  'mathematical','code','hotspot'
 )),
 options jsonb not null default '[]'::jsonb check (jsonb_typeof(options)='array'),
 question_payload jsonb not null default '{}'::jsonb check (jsonb_typeof(question_payload)='object'),
 points numeric(8,2) not null default 1 check (points > 0),
 difficulty text not null default 'medium' check (difficulty in ('easy','medium','hard','advanced')),
 tags text[] not null default '{}',
 status text not null default 'draft' check (status in ('draft','approved','archived')),
 import_fingerprint text,
 created_by uuid not null references auth.users(id) on delete restrict,
 updated_by uuid references auth.users(id) on delete set null,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
create unique index if not exists academic_question_bank_fingerprint_uidx
 on public.academic_question_bank_items(import_fingerprint) where import_fingerprint is not null;
create index if not exists academic_question_bank_lookup_idx
 on public.academic_question_bank_items(status,audience,subject_id,course_id,created_at desc);

create table if not exists public.academic_question_bank_answer_keys (
 question_id uuid primary key references public.academic_question_bank_items(id) on delete cascade,
 correct_answer jsonb not null,
 explanation text,
 marking_rubric jsonb not null default '{}'::jsonb,
 updated_by uuid references auth.users(id) on delete set null,
 updated_at timestamptz not null default now()
);
alter table public.academic_question_bank_items enable row level security;
alter table public.academic_question_bank_answer_keys enable row level security;
drop policy if exists academic_question_bank_admin_all on public.academic_question_bank_items;
create policy academic_question_bank_admin_all on public.academic_question_bank_items
 for all to authenticated
 using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
 with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
drop policy if exists academic_question_bank_keys_admin_all on public.academic_question_bank_answer_keys;
create policy academic_question_bank_keys_admin_all on public.academic_question_bank_answer_keys
 for all to authenticated
 using (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')))
 with check (exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
grant select,insert,update,delete on public.academic_question_bank_items,public.academic_question_bank_answer_keys to authenticated;

alter table public.academic_assessment_answer_keys
 add column if not exists marking_rubric jsonb not null default '{}'::jsonb,
 add column if not exists accepted_answers jsonb not null default '[]'::jsonb,
 add column if not exists answer_tolerance numeric not null default 0 check(answer_tolerance>=0);
alter table public.academic_question_bank_answer_keys
 add column if not exists accepted_answers jsonb not null default '[]'::jsonb,
 add column if not exists answer_tolerance numeric not null default 0 check(answer_tolerance>=0);
alter table public.academic_assessment_questions
 add column if not exists question_payload jsonb not null default '{}'::jsonb;
alter table public.academic_assessment_questions
 add column if not exists source_question_id uuid references public.academic_question_bank_items(id) on delete set null;
alter table public.academic_assessment_questions drop constraint if exists academic_assessment_questions_question_type_check;
alter table public.academic_assessment_questions add constraint academic_assessment_questions_question_type_check
 check (question_type in (
  'single_choice','multiple_choice','true_false','fill_blank','short_text','essay',
  'matching','ordering','numerical','passage','image_based','audio_based','video_based',
  'mathematical','code','hotspot'
 ));

create or replace function academic_private.admin_import_academic_question_bank(p_items jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid(); item jsonb; v_id uuid; v_fingerprint text;
 v_inserted integer:=0; v_duplicates integer:=0; v_ids jsonb:='[]'::jsonb;
 v_type text; v_prompt text; v_answer jsonb; v_options jsonb; v_payload jsonb;v_accepted jsonb;v_tolerance numeric;
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then
  raise exception 'Administrator access required';
 end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Upload must contain at least one question row'; end if;
 if jsonb_array_length(p_items)>250 then raise exception 'Import batches are limited to 250 questions'; end if;
 for item in select value from jsonb_array_elements(p_items) loop
  if jsonb_typeof(item)<>'object' then raise exception 'Every CSV row must map to a question object'; end if;
  v_prompt:=nullif(btrim(item->>'prompt'),'');
  v_type:=coalesce(nullif(item->>'question_type',''),'single_choice');
  if v_prompt is null then raise exception 'Every question needs a prompt'; end if;
  if v_type not in ('single_choice','multiple_choice','true_false','fill_blank','short_text','essay','matching','ordering','numerical','passage','image_based','audio_based','video_based','mathematical','code','hotspot') then
   raise exception 'Unsupported question type: %',v_type;
  end if;
  v_options:=coalesce(item->'options','[]'::jsonb);
  v_payload:=coalesce(item->'question_payload','{}'::jsonb);
  v_accepted:=coalesce(item->'accepted_answers','[]'::jsonb);v_tolerance:=coalesce(nullif(item->>'answer_tolerance','')::numeric,0);
  if jsonb_typeof(v_options)<>'array' or jsonb_typeof(v_payload)<>'object' or jsonb_typeof(v_accepted)<>'array' or v_tolerance<0 then raise exception 'Question options or payload have an invalid format'; end if;
  if jsonb_array_length(v_options)>30 then raise exception 'A question may contain at most 30 options'; end if;
  v_answer:=item->'correct_answer';
  if v_answer is null or v_answer='null'::jsonb then raise exception 'Every imported question needs an answer key or grading key'; end if;
  if v_type in ('single_choice','true_false') and (
   jsonb_typeof(v_answer)<>'string' or not exists(select 1 from jsonb_array_elements(v_options) o where o->>'id'=v_answer#>>'{}')
  ) then raise exception 'Single-choice and true/false answer keys must match an option ID'; end if;
  if v_type='multiple_choice' and (
   jsonb_typeof(v_answer)<>'array' or jsonb_array_length(v_answer)=0 or exists(
    select 1 from jsonb_array_elements_text(v_answer) a(value)
    where not exists(select 1 from jsonb_array_elements(v_options) o where o->>'id'=a.value)
   )
  ) then raise exception 'Multiple-choice answer keys must contain valid option IDs'; end if;
  if v_type='passage' and jsonb_array_length(v_options)>0 and (
   jsonb_typeof(v_answer)<>'string' or not exists(select 1 from jsonb_array_elements(v_options) o where o->>'id'=v_answer#>>'{}')
  ) then raise exception 'Passage-based choice answers must match an option ID'; end if;
  if v_type='matching' and (jsonb_typeof(v_answer)<>'object' or coalesce(jsonb_typeof(v_payload->'match_pairs'),'')<>'array' or coalesce(jsonb_typeof(v_payload->'match_options'),'')<>'array') then
   raise exception 'Matching questions need matching pairs, matching options and an object answer key';
  end if;
  if v_type='ordering' and (jsonb_typeof(v_answer)<>'array' or coalesce(jsonb_typeof(v_payload->'order_items'),'')<>'array' or jsonb_array_length(coalesce(v_payload->'order_items','[]'::jsonb))<2 or jsonb_array_length(v_answer)<>jsonb_array_length(v_payload->'order_items')) then
   raise exception 'Ordering questions need at least two items and a complete ordered answer key';
  end if;
  if v_type='numerical' then
   if jsonb_typeof(v_answer)<>'string' then raise exception 'Numerical answer keys must be numeric strings'; end if;
   begin perform (v_answer#>>'{}')::numeric;
   exception when invalid_text_representation then raise exception 'Numerical answer keys must be numeric strings'; end;
  end if;
  if v_type='hotspot' and jsonb_typeof(v_answer)='object' then
   if coalesce(jsonb_typeof(v_answer->'x'),'')<>'number' or coalesce(jsonb_typeof(v_answer->'y'),'')<>'number'
    or (v_answer->>'x')::numeric<0 or (v_answer->>'x')::numeric>100
    or (v_answer->>'y')::numeric<0 or (v_answer->>'y')::numeric>100 then
    raise exception 'Hotspot target coordinates must be numeric percentages between 0 and 100';
   end if;
   if v_tolerance=0 then v_tolerance:=5; end if;
  end if;
  if coalesce(nullif(item->>'audience',''),'all') not in ('prevarsity','university','all') then raise exception 'Unsupported question audience'; end if;
  if coalesce(nullif(item->>'difficulty',''),'medium') not in ('easy','medium','hard','advanced') then raise exception 'Unsupported difficulty'; end if;
  if coalesce(nullif(item->>'points','')::numeric,1)<=0 then raise exception 'Question points must be greater than zero'; end if;
  v_fingerprint:=md5(lower(regexp_replace(v_prompt,'\s+',' ','g'))||'|'||v_type||'|'||coalesce(item->>'subject_id','')||'|'||coalesce(item->>'course_id',''));
  if exists(select 1 from public.academic_question_bank_items q where q.import_fingerprint=v_fingerprint) then
   v_duplicates:=v_duplicates+1; continue;
  end if;
  insert into public.academic_question_bank_items(
   audience,exam_board_id,subject_id,topic_id,course_id,source_name,source_year,external_reference,
   prompt,question_type,options,question_payload,points,difficulty,tags,status,import_fingerprint,created_by,updated_by
  ) values(
   coalesce(nullif(item->>'audience',''),'all'),nullif(item->>'exam_board_id','')::uuid,
   nullif(item->>'subject_id','')::uuid,nullif(item->>'topic_id','')::uuid,nullif(item->>'course_id','')::uuid,
   nullif(item->>'source_name',''),nullif(item->>'source_year',''),nullif(item->>'external_reference',''),
   v_prompt,v_type,v_options,v_payload,coalesce(nullif(item->>'points','')::numeric,1),
   coalesce(nullif(item->>'difficulty',''),'medium'),
   coalesce(array(select jsonb_array_elements_text(coalesce(item->'tags','[]'::jsonb))),'{}'),
   'draft',v_fingerprint,v_user,v_user
  ) returning id into v_id;
  insert into public.academic_question_bank_answer_keys(question_id,correct_answer,explanation,marking_rubric,accepted_answers,answer_tolerance,updated_by)
  values(v_id,v_answer,nullif(item->>'explanation',''),coalesce(item->'marking_rubric','{}'::jsonb),v_accepted,v_tolerance,v_user);
  v_inserted:=v_inserted+1; v_ids:=v_ids||jsonb_build_array(v_id);
 end loop;
 return jsonb_build_object('inserted',v_inserted,'duplicates_skipped',v_duplicates,'question_ids',v_ids);
end;
$$;

create or replace function academic_private.admin_attach_question_bank_items(p_assessment_id uuid,p_question_ids uuid[])
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid(); v_assessment public.academic_assessments%rowtype;
 q record; v_new uuid; v_count integer:=0;
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then
  raise exception 'Administrator access required';
 end if;
 if coalesce(array_length(p_question_ids,1),0)=0 or array_length(p_question_ids,1)>250 then raise exception 'Select between 1 and 250 questions'; end if;
 select * into v_assessment from public.academic_assessments where id=p_assessment_id for update;
 if not found then raise exception 'Assessment not found'; end if;
 if v_assessment.published then raise exception 'Unpublish the assessment before changing its question set'; end if;
 for q in
  select b.*,k.correct_answer,k.explanation,k.marking_rubric,k.accepted_answers,k.answer_tolerance
  from public.academic_question_bank_items b
  join public.academic_question_bank_answer_keys k on k.question_id=b.id
  where b.id=any(p_question_ids) and b.status='approved'
   and (b.audience='all' or v_assessment.audience='all' or b.audience=v_assessment.audience)
   and (b.exam_board_id is null or b.exam_board_id is not distinct from v_assessment.exam_board_id)
   and (b.subject_id is null or b.subject_id is not distinct from v_assessment.subject_id)
   and (b.topic_id is null or b.topic_id is not distinct from v_assessment.topic_id)
   and (b.course_id is null or b.course_id is not distinct from v_assessment.course_id)
 loop
  if exists(select 1 from public.academic_assessment_questions aq where aq.assessment_id=p_assessment_id and aq.source_question_id=q.id) then continue; end if;
  insert into public.academic_assessment_questions(
   assessment_id,prompt,question_type,options,question_payload,source_question_id,points,sort_order,published
  ) values(
   p_assessment_id,q.prompt,q.question_type,q.options,
   q.question_payload,
   q.id,q.points,coalesce((select max(sort_order)+1 from public.academic_assessment_questions where assessment_id=p_assessment_id),0),false
  ) returning id into v_new;
  insert into public.academic_assessment_answer_keys(question_id,correct_answer,explanation,marking_rubric,accepted_answers,answer_tolerance,updated_by,updated_at)
   values(v_new,q.correct_answer,q.explanation,q.marking_rubric,q.accepted_answers,q.answer_tolerance,v_user,now());
  v_count:=v_count+1;
 end loop;
 return jsonb_build_object('attached',v_count,'requested',array_length(p_question_ids,1),
  'message','Questions attached as unpublished assessment items. Review and publish them from the assessment manager.');
end;
$$;

create or replace function public.admin_import_academic_question_bank(p_items jsonb)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_import_academic_question_bank(p_items);
$$;
create or replace function public.admin_attach_question_bank_items(p_assessment_id uuid,p_question_ids uuid[])
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_attach_question_bank_items(p_assessment_id,p_question_ids);
$$;
revoke all on function academic_private.admin_import_academic_question_bank(jsonb) from public,anon;
revoke all on function academic_private.admin_attach_question_bank_items(uuid,uuid[]) from public,anon;
grant execute on function academic_private.admin_import_academic_question_bank(jsonb) to authenticated;
grant execute on function academic_private.admin_attach_question_bank_items(uuid,uuid[]) to authenticated;
revoke all on function public.admin_import_academic_question_bank(jsonb) from public,anon;
revoke all on function public.admin_attach_question_bank_items(uuid,uuid[]) from public,anon;
grant execute on function public.admin_import_academic_question_bank(jsonb) to authenticated;
grant execute on function public.admin_attach_question_bank_items(uuid,uuid[]) to authenticated;
) then
   raise exception 'Numerical answer keys must be numeric strings';
  end if;
  if v_payload ? 'tolerance' and (v_payload->>'tolerance') !~ '^[0-9]+([.][0-9]+)?
  if coalesce(nullif(item->>'audience',''),'all') not in ('prevarsity','university','all') then raise exception 'Unsupported question audience'; end if;
  if coalesce(nullif(item->>'difficulty',''),'medium') not in ('easy','medium','hard','advanced') then raise exception 'Unsupported difficulty'; end if;
  if coalesce(nullif(item->>'points','')::numeric,1)<=0 then raise exception 'Question points must be greater than zero'; end if;
  v_fingerprint:=md5(lower(regexp_replace(v_prompt,'\s+',' ','g'))||'|'||v_type||'|'||coalesce(item->>'subject_id','')||'|'||coalesce(item->>'course_id',''));
  if exists(select 1 from public.academic_question_bank_items q where q.import_fingerprint=v_fingerprint) then
   v_duplicates:=v_duplicates+1; continue;
  end if;
  insert into public.academic_question_bank_items(
   audience,exam_board_id,subject_id,topic_id,course_id,source_name,source_year,external_reference,
   prompt,question_type,options,question_payload,points,difficulty,tags,status,import_fingerprint,created_by,updated_by
  ) values(
   coalesce(nullif(item->>'audience',''),'all'),nullif(item->>'exam_board_id','')::uuid,
   nullif(item->>'subject_id','')::uuid,nullif(item->>'topic_id','')::uuid,nullif(item->>'course_id','')::uuid,
   nullif(item->>'source_name',''),nullif(item->>'source_year',''),nullif(item->>'external_reference',''),
   v_prompt,v_type,v_options,v_payload,coalesce(nullif(item->>'points','')::numeric,1),
   coalesce(nullif(item->>'difficulty',''),'medium'),
   coalesce(array(select jsonb_array_elements_text(coalesce(item->'tags','[]'::jsonb))),'{}'),
   'draft',v_fingerprint,v_user,v_user
  ) returning id into v_id;
  insert into public.academic_question_bank_answer_keys(question_id,correct_answer,explanation,marking_rubric,updated_by)
  values(v_id,v_answer,nullif(item->>'explanation',''),coalesce(item->'marking_rubric','{}'::jsonb),v_user);
  v_inserted:=v_inserted+1; v_ids:=v_ids||jsonb_build_array(v_id);
 end loop;
 return jsonb_build_object('inserted',v_inserted,'duplicates_skipped',v_duplicates,'question_ids',v_ids);
end;
$$;

create or replace function academic_private.admin_attach_question_bank_items(p_assessment_id uuid,p_question_ids uuid[])
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid(); v_assessment public.academic_assessments%rowtype;
 q record; v_new uuid; v_count integer:=0;
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then
  raise exception 'Administrator access required';
 end if;
 if coalesce(array_length(p_question_ids,1),0)=0 or array_length(p_question_ids,1)>250 then raise exception 'Select between 1 and 250 questions'; end if;
 select * into v_assessment from public.academic_assessments where id=p_assessment_id for update;
 if not found then raise exception 'Assessment not found'; end if;
 if v_assessment.published then raise exception 'Unpublish the assessment before changing its question set'; end if;
 for q in
  select b.*,k.correct_answer,k.explanation,k.marking_rubric
  from public.academic_question_bank_items b
  join public.academic_question_bank_answer_keys k on k.question_id=b.id
  where b.id=any(p_question_ids) and b.status='approved'
   and (b.audience='all' or v_assessment.audience='all' or b.audience=v_assessment.audience)
   and (b.exam_board_id is null or b.exam_board_id is not distinct from v_assessment.exam_board_id)
   and (b.subject_id is null or b.subject_id is not distinct from v_assessment.subject_id)
   and (b.topic_id is null or b.topic_id is not distinct from v_assessment.topic_id)
   and (b.course_id is null or b.course_id is not distinct from v_assessment.course_id)
 loop
  if exists(select 1 from public.academic_assessment_questions aq where aq.assessment_id=p_assessment_id and aq.source_question_id=q.id) then continue; end if;
  insert into public.academic_assessment_questions(
   assessment_id,prompt,question_type,options,question_payload,source_question_id,points,sort_order,published
  ) values(
   p_assessment_id,q.prompt,q.question_type,q.options,
   q.question_payload,
   q.id,q.points,coalesce((select max(sort_order)+1 from public.academic_assessment_questions where assessment_id=p_assessment_id),0),false
  ) returning id into v_new;
  insert into public.academic_assessment_answer_keys(question_id,correct_answer,explanation,marking_rubric,updated_by,updated_at)
   values(v_new,q.correct_answer,q.explanation,q.marking_rubric,v_user,now());
  v_count:=v_count+1;
 end loop;
 return jsonb_build_object('attached',v_count,'requested',array_length(p_question_ids,1),
  'message','Questions attached as unpublished assessment items. Review and publish them from the assessment manager.');
end;
$$;

create or replace function public.admin_import_academic_question_bank(p_items jsonb)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_import_academic_question_bank(p_items);
$$;
create or replace function public.admin_attach_question_bank_items(p_assessment_id uuid,p_question_ids uuid[])
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_attach_question_bank_items(p_assessment_id,p_question_ids);
$$;
revoke all on function academic_private.admin_import_academic_question_bank(jsonb) from public,anon;
revoke all on function academic_private.admin_attach_question_bank_items(uuid,uuid[]) from public,anon;
grant execute on function academic_private.admin_import_academic_question_bank(jsonb) to authenticated;
grant execute on function academic_private.admin_attach_question_bank_items(uuid,uuid[]) to authenticated;
revoke all on function public.admin_import_academic_question_bank(jsonb) from public,anon;
revoke all on function public.admin_attach_question_bank_items(uuid,uuid[]) from public,anon;
grant execute on function public.admin_import_academic_question_bank(jsonb) to authenticated;
grant execute on function public.admin_attach_question_bank_items(uuid,uuid[]) to authenticated;
 then raise exception 'Numerical tolerance must be zero or a positive number'; end if;
  if (v_type in ('essay','code','image_based','audio_based','video_based') or (v_type='hotspot' and jsonb_typeof(v_answer)<>'object') or (v_type='passage' and jsonb_array_length(v_options)=0)) and coalesce(item->'marking_rubric','{}'::jsonb)='{}'::jsonb then
   raise exception 'Subjective and media questions require a marking rubric';
  end if;
  if coalesce(nullif(item->>'audience',''),'all') not in ('prevarsity','university','all') then raise exception 'Unsupported question audience'; end if;
  if coalesce(nullif(item->>'difficulty',''),'medium') not in ('easy','medium','hard','advanced') then raise exception 'Unsupported difficulty'; end if;
  if coalesce(nullif(item->>'points','')::numeric,1)<=0 then raise exception 'Question points must be greater than zero'; end if;
  v_fingerprint:=md5(lower(regexp_replace(v_prompt,'\s+',' ','g'))||'|'||v_type||'|'||coalesce(item->>'subject_id','')||'|'||coalesce(item->>'course_id',''));
  if exists(select 1 from public.academic_question_bank_items q where q.import_fingerprint=v_fingerprint) then
   v_duplicates:=v_duplicates+1; continue;
  end if;
  insert into public.academic_question_bank_items(
   audience,exam_board_id,subject_id,topic_id,course_id,source_name,source_year,external_reference,
   prompt,question_type,options,question_payload,points,difficulty,tags,status,import_fingerprint,created_by,updated_by
  ) values(
   coalesce(nullif(item->>'audience',''),'all'),nullif(item->>'exam_board_id','')::uuid,
   nullif(item->>'subject_id','')::uuid,nullif(item->>'topic_id','')::uuid,nullif(item->>'course_id','')::uuid,
   nullif(item->>'source_name',''),nullif(item->>'source_year',''),nullif(item->>'external_reference',''),
   v_prompt,v_type,v_options,v_payload,coalesce(nullif(item->>'points','')::numeric,1),
   coalesce(nullif(item->>'difficulty',''),'medium'),
   coalesce(array(select jsonb_array_elements_text(coalesce(item->'tags','[]'::jsonb))),'{}'),
   'draft',v_fingerprint,v_user,v_user
  ) returning id into v_id;
  insert into public.academic_question_bank_answer_keys(question_id,correct_answer,explanation,marking_rubric,updated_by)
  values(v_id,v_answer,nullif(item->>'explanation',''),coalesce(item->'marking_rubric','{}'::jsonb),v_user);
  v_inserted:=v_inserted+1; v_ids:=v_ids||jsonb_build_array(v_id);
 end loop;
 return jsonb_build_object('inserted',v_inserted,'duplicates_skipped',v_duplicates,'question_ids',v_ids);
end;
$$;

create or replace function academic_private.admin_attach_question_bank_items(p_assessment_id uuid,p_question_ids uuid[])
returns jsonb language plpgsql security definer set search_path=pg_catalog as $$
declare
 v_user uuid:=auth.uid(); v_assessment public.academic_assessments%rowtype;
 q record; v_new uuid; v_count integer:=0;
begin
 if v_user is null or not exists(select 1 from public.profiles p where p.id=v_user and p.role in ('admin','super_admin')) then
  raise exception 'Administrator access required';
 end if;
 if coalesce(array_length(p_question_ids,1),0)=0 or array_length(p_question_ids,1)>250 then raise exception 'Select between 1 and 250 questions'; end if;
 select * into v_assessment from public.academic_assessments where id=p_assessment_id for update;
 if not found then raise exception 'Assessment not found'; end if;
 if v_assessment.published then raise exception 'Unpublish the assessment before changing its question set'; end if;
 for q in
  select b.*,k.correct_answer,k.explanation,k.marking_rubric
  from public.academic_question_bank_items b
  join public.academic_question_bank_answer_keys k on k.question_id=b.id
  where b.id=any(p_question_ids) and b.status='approved'
   and (b.audience='all' or v_assessment.audience='all' or b.audience=v_assessment.audience)
   and (b.exam_board_id is null or b.exam_board_id is not distinct from v_assessment.exam_board_id)
   and (b.subject_id is null or b.subject_id is not distinct from v_assessment.subject_id)
   and (b.topic_id is null or b.topic_id is not distinct from v_assessment.topic_id)
   and (b.course_id is null or b.course_id is not distinct from v_assessment.course_id)
 loop
  if exists(select 1 from public.academic_assessment_questions aq where aq.assessment_id=p_assessment_id and aq.source_question_id=q.id) then continue; end if;
  insert into public.academic_assessment_questions(
   assessment_id,prompt,question_type,options,question_payload,source_question_id,points,sort_order,published
  ) values(
   p_assessment_id,q.prompt,q.question_type,q.options,
   q.question_payload,
   q.id,q.points,coalesce((select max(sort_order)+1 from public.academic_assessment_questions where assessment_id=p_assessment_id),0),false
  ) returning id into v_new;
  insert into public.academic_assessment_answer_keys(question_id,correct_answer,explanation,marking_rubric,updated_by,updated_at)
   values(v_new,q.correct_answer,q.explanation,q.marking_rubric,v_user,now());
  v_count:=v_count+1;
 end loop;
 return jsonb_build_object('attached',v_count,'requested',array_length(p_question_ids,1),
  'message','Questions attached as unpublished assessment items. Review and publish them from the assessment manager.');
end;
$$;

create or replace function public.admin_import_academic_question_bank(p_items jsonb)
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_import_academic_question_bank(p_items);
$$;
create or replace function public.admin_attach_question_bank_items(p_assessment_id uuid,p_question_ids uuid[])
returns jsonb language sql security invoker set search_path=pg_catalog as $$
 select academic_private.admin_attach_question_bank_items(p_assessment_id,p_question_ids);
$$;
revoke all on function academic_private.admin_import_academic_question_bank(jsonb) from public,anon;
revoke all on function academic_private.admin_attach_question_bank_items(uuid,uuid[]) from public,anon;
grant execute on function academic_private.admin_import_academic_question_bank(jsonb) to authenticated;
grant execute on function academic_private.admin_attach_question_bank_items(uuid,uuid[]) to authenticated;
revoke all on function public.admin_import_academic_question_bank(jsonb) from public,anon;
revoke all on function public.admin_attach_question_bank_items(uuid,uuid[]) from public,anon;
grant execute on function public.admin_import_academic_question_bank(jsonb) to authenticated;
grant execute on function public.admin_attach_question_bank_items(uuid,uuid[]) to authenticated;
