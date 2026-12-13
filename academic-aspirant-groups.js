(function(){
'use strict';
var db=null,user=null,items=[],host=document.getElementById('groupList'),status=document.getElementById('groupStatus'),search=document.getElementById('groupSearch'),filter=document.getElementById('groupType');
var labels={whatsapp:'WHATSAPP GROUP',study_circle:'STUDY CIRCLE',exam_prep:'EXAM PREPARATION',school_aspirants:'SCHOOL ASPIRANTS'};
function el(tag,cls,text){var n=document.createElement(tag);if(cls)n.className=cls;if(text!==undefined)n.textContent=text;return n}
function empty(title,detail){host.textContent='';var box=el('div','group-empty');box.appendChild(el('strong','',title));box.appendChild(el('p','',detail));host.appendChild(box)}
function safeHttps(value){try{var u=new URL(value);return u.protocol==='https:'?u.href:null}catch(_){return null}}
function render(){
 var term=(search.value||'').trim().toLowerCase(),kind=filter.value;
 var rows=items.filter(function(g){var inst=g.academic_institutions&&g.academic_institutions.name||'',exam=g.academic_exam_boards&&g.academic_exam_boards.name||'',tags=Array.isArray(g.tags)?g.tags.join(' '):'';var hay=[g.name,g.description,g.state_region,inst,exam,tags].join(' ').toLowerCase();return(kind==='all'||g.group_type===kind)&&(!term||hay.includes(term))});
 host.textContent='';
 if(!rows.length){empty(items.length?'No matching groups':'No verified groups published yet',items.length?'Try another school, exam or group type.':'The group directory is connected. Administrators will publish verified groups and their invite rules here.');status.textContent=items.length?'0 matching groups':'No published groups';return}
 status.textContent=rows.length+' verified group'+(rows.length===1?'':'s');
 rows.forEach(function(g){
  var card=el('article','group-card'),meta=el('div','group-meta');
  meta.appendChild(el('span','group-pill',labels[g.group_type]||'ASPIRANT GROUP'));
  if(g.is_official)meta.appendChild(el('span','group-pill','VERIFIED ORGANISER'));
  meta.appendChild(el('span','',g.state_region||'Nigeria'));
  card.appendChild(meta);card.appendChild(el('h2','',g.name));if(g.description)card.appendChild(el('p','',g.description));
  var school=g.academic_institutions&&g.academic_institutions.name,exam=g.academic_exam_boards&&g.academic_exam_boards.name;
  if(school||exam)card.appendChild(el('div','group-meta',(school||'')+(school&&exam?' · ':'')+(exam||'')));
  var req=g.request||{},button=el('button','group-action','Request to join');
  function setButton(label,disabled,handler){button.textContent=label;button.disabled=!!disabled;button.onclick=handler}
  if(!user){setButton('Sign in to request access',false,function(){location.href='login.html?next='+encodeURIComponent('academic-aspirant-groups.html')})}
  else if(g.request_required===false){
   var direct=safeHttps(g.invite_url);setButton(direct?'Join group':'Invite unavailable',!direct,function(){if(direct)window.open(direct,'_blank','noopener,noreferrer')});
  }else if(req.status==='pending'){
   setButton('Request pending · Cancel',false,async function(){button.disabled=true;try{var r=await db.from('academic_aspirant_group_requests').update({status:'cancelled'}).eq('id',req.id).eq('user_id',user.id);if(r.error)throw r.error;await load()}catch(e){status.textContent='Could not cancel request: '+e.message;button.disabled=false}});
  }else if(req.status==='approved'){
   var approved=safeHttps(g.invite_url);setButton(approved?'Open approved invite':'Invite link unavailable',!approved,function(){if(approved)window.open(approved,'_blank','noopener,noreferrer')});
  }else{
   setButton(req.status==='declined'?'Request again':'Request to join',false,async function(){button.disabled=true;try{var r=await db.from('academic_aspirant_group_requests').insert({group_id:g.id,user_id:user.id,message:''});if(r.error)throw r.error;await load()}catch(e){status.textContent='Could not send request: '+e.message;button.disabled=false}});
  }
  card.appendChild(button);host.appendChild(card);
 });
}
async function load(){
 db=window.CV_SB;if(!db){status.textContent='Academic service is not connected.';empty('Could not connect','Refresh the page after the account service has loaded.');return}
 try{
  status.textContent='Loading verified groups…';
  var session=await db.auth.getSession();user=session.data&&session.data.session&&session.data.session.user||null;
  var r=await db.from('academic_aspirant_groups').select('id,name,description,group_type,institution_id,exam_board_id,state_region,tags,is_official,request_required,academic_institutions(name),academic_exam_boards(name)').eq('published',true).eq('verification_status','verified').order('name').limit(100);
  if(r.error)throw r.error;items=r.data||[];
  if(user&&items.length){
   var q=await db.from('academic_aspirant_group_requests').select('id,group_id,status,requested_at').eq('user_id',user.id).order('requested_at',{ascending:false});if(q.error)throw q.error;
   var reqs={};(q.data||[]).forEach(function(x){if(!reqs[x.group_id])reqs[x.group_id]=x});
   var inviteIds=items.filter(function(g){return g.request_required===false||(reqs[g.id]&&reqs[g.id].status==='approved')}).map(function(g){return g.id});
   var invites={};if(inviteIds.length){var z=await db.from('academic_aspirant_group_invites').select('group_id,invite_url').in('group_id',inviteIds);if(z.error)throw z.error;(z.data||[]).forEach(function(x){invites[x.group_id]=x.invite_url})}
   items.forEach(function(g){g.request=reqs[g.id]||null;g.invite_url=invites[g.id]||''});
  }
  render();
 }catch(e){console.error('Aspirant group directory:',e);status.textContent='Could not load verified groups.';empty('Group directory unavailable','Please refresh and try again.')}
}
search.addEventListener('input',render);filter.addEventListener('change',render);document.addEventListener('cv-ready',load);document.addEventListener('cv-sdk-error',function(){status.textContent='Academic service unavailable.';empty('Group directory unavailable','CreatorVerse could not connect to Supabase.')});if(window.CV_SB)load();
})();