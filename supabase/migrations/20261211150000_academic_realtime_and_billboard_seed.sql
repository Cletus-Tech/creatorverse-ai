do $$
declare t text;
begin
 foreach t in array array[
  'academic_institutions','academic_faculties','academic_departments','academic_programmes','academic_programme_levels','academic_terms',
  'academic_courses','academic_course_resources','academic_exam_boards','academic_exam_subjects','academic_exam_topics','academic_exam_resources',
  'academic_news','academic_assessments','academic_assessment_attempts','academic_assessment_proctoring_events','academic_timetable_events',
  'academic_aspirant_groups','academic_class_groups'
 ] loop
  if not exists(select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
   execute format('alter publication supabase_realtime add table public.%I',t);
  end if;
 end loop;
end $$;

insert into public.billboard_items
(title,message,media_type,button_label,button_url,is_published,target_audience,dashboard_enabled,dashboard_pages,display_order,duration_seconds,background_color,accent_color,button_color,theme_key,kicker_text,overlay_enabled)
select 'Academic update board','Admission news, examination alerts, verified university information and featured learning opportunities will appear here.','text','Explore exam preparation','academic-secondary.html',true,'whole_platform',true,array['academic']::text[],0,10,'#046A38','#FFC72C','#FFC72C','emerald','ACADEMIC UPDATES',false
where not exists(select 1 from public.billboard_items where title='Academic update board' and dashboard_pages @> array['academic']::text[]);
