-- Permit authorised Academic administrators to add a member or publish a moderated group post.
drop policy if exists academic_class_group_members_admin_insert on public.academic_class_group_members;
create policy academic_class_group_members_admin_insert
on public.academic_class_group_members
for insert to authenticated
with check (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_posts_admin_insert on public.academic_class_group_posts;
create policy academic_class_group_posts_admin_insert
on public.academic_class_group_posts
for insert to authenticated
with check (
 author_id=(select auth.uid())
 and exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
