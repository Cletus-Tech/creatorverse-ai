(function(){
'use strict';
var host=document.getElementById('assessmentState'),db=null,user=null,timerNode=null;
var assessmentId=new URLSearchParams(location.search).get('id'),attempt=null,assessment=null,questions=[],timer=null,submitted=false,started=false,away=false,saveTimers={},saveStatus=null;
var cameraStream=null,cameraVideo=null,faceLandmarker=null,monitorFrame=0,monitorActive=false,lastMonitorFrame=0;
var faceMissingSince=0,multipleFacesSince=0,lookingAwaySince=0,lastMissingEvent=0,lastMultipleEvent=0,lastLookEvent=0;
var calibrationSamples=[],calibrationStarted=0,baseline=null,lastFaceSeen=false,monitorStatus=null;
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
function showError(t){host.textContent='';host.appendChild(el('div','assess-error',t));}
function setMonitorText(t){if(monitorStatus)monitorStatus.textContent=t;}
function stopMonitor(){
 monitorActive=false;if(monitorFrame)cancelAnimationFrame(monitorFrame);monitorFrame=0;
 if(cameraStream){cameraStream.getTracks().forEach(function(track){track.stop()});cameraStream=null;}
 if(cameraVideo){cameraVideo.pause();cameraVideo.srcObject=null;cameraVideo=null;}
 if(faceLandmarker){try{faceLandmarker.close()}catch(_){}faceLandmarker=null;}
}
function handleFlag(message){
 if(submitted)return;submitted=true;clearInterval(timer);Object.keys(saveTimers).forEach(function(k){clearTimeout(saveTimers[k])});
 showResult({status:'flagged',message:message||'The proctoring threshold was reached. Your examination was automatically submitted and locked for administrator review.'});
}
function pauseForMonitoringDisconnect(){
 if(!attempt||monitorDisconnected||submitted)return;monitorDisconnected=true;
 clearInterval(timer);clearInterval(saveTimer);stopMonitor();
 host.querySelectorAll('input,textarea,button,select').forEach(function(node){node.disabled=true;});
 setMonitorText('Strict monitoring connection lost · exam paused · reconnect to submit the violation');
}
function retryMonitoringAfterReconnect(){
 if(!monitorDisconnected||submitted||!attempt)return;
 db.rpc('record_academic_assessment_proctoring_event',{p_attempt_id:attempt.attempt_id,p_event_type:'camera_error',p_details:{reason:'strict_monitoring_connection_restored_after_disconnect'}})
 .then(function(r){if(r.error)throw r.error;monitorDisconnected=false;if(r.data&&r.data.status==='flagged')handleFlag('Strict monitoring was interrupted. Your exam was automatically submitted and locked for administrator review.');else if(r.data&&r.data.status==='expired')showResult(r.data);else handleFlag('Strict monitoring was interrupted. Your examination was locked for administrator review.');})
 .catch(function(e){console.warn('Strict monitoring is still unavailable',e);});
}
window.addEventListener('online',retryMonitoringAfterReconnect);
window.addEventListener('offline',function(){if(attempt&&assessment&&assessment.proctoring_mode==='strict')pauseForMonitoringDisconnect();});
function recordEvent(type,details){
 if(!attempt||submitted||monitorDisconnected||!assessment||assessment.proctoring_mode==='none')return;
 db.rpc('record_academic_assessment_proctoring_event',{p_attempt_id:attempt.attempt_id,p_event_type:type,p_details:details||{}})
 .then(function(r){if(r.error)throw r.error;if(r.data&&r.data.status==='flagged')handleFlag('The proctoring threshold was reached. Your examination was automatically submitted and locked for administrator review.');})
 .catch(function(e){console.warn('Proctoring event could not be recorded',e);setMonitorText('Monitoring connection interrupted · reconnecting');if(assessment.proctoring_mode==='strict')pauseForMonitoringDisconnect();});
}
function focusChange(isAway,source){
 if(away===isAway)return;away=isAway;
 if(isAway)recordEvent('focus_lost',{source:source||'browser'});else recordEvent('focus_returned',{source:source||'browser'});
}
document.addEventListener('visibilitychange',function(){if(document.hidden)focusChange(true,'visibility');else focusChange(false,'visibility');});
window.addEventListener('blur',function(){focusChange(true,'window_blur');});
window.addEventListener('focus',function(){focusChange(false,'window_focus');});
window.addEventListener('beforeunload',function(e){if(attempt&&!submitted){focusChange(true,'page_exit');e.preventDefault();e.returnValue='';}});
document.addEventListener('fullscreenchange',function(){
 if(attempt&&!submitted&&assessment&&assessment.require_fullscreen&&!document.fullscreenElement){
  recordEvent('fullscreen_exited',{source:'fullscreenchange'});
 }
});
function answerFor(q){
 var id=q.id,type=q.question_type;
 if(type==='multiple_choice')return Array.from(host.querySelectorAll('input[data-q="'+id+'"]:checked')).map(function(x){return x.value;});
 if(type==='single_choice'||type==='true_false'||(type==='passage'&&(q.options||[]).length)){var checked=host.querySelector('input[data-q="'+id+'"]:checked');return checked?checked.value:null;}
 if(type==='matching'){var out={};host.querySelectorAll('select[data-q="'+id+'"]').forEach(function(x){if(x.value)out[x.dataset.key]=x.value;});return out;}
 if(type==='ordering')return Array.from(host.querySelectorAll('select[data-q="'+id+'"]')).map(function(x){return x.value;});
 var node=host.querySelector('[data-q="'+id+'"]');if(!node)return null;
 if(type==='hotspot'){try{return JSON.parse(node.value||'null')}catch(_){return null}}
 return node.value&&node.value.trim()?node.value.trim():null;
}
function answerValues(){var out={};questions.forEach(function(q){out[q.id]=answerFor(q)});return out;}
function queueSave(q){
 if(!attempt||submitted)return;clearTimeout(saveTimers[q.id]);if(saveStatus)saveStatus.textContent='Saving answer…';
 saveTimers[q.id]=setTimeout(async function(){try{var r=await db.rpc('save_academic_assessment_answer',{p_attempt_id:attempt.attempt_id,p_question_id:q.id,p_answer:answerFor(q)});if(r.error)throw r.error;if(saveStatus)saveStatus.textContent=r.data&&r.data.status==='saved'?'All answers saved securely':'Time expired';}catch(e){if(saveStatus)saveStatus.textContent='Answer not synced · check your connection';}},450);
}
function showResult(v){
 stopMonitor();host.textContent='';var box=el('div','assess-result');
 var flagged=v.status==='flagged',manual=v.grading_status==='pending_review';
 box.appendChild(el('span','',flagged?'FLAGGED · AUTO-SUBMITTED':v.status==='expired'?'TIME EXPIRED':manual?'SUBMITTED · AWAITING GRADING':'ASSESSMENT SUBMITTED'));
 box.appendChild(el('strong','',flagged||manual?'Review pending':(v.percentage??0)+'%'));
 if(!flagged)box.appendChild(el('p','',(v.score??0)+' / '+(v.max_score??0)+' points'));
 box.appendChild(el('p','',v.message||(flagged?'Your attempt has been locked and sent to the academic administrator for review.':manual?'Your responses have been submitted and require examiner grading.':'Your result has been saved to your account.')));
 host.appendChild(box);
}
function tickTimer(){
 if(!timerNode||!attempt||submitted)return;
 var remain=Math.max(0,Math.floor((new Date(attempt.expires_at).getTime()-Date.now())/1000)),m=Math.floor(remain/60),sec=remain%60;
 timerNode.textContent='Time remaining: '+String(m).padStart(2,'0')+':'+String(sec).padStart(2,'0');
 if(remain<=0){clearInterval(timer);submit(true);}
}
function startFaceMonitor(video){
 cameraVideo=video;monitorActive=true;calibrationStarted=performance.now();calibrationSamples=[];baseline=null;
 var faceStatus=host.querySelector('[data-camera-status]');
 function loop(now){
  if(!monitorActive||submitted)return;
  monitorFrame=requestAnimationFrame(loop);
  if(now-lastMonitorFrame<250||!faceLandmarker||!cameraVideo||cameraVideo.readyState<2)return;
  lastMonitorFrame=now;
  try{
   var result=faceLandmarker.detectForVideo(cameraVideo,now),faces=result.faceLandmarks||[],count=faces.length;
   if(count===0){
    if(!faceMissingSince)faceMissingSince=now;
    if(now-faceMissingSince>1800&&now-lastMissingEvent>5000){lastMissingEvent=now;recordEvent('face_missing',{duration_ms:Math.round(now-faceMissingSince)});}
    setMonitorText('Face not detected · face the camera');
    return;
   }
   faceMissingSince=0;
   if(count>1){
    if(!multipleFacesSince)multipleFacesSince=now;
    if(now-multipleFacesSince>1400&&now-lastMultipleEvent>5000){lastMultipleEvent=now;recordEvent('multiple_faces',{face_count:count});}
    setMonitorText('More than one face detected');
    return;
   }
   multipleFacesSince=0;
   if(!lastFaceSeen){lastFaceSeen=true;recordEvent('face_present',{face_count:1});}
   var lm=faces[0],left=lm[33],right=lm[263],nose=lm[1],chin=lm[152];
   if(!left||!right||!nose||!chin){setMonitorText('Face detected · calibrating');return;}
   var eyeDistance=Math.max(.001,Math.abs(right.x-left.x)),eyeMidX=(left.x+right.x)/2,eyeMidY=(left.y+right.y)/2;
   var yaw=(nose.x-eyeMidX)/eyeDistance,pitch=(nose.y-eyeMidY)/eyeDistance;
   if(!baseline){
    calibrationSamples.push({yaw:yaw,pitch:pitch});
    if(now-calibrationStarted<2200){setMonitorText('Face detected · hold a natural forward position');return;}
    var avg=calibrationSamples.reduce(function(a,x){a.yaw+=x.yaw;a.pitch+=x.pitch;return a},{yaw:0,pitch:0});
    baseline={yaw:avg.yaw/calibrationSamples.length,pitch:avg.pitch/calibrationSamples.length};
    setMonitorText('Camera active · face position calibrated');
    return;
   }
   if(now-lastHeartbeat>10000){lastHeartbeat=now;recordEvent('face_present',{heartbeat:true,local_processing:true});}
   var yawDelta=Math.abs(yaw-baseline.yaw),pitchDelta=Math.abs(pitch-baseline.pitch);
   if(yawDelta>.19||pitchDelta>.2){
    if(!lookingAwaySince)lookingAwaySince=now;
    if(now-lookingAwaySince>1250&&now-lastLookEvent>5000){lastLookEvent=now;recordEvent('face_looking_away',{yaw_delta:Number(yawDelta.toFixed(3)),pitch_delta:Number(pitchDelta.toFixed(3))});}
    setMonitorText('Head turned away · face forward');
   }else{
    lookingAwaySince=0;setMonitorText('Camera active · face in view');
   }
  }catch(e){console.warn('Face analysis failed',e);setMonitorText('Face analysis unavailable');}
 }
 monitorFrame=requestAnimationFrame(loop);
}
async function loadFaceLandmarker(){
 if(!window.vision)await new Promise(function(resolve,reject){var done=false;var timer=setTimeout(function(){if(!done){done=true;reject(Error('The secure face-detection component did not load. Check your connection and try again.'));}},15000);window.addEventListener('cv-vision-ready',function(){if(!done){done=true;clearTimeout(timer);resolve();}},{once:true});window.addEventListener('cv-vision-error',function(){if(!done){done=true;clearTimeout(timer);reject(Error('Face-detection could not be loaded. Check your connection and try again.'));}},{once:true});});
 if(!window.vision||!window.vision.FilesetResolver||!window.vision.FaceLandmarker)throw Error('The secure face-detection component did not load. Check your connection and try again.');
 var vision=window.vision,wasm='https://cdn.jsdelivr.net/npm/@mediapipe/tasks-vision@0.10.22/wasm';
 var files=await vision.FilesetResolver.forVisionTasks(wasm),opts={baseOptions:{modelAssetPath:'https://storage.googleapis.com/mediapipe-models/face_landmarker/face_landmarker/float16/1/face_landmarker.task',delegate:'GPU'},runningMode:'VIDEO',numFaces:2,outputFaceBlendshapes:false,outputFacialTransformationMatrixes:false};
 try{return await vision.FaceLandmarker.createFromOptions(files,opts)}catch(_){opts.baseOptions.delegate='CPU';return await vision.FaceLandmarker.createFromOptions(files,opts);}
}
function renderQuestions(){
 host.textContent='';host.appendChild(el('h1','',assessment.title||'Assessment'));host.appendChild(el('p','',assessment.description||'Read each question carefully and submit before time expires.'));
 if(assessment.proctoring_mode!=='none'){
  var note=el('div','assess-monitor-note',assessment.proctoring_mode==='focus_only'?'Focus monitoring is active. Leaving the exam tab or window may be recorded.':'Live camera monitoring is active. Face presence, additional faces and significant head turns are checked on this device. The camera feed is not recorded or uploaded.');
  host.appendChild(note);
 }
 if(cameraStream){
  var panel=el('div','assess-camera-panel'),video=el('video','assess-camera-preview');video.autoplay=true;video.muted=true;video.playsInline=true;video.srcObject=cameraStream;
  var status=el('p','assess-save-status','Starting camera monitor…');status.dataset.cameraStatus='1';panel.append(video,status);host.appendChild(panel);
  video.play().catch(function(e){recordEvent('camera_error',{message:String(e.message||e).slice(0,160)});});
  monitorStatus=status;
 }
 var clock=el('div','assess-timer','Time remaining: --:--');host.appendChild(clock);
 saveStatus=el('p','assess-save-status','Answers sync automatically');host.appendChild(saveStatus);
 var list=el('div');
 questions.forEach(function(q,i){
  var type=q.question_type,payload=q.question_payload||{},card=el('article','assess-question');
  card.appendChild(el('h3','',(i+1)+'. '+q.prompt));
  if(payload.passage)card.appendChild(el('div','assess-passage',payload.passage));
  if(payload.mathematical_expression)card.appendChild(el('div','assess-passage',payload.mathematical_expression));
  var saved=attempt.answers&&attempt.answers[q.id];
  function textField(multiline,placeholder,value){var node=el(multiline?'textarea':'input');if(!multiline)node.type='text';node.dataset.q=q.id;node.value=value==null?'':String(value);node.placeholder=placeholder||'Enter your answer';node.style.cssText='width:100%;box-sizing:border-box;padding:12px;border-radius:9px;background:#fff;color:#14251e;border:1px solid #b8c9c0;min-height:'+(multiline?'120px':'42px');node.addEventListener('input',function(){queueSave(q)});card.appendChild(node);return node;}
  if(type==='single_choice'||type==='multiple_choice'||type==='true_false'||(type==='passage'&&(q.options||[]).length)){
   (q.options||[]).forEach(function(o){var lab=el('label','assess-option'),input=el('input');input.type=type==='multiple_choice'?'checkbox':'radio';input.name='q-'+q.id;input.dataset.q=q.id;input.value=String(o.id);input.checked=type==='multiple_choice'?Array.isArray(saved)&&saved.map(String).includes(String(o.id)):String(saved)===String(o.id);input.addEventListener('change',function(){queueSave(q)});lab.append(input,el('span','',o.text||String(o.id)));card.appendChild(lab);});
  }else if(type==='matching'){
   var pairs=payload.match_pairs||[],matchOptions=payload.match_options||q.options||[];
   pairs.forEach(function(pair){var wrap=el('label','assess-option');wrap.appendChild(el('span','',pair.prompt||pair.left||'Match item'));var sel=el('select');sel.dataset.q=q.id;sel.dataset.key=String(pair.id||pair.left||pairs.indexOf(pair));var blank=el('option','','Choose a match');blank.value='';sel.appendChild(blank);matchOptions.forEach(function(o){var op=el('option','',o.text||String(o.id));op.value=String(o.id);sel.appendChild(op);});sel.value=saved&&saved[sel.dataset.key]||'';sel.addEventListener('change',function(){queueSave(q)});wrap.appendChild(sel);card.appendChild(wrap);});
  }else if(type==='ordering'){
   var orderItems=payload.order_items||q.options||[],restored=Array.isArray(saved)?saved:[];
   orderItems.forEach(function(item,index){var wrap=el('label','assess-option');wrap.appendChild(el('span','',item.text||String(item.id)));var sel=el('select');sel.dataset.q=q.id;var blank=el('option','','Select position');blank.value='';sel.appendChild(blank);orderItems.forEach(function(_,n){var op=el('option','',String(n+1));op.value=String(n+1);sel.appendChild(op);});sel.value=restored[index]||'';sel.addEventListener('change',function(){queueSave(q)});wrap.appendChild(sel);card.appendChild(wrap);});
  }else if(type==='essay'||(type==='passage'&&!(q.options||[]).length)){textField(true,'Write your response',saved);}
  else if(type==='code'){if(payload.code_language)card.appendChild(el('p','assess-monitor-note','Programming language: '+payload.code_language));if(payload.starter_code)textField(true,'Edit the starter code',saved||payload.starter_code);else textField(true,'Write or paste your code',saved);}
  else if(type==='fill_blank'||type==='short_text'||type==='numerical'||type==='mathematical'){textField(type==='mathematical','Enter your answer',saved);}
  else if(type==='image_based'||type==='hotspot'){
   var imageUrl=payload.image_url||payload.media_url||payload.hotspot_image_url;
   if(imageUrl){var img=el('img','');img.src=imageUrl;img.alt='Question reference image';img.style.cssText='max-width:100%;height:auto;border-radius:10px';card.appendChild(img);}
   if(type==='hotspot'){var hidden=el('input');hidden.type='hidden';hidden.dataset.q=q.id;hidden.value=saved?JSON.stringify(saved):'';var hint=el('p','assess-save-status','Tap the target location on the image.');card.appendChild(hint);if(card.querySelector('img'))card.querySelector('img').addEventListener('click',function(e){var rect=e.currentTarget.getBoundingClientRect();hidden.value=JSON.stringify({x:Math.round((e.clientX-rect.left)/rect.width*1000)/10,y:Math.round((e.clientY-rect.top)/rect.height*1000)/10});hint.textContent='Selected location saved.';queueSave(q)});card.appendChild(hidden);}else textField(true,'Describe or identify the image',saved);
  }else if(type==='audio_based'||type==='video_based'){
   var media=payload.audio_url||payload.video_url||payload.media_url;
   if(media){var player=el(type==='audio_based'?'audio':'video');player.controls=true;player.src=media;player.style.cssText='width:100%;max-width:100%';card.appendChild(player);}
   textField(true,'Enter your response',saved);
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
 var answers=answerValues();host.querySelectorAll('input,button,textarea,select').forEach(function(x){x.disabled=true});
 try{var r=await db.rpc('submit_academic_assessment',{p_attempt_id:attempt.attempt_id,p_answers:answers});if(r.error)throw r.error;showResult(r.data||{});}
 catch(e){submitted=false;host.querySelectorAll('input,button,textarea,select').forEach(function(x){x.disabled=false});if(saveStatus)saveStatus.textContent='Submission failed · check your connection and retry';else showError(e.message||'Could not submit your assessment.');if(new Date(attempt.expires_at).getTime()>Date.now())timer=setInterval(tickTimer,1000);}
}
async function beginAttempt(){
 var a=await db.rpc('start_academic_assessment',{p_assessment_id:assessmentId});if(a.error)throw a.error;attempt=a.data;if(attempt.status==='flagged'){handleFlag(attempt.message||'A previous strict-proctoring session was interrupted. This attempt is locked for administrator review.');return false;}
 var q=await db.rpc('get_academic_assessment_questions',{p_attempt_id:attempt.attempt_id});if(q.error)throw q.error;questions=q.data||[];
 if(!questions.length)throw Error('No reviewed questions are available for this assessment.');
 renderQuestions();return true;
}
async function startProctored(){
 var button=host.querySelector('[data-start-proctored]');if(button){button.disabled=true;button.textContent='Preparing secure session…';}
 try{
  if(assessment.require_fullscreen){
   if(!document.fullscreenElement){if(!document.documentElement.requestFullscreen)throw Error('Fullscreen examination mode is not supported by this browser. Use a supported desktop or mobile browser.');await document.documentElement.requestFullscreen();}
   if(!document.fullscreenElement)throw Error('Fullscreen mode could not be activated. Allow fullscreen and try again.');
  }
  if(assessment.require_camera||assessment.proctoring_mode==='face_presence'||assessment.proctoring_mode==='strict'){
   if(!navigator.mediaDevices||!navigator.mediaDevices.getUserMedia)throw Error('Camera access is unavailable in this browser. Open CreatorVerse over HTTPS in a supported browser.');
   cameraStream=await navigator.mediaDevices.getUserMedia({video:{facingMode:'user',width:{ideal:640},height:{ideal:480}},audio:false});
   faceLandmarker=await loadFaceLandmarker();
   cameraStream.getVideoTracks().forEach(function(track){track.addEventListener('ended',function(){if(attempt&&!submitted)recordEvent('camera_stopped',{source:'track_ended'});});});
  }
  var ready=await beginAttempt();if(!ready)return;
  if(cameraStream){var v=host.querySelector('video.assess-camera-preview');if(v){await v.play();startFaceMonitor(v);}recordEvent('camera_started',{local_processing:true,video_recording:false});}
 }catch(e){
  stopMonitor();showError(e.message||'Secure examination setup failed. No attempt was started.');
 }finally{if(button&&button.isConnected){button.disabled=false;button.textContent='Retry secure setup';}}
}
async function start(){
 if(started)return;started=true;
 if(!assessmentId){showError('Assessment ID is missing.');return;}
 var session=await db.auth.getSession();user=session.data&&session.data.session&&session.data.session.user;
 if(!user){location.href='login.html?next='+encodeURIComponent('academic-assessment.html?id='+assessmentId);return;}
 try{
  var meta=await db.from('academic_assessments').select('title,description,audience,proctoring_mode,require_camera,require_fullscreen').eq('id',assessmentId).single();
  if(meta.error)throw meta.error;assessment=meta.data;
  if(assessment.audience==='university'){
   var p=await db.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();
   if(p.error)throw p.error;
   if(!p.data||p.data.verification_status!=='verified'||!p.data.profile_completed||p.data.student_status!=='current')throw Error('A verified current university student profile is required for this assessment.');
  }
  if(assessment.require_camera||assessment.require_fullscreen||assessment.proctoring_mode==='face_presence'||assessment.proctoring_mode==='strict'){
   host.textContent='';host.appendChild(el('h1','',assessment.title||'Secure examination'));
   host.appendChild(el('p','assess-monitor-note','Before starting, allow camera access and keep your face clearly visible. Face presence, multiple faces and significant head turns are analysed locally on this device. No camera video is recorded or uploaded. Strict mode also requires fullscreen. Leaving the exam, losing the camera or reaching the configured violation threshold can automatically submit and lock the attempt.'));
   var button=el('button','assess-submit','Start proctored examination');button.type='button';button.dataset.startProctored='1';button.addEventListener('click',startProctored);host.appendChild(button);
  }else await beginAttempt();
 }catch(e){showError(e.message||'Could not start this assessment.');}
}
function ready(){db=window.CV_SB;if(db)start();}
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){showError('Account service unavailable.')});if(window.CV_SB)ready();
})();