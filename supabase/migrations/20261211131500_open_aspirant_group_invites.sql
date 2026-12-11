-- Allow signed-in users to open group links directly only when an admin
-- explicitly disables the request/approval requirement for that group.
create policy academic_aspirant_group_invites_open_group_read
on public.academic_aspirant_group_invites
for select to authenticated
using (
 exists(
  select 1 from public.academic_aspirant_groups g
  where g.id=academic_aspirant_group_invites.group_id
    and g.published=true
    and g.verification_status='verified'
    and g.request_required=false
 )
);
