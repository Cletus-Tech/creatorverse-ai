(function(){
'use strict';
var host=document.getElementById('assessmentState'),db=null,user=null,timerNode=null,assessmentId=new URLSearchParams(location.search).get('id'),attempt=null,assessment=null,questions=[],timer=null,submitted=false,started=false,away=false,saveTimers={},saveStatus=null;
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
function showError(t){host.textContent='';host.appendChild(el('div','assess-error',t));}
function answerFor(q){var id=q.id;if(q.question_type==='multiple_choice')return Array.from(host.querySelectorAll('input[data-q="'+id+'"]:checked')).map(x=>x.value);if(q.question_type==='short_text'){var v=host.querySelector('input[data-q="'+id+'"]');return v&&v.value.trim()?v.value.trim():null;}var v=host.querySelector('input[data-q="'+id+'"]:checked');return v?v.value:null;}
function answerValues(){var out={};questions.forEach(function(q){out[q.id]=answerFor(q);});return out;}
function queueSave(q){if(!attempt||submitted)return;clearTimeout(saveTimers[q.id]);if(saveStatus)saveStatus.textContent='Saving answer…';saveTimers[q.id]=setTimeout(async function(){try{var r=await db.rpc('save_academic_assessment_answer',{p_attempt_id:attempt.attempt_id,p_question_id:q.id,p_answer:answerFor(q)});if(r.error)throw r.error;if(saveStatus)saveStatus.textContent=r.data&&r.data.status==='saved'?'All answers saved securely':'Time expired';}catch(e){if(saveStatus)saveStatus.textContent='Answer not synced · check your connection';}},450);}
function recordEvent(type,details){if(!attempt||submitted||!assessment||assessment.proctoring_mode==='none')return;db.rpc('record_academic_assessment_proctoring_event',{p_attempt_id:attempt.attempt_id,p_event_type:type,p_details:details||{}}).then(function(r){if(r.error)throw r.error;if(r.data&&r.data.status==='flagged'){submitted=true;clearInterval(timer);showResult({status:'flagged',message:'This attempt has been flagged for administrator review.'});}}).catch(function(e){console.warn('Proctoring event could not be recorded',e);});}
function focusChange(isAway,source){if(away===isAway)return;away=isAway;recordEvent(isAway?'focus_lost':'focus_returned',{source:source||'browser'});}
document.addEventListener('visibilitychange',function(){if(document.hidden)focusChange(true,'visibility');else focusChange(false,'visibility');});
window.addEventListener('blur',function(){focusChange(true,'window_blur');});
window.addEventListener('focus',function(){focusChange(false,'window_focus');});
window.addEventListener('beforeunload',function(e){if(attempt&&!submitted){focusChange(true,'page_exit');e.preventDefault();e.returnValue='';}});
function showResult(v){host.textContent='';var box=el('div','assess-result');var flagged=v.status==='flagged';box.appendChild(el('span','',flagged?'FLAGGED FOR REVIEW':v.status==='expired'?'TIME EXPIRED':'ASSESSMENT SUBMITTED'));box.appendChild(el('strong','',flagged?'Review pending':(v.percentage??0)+'%'));if(!flagged)box.appendChild(el('p','',(v.score??0)+' / '+(v.max_score??0)+' points'));box.appendChild(el('p','',v.message||(flagged?'Your attempt has been sent to the academic administrator for review.':'Your result has been saved to your account.')));host.appendChild(box);}
function tickTimer(){if(!timerNode||!attempt||submitted)return;var remain=Math.max(0,Math.floor((new Date(attempt.expires_at).getTime()-Date.now())/1000)),m=Math.floor(remain/60),sec=remain%60;timerNode.textContent='Time remaining: '+String(m).padStart(2,'0')+':'+String(sec).padStart(2,'0');if(remain<=0){clearInterval(timer);submit(true);}}
function renderQuestions(){
 host.textContent='';host.appendChild(el('h1','',assessment.title||'Assessment'));host.appendChild(el('p','',assessment.description||'Read each question carefully and submit before time expires.'));
 if(assessment.proctoring_mode!=='none')host.appendChild(el('div','assess-monitor-note',assessment.proctoring_mode==='focus_only'?'Focus monitoring is active. Leaving this exam tab may be recorded.':'This exam requires the CreatorVerse mobile app for camera-based face-presence monitoring.'));
 var clock=el('div','assess-timer','Time remaining: --:--');host.appendChild(clock);
 saveStatus=el('p','assess-save-status','Answers sync automatically');host.appendChild(saveStatus);
 var list=el('div');questions.forEach(function(q,i){
  var card=el('article','assess-question');card.appendChild(el('h3','',(i+1)+'. '+q.prompt));
  if(q.question_type==='short_text'){
   var input=el('input');input.type='text';input.dataset.q=q.id;input.maxLength=300;input.value=(attempt.answers&&attempt.answers[q.id])||'';input.placeholder='Type your answer';input.style.cssText='width:100%;padding:12px;border-radius:9px;background:#07151a;color:#fff;border:1px solid #36525a';input.addEventListener('input',function(){queueSave(q)});card.appendChild(input);
  }else{
   var saved=attempt.answers&&attempt.answers[q.id];
   (q.options||[]).forEach(function(o){
    var lab=el('label','assess-option'),input=el('input');input.type=q.question_type==='multiple_choice'?'checkbox':'radio';input.name='q-'+q.id;input.dataset.q=q.id;input.value=String(o.id);
    input.checked=q.question_type==='multiple_choice'?Array.isArray(saved)&&saved.map(String).includes(String(o.id)):String(saved)===String(o.id);
    input.addEventListener('change',function(){queueSave(q)});lab.append(input,el('span','',o.text||String(o.id)));card.appendChild(lab);
   });
  }
  list.appendChild(card);
 });host.appendChild(list);
 var btn=el('button','assess-submit','Submit answers');btn.type='button';btn.addEventListener('click',function(){submit(false)});host.appendChild(btn);
 timerNode=clock;tickTimer();timer=setInterval(tickTimer,1000);
}
async function submit(automatic){
 if(submitted)return;
 if(!automatic&&!confirm('Submit this assessment now? Unanswered questions will receive no marks.'))return;
 submitted=true;clearInterval(timer);Object.keys(saveTimers).forEach(function(k){clearTimeout(saveTimers[k])});
 var answers=answerValues();host.querySelectorAll('input,button').forEach(function(x){x.disabled=true});
 try{var r=await db.rpc('submit_academic_assessment',{p_attempt_id:attempt.attempt_id,p_answers:answers});if(r.error)throw r.error;showResult(r.data||{});}
 catch(e){submitted=false;host.querySelectorAll('input,button').forEach(function(x){x.disabled=false});if(saveStatus)saveStatus.textContent='Submission failed · check your connection and retry';else showError(e.message||'Could not submit your assessment.');if(new Date(attempt.expires_at).getTime()>Date.now())timer=setInterval(tickTimer,1000);}
}
async function start(){
 if(started)return;started=true;
 if(!assessmentId){showError('Assessment ID is missing.');return;}
 var session=await db.auth.getSession();user=session.data&&session.data.session&&session.data.session.user;if(!user){location.href='login.html?next='+encodeURIComponent('academic-assessment.html?id='+assessmentId);return;}
 try{
  var meta=await db.from('academic_assessments').select('title,description,audience,proctoring_mode,require_camera,require_fullscreen').eq('id',assessmentId).single();if(meta.error)throw meta.error;assessment=meta.data;
  if(assessment.require_camera||assessment.require_fullscreen||assessment.proctoring_mode==='face_presence'||assessment.proctoring_mode==='strict'){showError('This assessment requires camera-based face-presence monitoring or immersive exam mode. Open it in the CreatorVerse Android app to continue.');return;}
  if(assessment.audience==='university'){var p=await db.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();if(p.error)throw p.error;if(!p.data||p.data.verification_status!=='verified'||!p.data.profile_completed||p.data.student_status!=='current'){showError('A verified current university student profile is required for this assessment.');return;}}
  var a=await db.rpc('start_academic_assessment',{p_assessment_id:assessmentId});if(a.error)throw a.error;attempt=a.data;
  var q=await db.rpc('get_academic_assessment_questions',{p_attempt_id:attempt.attempt_id});if(q.error)throw q.error;questions=q.data||[];
  if(!questions.length)throw Error('No reviewed questions are available for this assessment.');
  renderQuestions();
 }catch(e){showError(e.message||'Could not start this assessment.');}
}
function ready(){db=window.CV_SB;if(db)start();}
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){showError('Account service unavailable.')});if(window.CV_SB)ready();
})();