// Usage: BROWSER_PATH=/path/to/chrome node tool/test_offline.mjs
import {createServer} from 'node:http';
import {spawn} from 'node:child_process';
import {once} from 'node:events';
import {join,extname,resolve,sep} from 'node:path';
import {readFile,mkdtemp,rm} from 'node:fs/promises';
import {tmpdir} from 'node:os';
import {fileURLToPath} from 'node:url';
import {setTimeout as delay} from 'node:timers/promises';
const root=fileURLToPath(new URL('../build/web/',import.meta.url));
const mount=(await readFile(join(root,'index.html'),'utf8')).match(/<base href="([^"]*)"/)?.[1]||'/';
const types={'.wasm':'application/wasm','.js':'application/javascript','.html':'text/html','.json':'application/json','.css':'text/css'};
const server=createServer(async(req,res)=>{
 const route=new URL(req.url,'http://localhost').pathname;
 if(!route.startsWith(mount)){res.writeHead(404).end();return;}
 const file=resolve(root,decodeURIComponent(route.slice(mount.length)||'index.html'));
 if(!file.startsWith(resolve(root)+sep)){res.writeHead(404).end();return;}
 try{const bytes=await readFile(file);res.writeHead(200,{'Content-Type':types[extname(file)]||'application/octet-stream'}).end(bytes);}
 catch{res.writeHead(404).end();}
});
await new Promise(r=>server.listen(0,'127.0.0.1',r));
const profile=await mkdtemp(join(tmpdir(),'sobremesa-offline-'));
const browser=spawn(process.env.BROWSER_PATH||'chromium',['--headless','--disable-gpu','--no-first-run','--disable-extensions','--remote-debugging-port=0','--user-data-dir='+profile,'about:blank'],{stdio:'ignore',windowsHide:true});
let spawnError;browser.on('error',e=>spawnError=e);
let socket;
try{
 let port;
 for(let i=0;i<150&&!port;i++){if(spawnError)throw spawnError;try{port=(await readFile(join(profile,'DevToolsActivePort'),'utf8')).split(/\r?\n/)[0];}catch{await delay(100);}}
 if(!port)throw Error('El navegador no abrió DevTools');
 const pages=await (await fetch('http://127.0.0.1:'+port+'/json/list')).json();
 socket=new WebSocket(pages.find(p=>p.type==='page').webSocketDebuggerUrl);
 await once(socket,'open');
 let id=0;const pending=new Map();
 socket.onmessage=({data})=>{const message=JSON.parse(data);if(pending.has(message.id)){pending.get(message.id)(message);pending.delete(message.id);}};
 async function call(method,params={}){
 const seq=++id;
 const reply=new Promise(r=>pending.set(seq,r));socket.send(JSON.stringify({id:seq,method,params}));
 const result=await reply;if(result.error)throw Error(result.error.message);return result.result;
 }
 async function waitFor(expression){
 for(let i=0;i<240;i++){const r=await call('Runtime.evaluate',{expression,returnByValue:true});if(r.result?.value)return;await delay(250);}
 throw Error('Tiempo agotado: '+expression);
 }
 const url='http://127.0.0.1:'+server.address().port+mount;
 await call('Network.enable');await call('Page.navigate',{url});
 await waitFor('navigator.serviceWorker?.controller && !!document.querySelector("flutter-view")');
 await call('Network.emulateNetworkConditions',{offline:true,latency:0,downloadThroughput:0,uploadThroughput:0});
 await call('Network.setCacheDisabled',{cacheDisabled:true});
 await call('Page.navigate',{url:'about:blank'});await waitFor('location.href==="about:blank"');
 await call('Page.navigate',{url});
 await waitFor('location.pathname==='+JSON.stringify(mount)+' && !!document.querySelector("flutter-view")');
 console.log('Flutter arrancó sin red desde la ruta de publicación.');
}finally{
 socket?.close();browser.kill();server.closeAllConnections();server.close();
 if(browser.exitCode===null&&!spawnError)await Promise.race([once(browser,'exit'),delay(3000)]);
 await rm(profile,{recursive:true,force:true,maxRetries:5,retryDelay:300});
}
