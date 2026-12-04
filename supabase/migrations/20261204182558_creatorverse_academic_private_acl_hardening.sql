-- Remove broad default grants from private academic records and assessment RPCs.
revoke all on table public.academic_assessment_answer_keys from anon, public;
revoke all on table public.academic_assessment_attempts from anon, public;
revoke all on table public.academic_learning_progress from anon, public;
revoke all on table public.academic_study_tasks from anon, public;
revoke all on function public.start_academic_assessment(uuid) from anon, public;
revoke all on function public.submit_academic_assessment(uuid,jsonb) from anon, public;
grant select,insert,update,delete on table public.academic_assessment_answer_keys to authenticated;
grant select on table public.academic_assessment_attempts to authenticated;
grant select,insert,update,delete on table public.academic_learning_progress to authenticated;
grant select,insert,update,delete on table public.academic_study_tasks to authenticated;
grant execute on function public.start_academic_assessment(uuid) to authenticated;
grant execute on function public.submit_academic_assessment(uuid,jsonb) to authenticated;
