(function(){
'use strict';
var host=document.getElementById('assessmentList'),historyHost=document.getElementById('assessmentHistory'),db=null,p=new URLSearchParams(location.search);
function el(t,c,x){var n=document.createElement(t);if(c)n.className=c;if(x!==undefined)n.textContent=x;return n;}
function empty(node,t){node.textContent='';node.appendChild(el('div','catalogue-empty',t));}
function date(v){if(!v)return 'Date not recorded';var d=new Date(v);return Number.isNaN(d.getTime())?'Date not recorded':d.toLocaleString();}
async function loadHistory(){
 if(!historyHost)return;
 historyHost.textContent='';
 try{
  var auth=await db.auth.getUser(),user=auth.data&&auth.data.user;
  if(!user){empty(historyHost,'Sign in to see your assessment history.');return;}
  var r=await db.from('academic_assessment_attempts').select('id,score,max_score,status,started_at,submitted_at,academic_assessments(title,assessment_type)').eq('user_id',user.id).order('started_at',{ascending:false}).limit(10);
  if(r.error)throw r.error;
  if(!r.data.length){empty(historyHost,'Your assessment results will appear here after your first attempt.');return;}
  r.data.forEach(function(a){
   var card=el('article','assess-card'),meta=el('div','assess-meta',[(a.academic_assessments&&a.academic_assessments.assessment_type||'assessment').toUpperCase(),(a.status||'in_progress').replace(/_/g,' ').toUpperCase(),date(a.submitted_at||a.started_at)].join(' · '));
   card.appendChild(meta);card.appendChild(el('h3','',a.academic_assessments&&a.academic_assessments.title||'Academic assessment'));
   var score=a.score==null?'No score recorded':(a.score+' / '+(a.max_score??0)+' points');
   if(a.status==='submitted'&&Number(a.max_score)>0)score+=' · '+(Number(a.score)/Number(a.max_score)*100).toFixed(1)+'%';
   card.appendChild(el('p','',score));historyHost.appendChild(card);
  });
 }catch(e){console.error(e);empty(historyHost,'Could not load your assessment history. Please refresh.');}
}
async function load(){
 if(!db)return;
 try{
  var q=db.from('academic_assessments').select('id,title,description,assessment_type,duration_minutes,attempts_allowed,exam_board_id,subject_id,topic_id,course_id').eq('published',true).order('created_at',{ascending:false});
  ['exam_board_id','subject_id','topic_id','course_id'].forEach(function(k){var v=p.get(k.replace('_id',''));if(v)q=q.eq(k,v);});
  var r=await q;if(r.error)throw r.error;
  host.textContent='';
  if(!r.data.length)empty(host,'No assessments have been published for this selection yet. Your instructors will add practice and mock assessments after the question bank is reviewed.');
  else r.data.forEach(function(a){
   var c=el('article','assess-card');
   c.appendChild(el('div','assess-meta',[(a.assessment_type||'practice').toUpperCase(),(a.duration_minutes||30)+' MINUTES',(a.attempts_allowed||1)+' ATTEMPT(S)'].join(' · ')));
   c.appendChild(el('h3','',a.title));if(a.description)c.appendChild(el('p','',a.description));
   var link=el('a','','Start assessment →');link.href='academic-assessment.html?id='+encodeURIComponent(a.id);c.appendChild(link);host.appendChild(c);
  });
  await loadHistory();
 }catch(e){console.error(e);empty(host,'The assessment catalogue could not be loaded. Please refresh.');}
}
function ready(){db=window.CV_SB;load();}
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){empty(host,'Academic service unavailable.');});if(window.CV_SB)ready();
})();