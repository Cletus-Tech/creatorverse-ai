(function(){
'use strict';
var root=document.getElementById('monitorRoot'),stamp=document.getElementById('monitorRefresh'),db=null,refreshTimer=null,busy=false;
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
function time(v){var d=v?new Date(v):null;return d&&!isNaN(d.getTime())?d.toLocaleString():'—';}
function panel(title,subtitle){var p=el('section','aqb-panel');p.append(el('h2','',title),el('p','aqb-muted',subtitle));return p;}
async function load(){
 if(busy||!db)return;busy=true;
 try{
  var [attempts,events]=await Promise.all([
   db.from('academic_assessment_attempts').select('id,assessment_id,user_id,status,started_at,submitted_at,expires_at,proctoring_status,proctoring_violation_count,focus_loss_count,last_proctoring_event_at,grading_status,academic_assessments(title)').in('status',['in_progress','flagged']).order('started_at',{ascending:false}).limit(100),
   db.from('academic_assessment_proctoring_events').select('id,attempt_id,assessment_id,user_id,event_type,details,created_at,academic_assessments(title)').order('created_at',{ascending:false}).limit(100)
  ]);
  if(attempts.error)throw attempts.error;if(events.error)throw events.error;
  root.textContent='';
  var a=panel('Active and flagged attempts',(attempts.data||[]).length+' attempts · refreshes automatically every 7 seconds.');
  if(!(attempts.data||[]).length)a.appendChild(el('div','aqb-empty','No active or flagged attempts at this time.'));
  (attempts.data||[]).forEach(function(row){
   var title=row.academic_assessments&&row.academic_assessments.title||'Assessment';
   var card=el('article','aqb-row');card.style.cssText='padding:13px 0;border-bottom:1px solid #dce5df';
   card.append(el('h3','',title),el('span','aqb-tag',String(row.status).toUpperCase()+' · '+String(row.proctoring_status||'').toUpperCase()));
   card.append(el('p','aqb-muted','Candidate: '+row.user_id+' · Attempt: '+row.id));
   card.append(el('p','aqb-muted','Started: '+time(row.started_at)+' · Expires: '+time(row.expires_at)));
   card.append(el('p','aqb-muted','Proctoring violations: '+row.proctoring_violation_count+' · Focus losses: '+row.focus_loss_count+' · Last heartbeat/event: '+time(row.last_proctoring_event_at)+' · Grading: '+row.grading_status));
   if(row.status==='flagged')card.appendChild(el('p','aqb-feedback error','Automatically submitted and locked for administrator review.'));
   a.appendChild(card);
  });
  var e=panel('Latest proctoring events',(events.data||[]).length+' most recent events. No camera frames or images are available in this event log.');
  if(!(events.data||[]).length)e.appendChild(el('div','aqb-empty','No proctoring events have been recorded yet.'));
  (events.data||[]).forEach(function(row){
   var title=row.academic_assessments&&row.academic_assessments.title||'Assessment';
   var card=el('article','aqb-row');card.style.cssText='padding:11px 0;border-bottom:1px solid #dce5df';
   card.append(el('h3','',String(row.event_type).replace(/_/g,' ').toUpperCase()),el('p','aqb-muted',title+' · '+time(row.created_at)),el('p','aqb-muted','Candidate: '+row.user_id+' · Attempt: '+row.attempt_id));
   if(row.details&&Object.keys(row.details).length)card.appendChild(el('pre','aqb-help',JSON.stringify(row.details,null,2)));
   e.appendChild(card);
  });
  root.append(a,e);stamp.textContent='Last verified refresh: '+new Date().toLocaleTimeString()+' · '+(attempts.data||[]).length+' active/flagged';
 }catch(err){root.textContent='Monitoring data could not be verified: '+(err.message||'Unknown error');stamp.textContent='Refresh failed';}
 finally{busy=false;}
}
async function ready(){
 if(db)return;db=window.CV_SB;if(!db)return;
 try{var session=await db.auth.getUser();if(!session.data||!session.data.user){root.textContent='Sign in as an administrator.';return;}
  var role=await db.from('profiles').select('role').eq('id',session.data.user.id).maybeSingle();
  if(role.error)throw role.error;if(!['admin','super_admin'].includes(role.data&&role.data.role)){root.textContent='Access restricted to authorised administrators.';return;}
  await load();refreshTimer=setInterval(load,7000);
  document.addEventListener('visibilitychange',function(){if(document.hidden){if(refreshTimer)clearInterval(refreshTimer);refreshTimer=null;}else if(!refreshTimer){load();refreshTimer=setInterval(load,7000);}});
 }catch(e){root.textContent='Administrator monitoring could not be opened: '+(e.message||'Unknown error');}
}
document.addEventListener('cv-ready',ready);if(window.CV_SB)ready();
window.addEventListener('pagehide',function(){if(refreshTimer)clearInterval(refreshTimer);});
})();