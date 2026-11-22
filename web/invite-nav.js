'use strict';
(()=>{
let active=false;
async function refresh(){if(active)return;active=true;try{const r=await fetch('/api/auth/me',{credentials:'same-origin',headers:{Accept:'application/json'}});const user=r.ok?await r.json():null;let link=document.getElementById('inviteAdminLink');if(user?.role==='admin'){if(!link){link=document.createElement('a');link.id='inviteAdminLink';link.href='/admin/invitations';link.className='staff-invitation-link';const parent=document.querySelector('.topbar-right')||document.querySelector('.topactions');if(parent)parent.prepend(link);}link.textContent=document.documentElement.lang==='es'?'Invitar usuarios':'Invite users';link.hidden=false;}else if(link)link.hidden=true;}catch{}finally{active=false;}}
const workspace=document.getElementById('workspace');if(workspace)new MutationObserver(refresh).observe(workspace,{attributes:true,attributeFilter:['class']});new MutationObserver(()=>{const link=document.getElementById('inviteAdminLink');if(link)link.textContent=document.documentElement.lang==='es'?'Invitar usuarios':'Invite users';}).observe(document.documentElement,{attributes:true,attributeFilter:['lang']});refresh();
})();
