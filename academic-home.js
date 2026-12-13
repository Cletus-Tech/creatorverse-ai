(function(){'use strict';
var db=null,status=document.getElementById('academicHomeStatus'),admin=document.getElementById('academicAdminLink');
var greeting=document.getElementById('eduGreeting'),avatar=document.getElementById('eduAvatar');
var search=document.getElementById('eduSearch'),searchInput=document.getElementById('eduSearchInput');
function routeSearch(value){var q=(value||'').trim();if(!q){location.href='academic-library.html';return;}location.href='academic-library.html?q='+encodeURIComponent(q);}
if(search)search.addEventListener('submit',function(e){e.preventDefault();routeSearch(searchInput?searchInput.value:'');});
async function ready(){db=window.CV_SB;if(!db)return;try{
 var s=await db.auth.getUser(),u=s.data&&s.data.user;
 if(!u){if(status)status.textContent='Sign in to sync your courses, study planner and academic progress.';return;}
 var p=await db.from('profiles').select('full_name,role,avatar_url').eq('id',u.id).maybeSingle();
 var name=(p.data&&p.data.full_name||'Student').trim().split(/\\s+/)[0]||'Student';
 if(greeting)greeting.textContent='Hi, '+name+'! 👋';
 if(avatar)avatar.textContent=name.charAt(0).toUpperCase();
 if(p.data&&['admin','super_admin'].includes(p.data.role)&&admin)admin.hidden=false;
 if(status)status.textContent='Your academic workspace is connected. Your courses and learning activity will appear as you use the portal.';
 }catch(e){console.warn('Academic home could not load profile:',e);if(status)status.textContent='Some account features need you to sign in again.';}}
 document.addEventListener('cv-ready',ready);if(window.CV_SB)ready();
})();