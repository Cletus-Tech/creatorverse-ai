drop policy if exists academic_resource_files_public_read on storage.objects;
create policy academic_resource_files_public_read on storage.objects for select to anon,authenticated using(
 bucket_id='academic-resources' and (
  exists(select 1 from public.academic_course_resources r join public.academic_courses c on c.id=r.course_id join public.academic_institutions i on i.id=c.institution_id where r.storage_path=storage.objects.name and r.published and c.published and c.status='published' and i.published and i.verification_status='verified')
  or exists(select 1 from public.academic_exam_resources r join public.academic_exam_topics t on t.id=r.topic_id join public.academic_exam_subjects s on s.id=t.subject_id join public.academic_exam_boards b on b.id=s.exam_board_id where r.storage_path=storage.objects.name and r.published and t.published and s.published and b.published)
  or exists(select 1 from public.academic_primary_resources r join public.academic_primary_topics t on t.id=r.topic_id join public.academic_primary_subjects s on s.id=t.subject_id join public.academic_primary_levels l on l.id=s.level_id where r.storage_path=storage.objects.name and r.published and t.published and s.published and l.published and l.verification_status='verified')
  or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
 ));
