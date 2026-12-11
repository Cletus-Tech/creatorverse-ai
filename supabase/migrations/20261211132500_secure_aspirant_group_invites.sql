drop policy if exists academic_aspirant_group_invites_approved_request_read on public.academic_aspirant_group_invites;
create policy academic_aspirant_group_invites_approved_request_read
on public.academic_aspirant_group_invites for select to authenticated
using (
 exists (
  select 1 from public.academic_aspirant_group_requests r
  join public.academic_aspirant_groups g on g.id=r.group_id
  where r.group_id=academic_aspirant_group_invites.group_id
   and r.user_id=(select auth.uid())
   and r.status='approved'
   and g.published=true
   and g.verification_status='verified'
 )
);
