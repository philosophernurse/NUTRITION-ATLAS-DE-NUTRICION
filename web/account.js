'use strict';
/* Account security: do not put passwords, CSRF tokens, or backup codes in URLs, logs, storage or analytics. */
(() => {
  const $ = id => document.getElementById(id);
  const clear = () => { $('password').value=''; $('otp').value=''; };
  let csrf = null;
  async function loadSession(){
    try {
      const res=await fetch('/api/auth/me',{credentials:'same-origin',cache:'no-store',headers:{'Accept':'application/json'}});
      if(!res.ok)throw new Error('Not signed in');
      const data=await res.json();
      if(!data.csrf || !data.email)throw new Error('Session missing required details');
      csrf=data.csrf;
      $('accountEmail').textContent=data.email;
      $('signedIn').hidden=false;
    }catch(e){
      $('signedOut').hidden=false;
    }finally{
      $('loading').hidden=true;
    }
  }
  $('codesForm').addEventListener('submit',async event=>{
    event.preventDefault();
    if(!csrf){$('result').textContent='Please sign in again / Vuelva a iniciar sesión';return;}
    const button=$('generateBtn');button.disabled=true;
    $('result').textContent='Checking password and authenticator… / Verificando credenciales…';
    $('codes').textContent='';$('codesBox').hidden=true;
    try{
      const res=await fetch('/api/auth/recovery/codes/generate',{
        method:'POST',credentials:'same-origin',cache:'no-store',
        headers:{'Content-Type':'application/json','Accept':'application/json','X-CSRF-Token':csrf},
        body:JSON.stringify({password:$('password').value,otp:$('otp').value})
      });
      const data=await res.json().catch(()=>({detail:'Request failed'}));
      if(!res.ok)throw new Error(typeof data.detail==='string'?data.detail:'Request failed');
      if(!Array.isArray(data.codes)||data.codes.length!==10)throw new Error('Unable to confirm recovery code generation');
      $('codes').textContent=data.codes.join('\n');
      $('codesBox').hidden=false;
      $('result').textContent='10 one-time codes created. Save now; this list will not be displayed again. / Guárdelos ahora.';
    }catch(e){
      $('result').textContent=e.message;
    }finally{clear();button.disabled=false;}
  });
  $('hideCodes').addEventListener('click',()=>{
    $('codes').textContent='';$('codesBox').hidden=true;
    $('result').textContent='Codes hidden. Regenerating will invalidate the previously generated set. / Códigos ocultos.';
  });
  window.addEventListener('pagehide',()=>{$('codes').textContent='';clear();});
  loadSession();
})();