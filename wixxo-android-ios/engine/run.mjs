// Wixxo Viral Engine: μόνο από πηγές με άδεια χρήσης μέσω επίσημου API
import {createClient} from '@supabase/supabase-js';
const {SUPABASE_URL,SUPABASE_SERVICE_KEY,PEXELS_KEY}=process.env;
const db=createClient(SUPABASE_URL,SUPABASE_SERVICE_KEY,{auth:{persistSession:false}});
const BOTS=['giorgos_ai','maria_ai','alex_ai','nick_ai'];
const ok=r=>{if(r.error)throw r.error;return r.data};
const json=async(u,h={})=>{const r=await fetch(u,{headers:h});if(!r.ok)throw new Error(r.status+' '+u);return r.json()};

async function pexels(){const h={Authorization:PEXELS_KEY};
 const v=await json('https://api.pexels.com/v1/videos/popular?per_page=40',h);
 const p=await json('https://api.pexels.com/v1/curated?per_page=40',h);
 return [...v.videos.map(x=>({type:'video',source:x.url,credit:`${x.user.name} / Pexels`,
   file:x.video_files.filter(f=>f.file_type==='video/mp4'&&f.width<=1080).sort((a,b)=>b.width-a.width)[0]?.link})),
  ...p.photos.map(x=>({type:'image',source:x.url,credit:`${x.photographer} / Pexels`,file:x.src.large}))];}

async function openverse(){const d=await json('https://api.openverse.org/v1/images/?q=nature&license=cc0,pdm&page_size=20');
 return d.results.map(x=>({type:'image',source:x.foreign_landing_url,credit:`${x.creator||'άγνωστος'} / ${x.license.toUpperCase()}`,file:x.url}));}

async function botId(name){
 const found=ok(await db.from('profiles').select('id,is_bot').eq('username',name).maybeSingle());
 if(found){if(!found.is_bot)throw new Error(name+': το όνομα το έχει πραγματικός χρήστης');return found.id}
 const u=ok(await db.auth.admin.createUser({email:`${name}@bots.wixxo.invalid`,password:crypto.randomUUID(),email_confirm:true,user_metadata:{username:name}})).user;
 ok(await db.from('profiles').update({is_bot:true,bio:'Αυτόματος λογαριασμός AI'}).eq('id',u.id));return u.id}

const items=[];
for(const src of [pexels,openverse]){try{items.push(...await src())}catch(e){console.error(e.message)}}
let posted=0;
for(const it of items.sort(()=>Math.random()-.5)){
 if(posted===4)break;
 if(!it.file||!it.source)continue;
 if(ok(await db.from('posts').select('id').eq('source_url',it.source)).length)continue;
 try{
  const user_id=await botId(BOTS[posted]);
  const r=await fetch(it.file);const mime=r.headers.get('content-type')||'';
  if(!r.ok||!/^(image\/(jpeg|png|webp)|video\/mp4)/.test(mime))continue;
  const buf=await r.arrayBuffer();if(buf.byteLength>30e6)continue;
  const path=`${user_id}/${Date.now()}.${mime.split('/')[1].split(';')[0]}`;
  ok(await db.storage.from('media').upload(path,buf,{contentType:mime}));
  ok(await db.from('posts').insert({user_id,media_type:it.type,source_url:it.source,credit:it.credit,
   media_url:db.storage.from('media').getPublicUrl(path).data.publicUrl,body:''}));
  posted++;
 }catch(e){console.error(e.message)}
}
console.log('Ανέβηκαν',posted);if(!posted)process.exit(1);
