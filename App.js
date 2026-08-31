const SUPABASE_URL = 'https://mqtdycrejtvsniicaoer.supabase.co';
const SUPABASE_ANON_KEY = 'sb_publishable_EqDNQYvwajT9ZQ1xvIacuQ_hzS3hI3H';

const sb = supabase.createClient(SUPABASE_URL, SUPABASE_ANON_KEY);
let app=document.getElementById('app');
let me=null;
const esc=s=>String(s??"").replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
function shell(content){app.innerHTML=`<header><b>CoachOS</b><button id="logout" class="ghost">Cerrar sesión</button></header><main>${content}</main>`;
document.getElementById('logout').onclick=()=>sb.auth.signOut();}
function login(){app.innerHTML=`<div class="auth"><div class="card"><div class="logo">COACH<span>OS</span></div><h1>Tu plataforma de entrenamiento</h1><div class="tabs"><button id="showLogin">Entrar</button><button id="showSignup" class="ghost">Crear cuenta</button></div><div id="authform"></div></div></div>`;
renderLogin();document.getElementById('showLogin').onclick=renderLogin;
document.getElementById('showSignup').onclick=renderSignup;}
function renderLogin(){document.getElementById('authform').innerHTML=`<form id="f"><label>Email<input type="email" id="email" required></label><label>Contraseña<input type="password" id="pass" required></label><button>Entrar</button><p id="msg"></p></form>`;
document.getElementById('f').onsubmit=async e=>{e.preventDefault();let{error}=await sb.auth.signInWithPassword({email:email.value,password:pass.value});msg.textContent=error?.message||'Entrando...';};}
function renderSignup(){document.getElementById('authform').innerHTML=`<form id="f"><label>Nombre<input id="name" required></label><label>Email<input type="email" id="email" required></label><label>Contraseña<input type="password" id="pass" minlength="6" required></label><label>Código de acceso<input id="code" placeholder="CLIENT-DEMO-001" required></label><button>Crear cuenta</button><p id="msg"></p></form>`;document.getElementById('f').onsubmit=async e=>{e.preventDefault();let{data,error}=await sb.auth.signUp({email:email.value,password:pass.value,options:{data:{full_name:name.value}}});if(error){msg.textContent=error.message;return;}if(data.session){let r=await sb.rpc('redeem_access_code',{p_code:code.value});msg.textContent=r.error?.message||'Cuenta creada';};}}
async function load(){const{data}=await sb.auth.getSession();if(!data.session){login();return;}
const p=await sb.from('profiles').select('*').eq('id',data.session.user.id).single();if(p.error){await sb.auth.signOut();login();return;}me=p.data;dashboard();}
async function dashboard(){if(me.role==='admin') return admin(); if(me.role==='trainer') return trainer(); return client();}
function nav(title,body){shell(`<section class="top"><div><small>COACHOS</small><h1>${title}</h1></div></section>${body}`);}
async function client(){let trainers=await sb.from('profiles').select('id, full_name, bio, especialidad').eq('role','trainer').order('full_name');
nav('Tu Entrenador',`<p class="muted">Todavía no tienes un plan asignado.</p>`);}
load();
