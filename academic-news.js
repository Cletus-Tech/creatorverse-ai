(function(){
'use strict';
var db=null,host=document.getElementById('newsList'),status=document.getElementById('newsStatus'),search=document.getElementById('newsSearch'),filter=document.getElementById('newsType'),items=[],channel=null,started=false;
var labels={admission:'ADMISSIONS',exam_update:'EXAM UPDATE',institution_news:'UNIVERSITY NEWS',scholarship:'SCHOLARSHIP',deadline:'DEADLINE',general:'ACADEMIC NEWS'};
function el(tag,cls,value){var n=document.createElement(tag);if(cls)n.className=cls;if(value!==undefined)n.textContent=value;return n;}
function safeUrl(value){try{var u=new URL(value);return ['https:','http:'].includes(u.protocol)?u.href:null;}catch(_){return null;}}
function date(value){if(!value)return 'Date not recorded';var d=new Date(value);return Number.isNaN(d.getTime())?'Date not recorded':d.toLocaleDateString('en-NG',{day:'2-digit',month:'short',year:'numeric'});}
function empty(title,detail){host.textContent='';var box=el('div','news-empty');box.appendChild(el('strong','',title));box.appendChild(el('p','',detail));host.appendChild(box);}
function render(){
 var term=(search.value||'').trim().toLowerCase(),kind=filter.value;
 var rows=items.filter(function(r){
  var tags=Array.isArray(r.tags)?r.tags.join(' '):'';
  var inst=r.academic_institutions&&r.academic_institutions.name||'',board=r.academic_exam_boards&&r.academic_exam_boards.name||'';
  var hay=[r.title,r.summary,r.body,r.source_name,r.state_region,tags,inst,board].join(' ').toLowerCase();
  return (kind==='all'||r.news_type===kind)&&(!term||hay.includes(term));
 });
 host.textContent='';
 if(!rows.length){empty(items.length?'No matching updates':'No verified updates published yet',items.length?'Try another search term or category.':'The news service is connected. Updates will appear here after an administrator verifies an official source and publishes the notice.');status.textContent=items.length?'0 matching updates':'No published updates';return;}
 status.textContent=rows.length+' verified update'+(rows.length===1?'':'s');
 rows.forEach(function(r){
  var card=el('article','news-card'),meta=el('div','news-meta');
  meta.appendChild(el('span','news-pill',labels[r.news_type]||'ACADEMIC NEWS'));
  if(r.is_pinned)meta.appendChild(el('span','news-pill','PINNED'));
  meta.appendChild(el('span','',date(r.published_at)));
  var inst=r.academic_institutions&&r.academic_institutions.name,board=r.academic_exam_boards&&r.academic_exam_boards.name;
  if(inst||board)meta.appendChild(el('span','',(inst||board)));
  card.appendChild(meta);
  var imageUrl=safeUrl(r.image_url||'');
  if(imageUrl){var img=el('img');img.src=imageUrl;img.alt='';img.loading='lazy';card.appendChild(img);}
  card.appendChild(el('h2','',r.title));
  card.appendChild(el('p','',r.summary));
  if(r.body){var details=el('details',''),summary=el('summary','','Read full update');details.appendChild(summary);details.appendChild(el('p','',r.body));card.appendChild(details);}
  var source=el('div','news-meta');source.appendChild(el('span','',(r.source_name||'Official source')));
  card.appendChild(source);
  var url=safeUrl(r.source_url||'');
  if(url){var a=el('a','news-source','Open official source ↗');a.href=url;a.target='_blank';a.rel='noopener noreferrer';card.appendChild(a);}
  host.appendChild(card);
 });
}
async function load(){
 db=window.CV_SB;
 if(!db){status.textContent='Academic service is not connected.';empty('Could not connect','Refresh the page after the account service has loaded.');return;}
 try{
  status.textContent='Loading verified updates…';
  var universityVerified=false;var session=await db.auth.getSession(),user=session.data&&session.data.session&&session.data.session.user;if(user){var p=await db.from('academic_student_profiles').select('verification_status,profile_completed,student_status').eq('user_id',user.id).maybeSingle();universityVerified=!!p.data&&p.data.verification_status==='verified'&&p.data.profile_completed===true&&p.data.student_status==='current';}
  var audienceFilter=universityVerified?'audience.eq.all,audience.eq.prevarsity,audience.eq.university':'audience.eq.all,audience.eq.prevarsity';
  var r=await db.from('academic_news').select('id,title,summary,body,news_type,audience,source_name,source_url,image_url,tags,published_at,is_pinned,academic_institutions(name),academic_exam_boards(name)')
   .eq('published',true).eq('verification_status','verified').or(audienceFilter)
   .order('is_pinned',{ascending:false}).order('published_at',{ascending:false}).limit(40);
  if(r.error)throw r.error;items=r.data||[];render();
 }catch(e){console.error('Academic news feed:',e);status.textContent='Could not load verified updates.';empty('News service unavailable','Please refresh and try again.');}
}
search.addEventListener('input',render);filter.addEventListener('change',render);
function ready(){if(started)return;started=true;db=window.CV_SB;if(!db)return;load();channel=db.channel('academic-news-web-feed').on('postgres_changes',{event:'*',schema:'public',table:'academic_news'},function(){load();}).subscribe();}
document.addEventListener('cv-ready',ready);document.addEventListener('cv-sdk-error',function(){status.textContent='Academic service unavailable.';empty('News service unavailable','CreatorVerse could not connect to Supabase.');});
if(window.CV_SB)ready();
window.addEventListener('beforeunload',function(){if(channel)db.removeChannel(channel);});
})();