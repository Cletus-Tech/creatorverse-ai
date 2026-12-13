-- Correct Academic class-group access scoping.
-- Private active members must be able to discover their own group.
-- Posts may only be created or moved into groups where the author is an active member,
-- unless the existing group-owner/admin policies grant the operation.

drop policy if exists academic_class_groups_read on public.academic_class_groups;
create policy academic_class_groups_read
on public.academic_class_groups
for select to authenticated
using (
 status='active'
 and (
  visibility='public'
  or creator_id=(select auth.uid())
  or exists (
   select 1 from public.academic_class_group_members m
   where m.group_id=academic_class_groups.id
     and m.user_id=(select auth.uid())
     and m.membership_status='active'
  )
 )
);

drop policy if exists academic_class_group_posts_insert on public.academic_class_group_posts;
create policy academic_class_group_posts_insert
on public.academic_class_group_posts
for insert to authenticated
with check (
 author_id=(select auth.uid())
 and exists (
  select 1 from public.academic_class_group_members m
  where m.group_id=academic_class_group_posts.group_id
    and m.user_id=(select auth.uid())
    and m.membership_status='active'
 )
);

drop policy if exists academic_class_group_posts_update on public.academic_class_group_posts;
create policy academic_class_group_posts_update
on public.academic_class_group_posts
for update to authenticated
using (
 author_id=(select auth.uid())
 or exists (
  select 1 from public.academic_class_groups g
  where g.id=academic_class_group_posts.group_id
    and g.creator_id=(select auth.uid())
 )
)
with check (
 (
  author_id=(select auth.uid())
  and exists (
   select 1 from public.academic_class_group_members m
   where m.group_id=academic_class_group_posts.group_id
     and m.user_id=(select auth.uid())
     and m.membership_status='active'
  )
 )
 or exists (
  select 1 from public.academic_class_groups g
  where g.id=academic_class_group_posts.group_id
    and g.creator_id=(select auth.uid())
 )
);
