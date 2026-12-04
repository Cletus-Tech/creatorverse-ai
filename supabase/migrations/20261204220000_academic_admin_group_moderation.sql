-- Academic admin moderation controls.
-- This migration deliberately excludes private semester records.
drop policy if exists academic_class_groups_admin_read on public.academic_class_groups;
create policy academic_class_groups_admin_read on public.academic_class_groups for select to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_members_admin_read on public.academic_class_group_members;
create policy academic_class_group_members_admin_read on public.academic_class_group_members for select to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_members_admin_delete on public.academic_class_group_members;
create policy academic_class_group_members_admin_delete on public.academic_class_group_members for delete to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_posts_admin_read on public.academic_class_group_posts;
create policy academic_class_group_posts_admin_read on public.academic_class_group_posts for select to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_posts_admin_update on public.academic_class_group_posts;
create policy academic_class_group_posts_admin_update on public.academic_class_group_posts for update to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
) with check (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);
drop policy if exists academic_class_group_posts_admin_delete on public.academic_class_group_posts;
create policy academic_class_group_posts_admin_delete on public.academic_class_group_posts for delete to authenticated using (
 exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'))
);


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
