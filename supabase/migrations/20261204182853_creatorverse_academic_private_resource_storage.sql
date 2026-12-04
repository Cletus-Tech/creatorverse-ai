insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('academic-resources','academic-resources',false,52428800,array[
'application/pdf','image/jpeg','image/png','image/webp','video/mp4','text/plain',
'application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation',
'application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document'
])
on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
create policy academic_resource_files_public_read on storage.objects for select to anon,authenticated using(
 bucket_id='academic-resources' and (
  exists(select 1 from public.academic_course_resources r join public.academic_courses c on c.id=r.course_id join public.academic_institutions i on i.id=c.institution_id where r.storage_path=storage.objects.name and r.published and c.published and c.status='published' and i.published and i.verification_status='verified')
  or exists(select 1 from public.academic_exam_resources r join public.academic_exam_topics t on t.id=r.topic_id join public.academic_exam_subjects s on s.id=t.subject_id join public.academic_exam_boards b on b.id=s.exam_board_id where r.storage_path=storage.objects.name and r.published and t.published and s.published and b.published)
  or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
 ));
create policy academic_resource_files_admin_insert on storage.objects for insert to authenticated with check(bucket_id='academic-resources' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_resource_files_admin_update on storage.objects for update to authenticated using(bucket_id='academic-resources' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))) with check(bucket_id='academic-resources' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
create policy academic_resource_files_admin_delete on storage.objects for delete to authenticated using(bucket_id='academic-resources' and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin')));
