create or replace function public.record_academic_assessment_proctoring_event(p_attempt_id uuid,p_event_type text,p_details jsonb default '{}'::jsonb)
returns jsonb language plpgsql security definer set search_path=pg_catalog,public,auth as $$
declare v_user uuid:=auth.uid();v_attempt public.academic_assessment_attempts%rowtype;v_assessment public.academic_assessments%rowtype;v_bad boolean:=false;v_focus integer;v_violations integer;v_flag boolean:=false;v_status text;
begin
 if v_user is null then raise exception 'Sign in to record examination monitoring';end if;
 if p_event_type not in ('camera_started','camera_stopped','camera_permission_denied','camera_error','face_present','face_missing','multiple_faces','face_looking_away','focus_lost','focus_returned','fullscreen_exited','fullscreen_restored') then raise exception 'Unsupported proctoring event';end if;
 select * into v_attempt from public.academic_assessment_attempts where id=p_attempt_id and user_id=v_user for update;if not found then raise exception 'Assessment attempt not found';end if;
 if v_attempt.status<>'in_progress' then return jsonb_build_object('status',v_attempt.status,'violation_count',v_attempt.proctoring_violation_count);end if;
 if now()>v_attempt.expires_at then perform public.submit_academic_assessment(p_attempt_id,'{}'::jsonb);return jsonb_build_object('status','expired');end if;
 select * into v_assessment from public.academic_assessments where id=v_attempt.assessment_id;
 v_bad:=p_event_type in ('camera_stopped','camera_permission_denied','camera_error','face_missing','multiple_faces','face_looking_away','focus_lost','fullscreen_exited');
 v_focus:=v_attempt.focus_loss_count+case when p_event_type='focus_lost' then 1 else 0 end;v_violations:=v_attempt.proctoring_violation_count+case when v_bad then 1 else 0 end;
 v_flag:=v_assessment.auto_submit_on_violation and ((v_focus>=v_assessment.max_focus_losses and v_assessment.max_focus_losses>0) or v_violations>=v_assessment.max_proctoring_violations);
 insert into public.academic_assessment_proctoring_events(attempt_id,assessment_id,user_id,event_type,details) values(p_attempt_id,v_attempt.assessment_id,v_user,p_event_type,coalesce(p_details,'{}'::jsonb));
 v_status:=case when v_flag then 'flagged' when v_bad then 'warning' when p_event_type in ('camera_started','focus_returned','fullscreen_restored') then 'active' else v_attempt.proctoring_status end;
 update public.academic_assessment_attempts set focus_loss_count=v_focus,proctoring_violation_count=v_violations,proctoring_status=v_status,status=case when v_flag then 'flagged' else status end,submitted_at=case when v_flag then now() else submitted_at end where id=p_attempt_id;
 return jsonb_build_object('status',case when v_flag then 'flagged' else 'in_progress' end,'proctoring_status',v_status,'focus_loss_count',v_focus,'violation_count',v_violations,'auto_flagged',v_flag);
end;
$$;
