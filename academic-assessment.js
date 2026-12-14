(function(){
'use strict';
var host=document.getElementById('assessmentState'),db=null,user=null,timerNode=null,assessmentId=new URLSearchParams(location.search).get('id'),attempt=null,assessment=null,questions=[],timer=null,submitted=false,started=false,away=false,saveTimers={},saveStatus=null;
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
function showError(t){host.textContent='';host.appendChild(el('div','assess-error',t));}
function answerFor(q){
 var id=q.id,type=q.question_type;
 if(type==='multiple_choice')return Array.from(host.querySelectorAll('input[data-q="'+id+'"]:checked')).map(function(x){return x.value;});
 if(type==='single_choice'||type==='true_false') {var checked=host.querySelector('input[data-q="'+id+'"]:checked');return checked?checked.value:null;}
 if(type==='matching'){var out={};host.querySelectorAll('select[data-q="'+id+'"]').forEach(function(x){if(x.value)out[x.dataset.key]=x.value;});return out;}
 if(type==='ordering'){return Array.from(host.querySelectorAll('select[data-q="'+id+'"]')).map(function(x){return x.value;});}
 var node=host.querySelector('[data-q="'+id+'"]');if(!node)return null;
 if(type==='hotspot'){try{return JSON.parse(node.value||'null');}catch(_){return null;}}
 return node.value&&node.value.trim()?node.value.trim():null;
}
function answerValues(){var out={};questions.forEach(function(q){out[q.id]=answerFor(q);});return out;}
function queueSave(q){if(!attempt||submitted)return;clearTimeout(saveTimers[q.id]);if(saveStatus)saveStatus.textContent='Saving answer…';saveTimers[q.id]=setTimeout(async function(){try{var r=await db.rpc('save_academic_assessment_answer',{p_attempt_id:attempt.attempt_id,p_question_id:q.id,p_answer:answerFor(q)});if(r.error)throw r.error;if(saveStatus)saveStatus.textContent=r.data&&r.data.status==='saved'?'All answers saved securely':'Time expired';}catch(e){if(saveStatus)saveStatus.textContent='Answer not synced · check your connection';}},450);}
function recordEvent(type,details){if(!attempt||submitted||!assessment||assessment.proctoring_mode==='none')return;db.rpc('record_academic_assessment_proctoring_event',{p_attempt_id:attempt.attempt_id,p_event_type:type,p_details:details||{}}).then(function(r){if(r.error)throw r.error;if(r.data&&r.data.status==='flagged'){submitted=true;clearInterval(timer);showResult({status:'flagged',message:'This attempt has been flagged for administrator review.'});}}).catch(function(e){console.warn('Proctoring event could not be recorded',e);});}
function focusChange(isAway,source){if(away===isAway)return;away=isAway;recordEvent(isAway?'focus_lost':'focus_returned',{source:source||'browser'});}
document.addEventListener('visibilitychange',function(){if(document.hidden)focusChange(true,'visibility');else focusChange(false,'visibility');});
window.addEventListener('blur',function(){focusChange(true,'window_blur');});
window.addEventListener('focus',function(){focusChange(false,'window_focus');});
window.addEventListener('beforeunload',function(e){if(attempt&&!submitted){focusChange(true,'page_exit');e.preventDefault();e.returnValue='';}});
function showResult(v){host.textContent='';var box=el('div','assess-result');var flagged=v.status==='flagged',manual=v.grading_status==='pending_review';box.appendChild(el('span','',flagged?'FLAGGED FOR REVIEW':v.status==='expired'?'TIME EXPIRED':manual?'SUBMITTED · AWAITING GRADING':'ASSESSMENT SUBMITTED'));box.appendChild(el('strong','',flagged||manual?'Review pending':(v.percentage??0)+'%'));if(!flagged)box.appendChild(el('p','',(v.score??0)+' / '+(v.max_score??0)+' points'));box.appendChild(el('p','',v.message||(flagged?'Your attempt has been sent to the academic administrator for review.':manual?'Your responses have been submitted and require examiner grading.':'Your result has been saved to your account.')));host.appendChild(box);}
function tickTimer(){if(!timerNode||!attempt||submitted)return;var remain=Math.max(0,Math.floor((new Date(attempt.expires_at).getTime()-Date.now())/1000)),m=Math.floor(remain/60),sec=remain%60;timerNode.textContent='Time remaining: '+String(m).padStart(2,'0')+':'+String(sec).padStart(2,'0');if(remain<=0){clearInterval(timer);submit(true);}}
function renderQuestions(){
 host.textContent='';host.appendChild(el('h1','',assessment.title||'Assessment'));host.appendChild(el('p','',assessment.description||'Read each question carefully and submit before time expires.'));
 if(assessment.proctoring_mode!=='none')host.appendChild(el('div','assess-monitor-note',assessment.proctoring_mode==='focus_only'?'Focus monitoring is active. Leaving this exam tab may be recorded.':'This examination requires the supported CreatorVerse proctoring client. Camera-based strict mode is not available in this browser build.'));
 var clock=el('div','assess-timer','Time remaining: --:--');host.appendChild(clock);saveStatus=el('p','assess-save-status','Answers sync automatically');host.appendChild(saveStatus);
 var list=el('div');
 questions.forEach(function(q,i){
  var type=q.question_type,payload=q.question_payload||{},card=el('article','assess-question');
  card.appendChild(el('h3','',(i+1)+'. '+q.prompt));
  if(payload.passage)card.appendChild(el('div','assess-passage',payload.passage));if(payload.mathematical_expression)card.appendChild(el('div','assess-passage',payload.mathematical_expression));
  var saved=attempt.answers&&attempt.answers[q.id];
  function textField(multiline,placeholder,value){var node=el(multiline?'textarea':'input');if(!multiline)node.type='text';node.dataset.q=q.id;node.value=value==null?'':String(value);node.placeholder=placeholder||'Enter your answer';node.style.cssText='width:100%;box-sizing:border-box;padding:12px;border-radius:9px;background:#fff;color:#14251e;border:1px solid #b8c9c0;min-height:'+(multiline?'120px':'42px');node.addEventListener('input',function(){queueSave(q)});card.appendChild(node);return node;}
  if(type==='single_choice'||type==='multiple_choice'||type==='true_false'||(type==='passage'&&(q.options||[]).length)){
   var opts=q.options||[];opts.forEach(function(o){var lab=el('label','assess-option'),input=el('input');input.type=type==='multiple_choice'?'checkbox':'radio';input.name='q-'+q.id;input.dataset.q=q.id;input.value=String(o.id);input.checked=type==='multiple_choice'?Array.isArray(saved)&&saved.map(String).includes(String(o.id)):String(saved)===String(o.id);input.addEventListener('change',function(){queueSave(q)});lab.append(input,el('span','',o.text||String(o.id)));card.appendChild(lab);});
  }else if(type==='matching'){
   var pairs=payload.match_pairs||[];var matchOptions=payload.match_options||q.options||[];
   pairs.forEach(function(pair){var wrap=el('label','assess-option');wrap.appendChild(el('span','',pair.prompt||pair.left||'Match item'));var sel=el('select');sel.dataset.q=q.id;sel.dataset.key=String(pair.id||pair.left||pairs.indexOf(pair));var blank=el('option','','Choose a match');blank.value='';sel.appendChild(blank);matchOptions.forEach(function(o){var op=el('option','',o.text||String(o.id));op.value=String(o.id);sel.appendChild(op);});sel.value=saved&&saved[sel.dataset.key]||'';sel.addEventListener('change',function(){queueSave(q)});wrap.appendChild(sel);card.appendChild(wrap);});
  }else if(type==='ordering'){
   var orderItems=payload.order_items||q.options||[];var restored=Array.isArray(saved)?saved:[];
   orderItems.forEach(function(item,index){var wrap=el('label','assess-option');wrap.appendChild(el('span','',item.text||String(item.id)));var sel=el('select');sel.dataset.q=q.id;var blank=el('option','','Select position');blank.value='';sel.appendChild(blank);orderItems.forEach(function(_,n){var op=el('option','',String(n+1));op.value=String(n+1);sel.appendChild(op);});sel.value=restored[index]||'';sel.addEventListener('change',function(){queueSave(q)});wrap.appendChild(sel);card.appendChild(wrap);});
  }else if(type==='essay'){textField(true,'Write your response',saved);}
  else if(type==='code'){if(payload.code_language)card.appendChild(el('p','assess-monitor-note','Programming language: '+payload.code_language));textField(true,'Write or paste your code',saved);}
  else if(type==='fill_blank'||type==='short_text'||type==='numerical'||type==='mathematical'){textField(type==='mathematical','Enter your answer',saved);}
  else if(type==='image_based'||type==='hotspot'){
   var imageUrl=payload.image_url||payload.media_url||payload.hotspot_image_url;if(imageUrl){var img=el('img','');img.src=imageUrl;img.alt='Question reference image';img.style.cssText='max-width:100%;height:auto;border-radius:10px';card.appendChild(img);}
   if(type==='hotspot'){var hidden=el('input');hidden.type='hidden';hidden.dataset.q=q.id;hidden.value=saved?JSON.stringify(saved):'';var hint=el('p','assess-save-status','Tap the target location on the image.');card.appendChild(hint);if(card.querySelector('img'))card.querySelector('img').addEventListener('click',function(e){var rect=e.currentTarget.getBoundingClientRect();hidden.value=JSON.stringify({x:Math.round((e.clientX-rect.left)/rect.width*1000)/10,y:Math.round((e.clientY-rect.top)/rect.height*1000)/10});hint.textContent='Selected location saved.';queueSave(q);});card.appendChild(hidden);}else textField(true,'Describe or identify the image',saved);
  }else if(type==='audio_based'||type==='video_based'){
   var media=payload.audio_url||payload.video_url||payload.media_url;if(media){var player=el(type==='audio_based'?'audio':'video');player.controls=true;player.src=media;player.style.cssText='width:100%;max-width:100%';card.appendChild(player);}textField(true,'Enter your response',saved);
  }else{textField(true,'Enter your response',saved);}
  list.appendChild(card);
 });
 host.appendChild(list);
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