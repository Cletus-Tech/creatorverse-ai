-- A student's academic identity must be re-verified whenever core enrolment
-- details or current-student status changes.
create or replace function public.guard_academic_student_profile_verification()
returns trigger language plpgsql set search_path=public,pg_temp as $$
declare is_admin boolean := false;
begin
 is_admin := coalesce(auth.role()='service_role',false) or exists(select 1 from public.profiles p where p.id=(select auth.uid()) and p.role in ('admin','super_admin'));
 if not is_admin then
  if tg_op='INSERT' then
   new.verification_status:='pending';new.verification_notes:=null;new.verified_by:=null;new.verified_at:=null;
  elsif row(new.institution_id,new.faculty_id,new.department_id,new.programme_id,new.programme_level_id,new.academic_term_id,new.matric_number,new.admission_number,new.academic_year,new.semester,new.student_status)
    is distinct from row(old.institution_id,old.faculty_id,old.department_id,old.programme_id,old.programme_level_id,old.academic_term_id,old.matric_number,old.admission_number,old.academic_year,old.semester,old.student_status) then
   new.verification_status:='pending';new.verification_notes:=null;new.verified_by:=null;new.verified_at:=null;
  else
   new.verification_status:=old.verification_status;new.verification_notes:=old.verification_notes;new.verified_by:=old.verified_by;new.verified_at:=old.verified_at;
  end if;
 end if;
 new.profile_completed:=new.institution_id is not null and new.faculty_id is not null and new.department_id is not null and new.programme_id is not null and new.programme_level_id is not null and new.academic_term_id is not null;
 return new;
end;
$$;

drop policy if exists academic_course_enrolments_insert_own on public.academic_course_enrolments;
create policy academic_course_enrolments_insert_own on public.academic_course_enrolments for insert to authenticated
with check(user_id=(select auth.uid()) and status='registered' and exists(
 select 1 from public.academic_student_profiles p join public.academic_courses c on c.institution_id=p.institution_id
 where p.user_id=(select auth.uid()) and p.verification_status='verified' and p.profile_completed=true and p.student_status='current'
 and p.academic_term_id=academic_course_enrolments.term_id
 and c.id=academic_course_enrolments.course_id and c.term_id=academic_course_enrolments.term_id
 and c.published=true and c.status='published'
 and (c.department_id is null or c.department_id=p.department_id)
 and (c.programme_id is null or c.programme_id=p.programme_id)
 and (c.programme_level_id is null or c.programme_level_id=p.programme_level_id)
));

drop policy if exists academic_timetable_events_student_read on public.academic_timetable_events;
create policy academic_timetable_events_student_read on public.academic_timetable_events for select to authenticated
using(published=true and exists(
 select 1 from public.academic_student_profiles p where p.user_id=(select auth.uid()) and p.verification_status='verified' and p.profile_completed=true and p.student_status='current'
 and p.institution_id=academic_timetable_events.institution_id
 and (academic_timetable_events.faculty_id is null or academic_timetable_events.faculty_id=p.faculty_id)
 and (academic_timetable_events.department_id is null or academic_timetable_events.department_id=p.department_id)
 and (academic_timetable_events.programme_id is null or academic_timetable_events.programme_id=p.programme_id)
 and (academic_timetable_events.programme_level_id is null or academic_timetable_events.programme_level_id=p.programme_level_id)
 and (academic_timetable_events.term_id is null or academic_timetable_events.term_id=p.academic_term_id)
 and (academic_timetable_events.course_id is null or exists(select 1 from public.academic_course_enrolments e where e.user_id=(select auth.uid()) and e.course_id=academic_timetable_events.course_id and e.term_id=academic_timetable_events.term_id and e.status='registered'))
));

drop policy if exists academic_aspirant_group_requests_insert on public.academic_aspirant_group_requests;
create policy academic_aspirant_group_requests_insert on public.academic_aspirant_group_requests for insert to authenticated
with check(user_id=(select auth.uid()) and status='pending' and exists(
 select 1 from public.academic_aspirant_groups g where g.id=group_id and g.published=true and g.verification_status='verified' and g.request_required=true
));
