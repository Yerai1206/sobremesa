// Run after flutter build web. Each release has its own complete static cache.
import {createHash} from 'node:crypto';
import {readdir,readFile,writeFile} from 'node:fs/promises';
const root=new URL('../build/web/',import.meta.url);
const boot=new URL('flutter_bootstrap.js',root);
const source=await readFile(boot,'utf8');
if(!source.includes('offline-worker.js'))await writeFile(boot,source+"\nif('serviceWorker' in navigator)navigator.serviceWorker.register(new URL('offline-worker.js',document.baseURI)).catch(()=>{});\n");
const assets=[];
async function visit(dir=''){
 for(const entry of await readdir(new URL(dir,root),{withFileTypes:true})){
 const name=dir+entry.name;
 if(name==='conoce')continue;
 if(entry.isDirectory()){await visit(name+'/');continue;}
 if(name.startsWith('.')||name.endsWith('.symbols')||name.endsWith('.mp4')||['offline-worker.js','flutter_service_worker.js'].includes(name))continue;
 if(name.startsWith('canvaskit/')&&!/canvaskit\.(js|wasm)$/.test(name))continue;
 assets.push(name);
 }}
await visit();
assets.sort();
const hash=createHash('sha256');
for(const asset of assets){hash.update(asset);hash.update(await readFile(new URL(asset,root)));}
const version=hash.digest('hex').slice(0,20);
await writeFile(new URL('offline-worker.js',root),`
const prefix='sobremesa-static:'+self.registration.scope+':';
const release=prefix+${JSON.stringify(version)};
const urls=${JSON.stringify(assets)}.map(p=>new URL(p,self.registration.scope).href);
const known=new Set(urls);
self.addEventListener('install',event=>event.waitUntil((async()=>{
 const cache=await caches.open(release);
 try{await cache.addAll(urls.map(url=>new Request(url,{cache:'reload'})));}
 catch(error){await caches.delete(release);throw error;}
})()));
self.addEventListener('activate',event=>event.waitUntil((async()=>{
 for(const key of await caches.keys())if(key.startsWith(prefix)&&key!==release)await caches.delete(key);
 await self.clients.claim();
})()));
self.addEventListener('fetch',event=>{
 if(event.request.method!=='GET')return;
 const url=new URL(event.request.url),scope=new URL(self.registration.scope);
 if(url.origin!==scope.origin||!url.pathname.startsWith(scope.pathname))return;
 url.search='';url.hash='';
 if(url.pathname===scope.pathname)url.pathname+='index.html';
 if(known.has(url.href))event.respondWith(caches.open(release).then(async cache=>(await cache.match(url.href))||fetch(event.request)));
});
`);
console.log('Recursos disponibles sin conexión:',assets.length);
