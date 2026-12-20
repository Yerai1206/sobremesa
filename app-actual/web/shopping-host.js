window.sobremesaShopping = (snapshot, command) => new Promise(resolve => {
  const panel = document.createElement('dialog');
  panel.setAttribute('aria-label','Listas y presupuesto');
  panel.style.cssText='padding:0;border:0;width:100vw;max-width:100vw;height:100dvh;max-height:100dvh;margin:0';
  const frame=document.createElement('iframe');
  frame.dataset.accountScope=JSON.parse(snapshot).accountScope;
  frame.title='Listas y presupuesto'; frame.src=new URL('compra/',document.baseURI);
  frame.style.cssText='width:100%;height:100%;border:0;display:block';
  frame.allow='clipboard-read; clipboard-write';
  let queue=Promise.resolve();
  function receive(event){
    if(event.source!==frame.contentWindow || event.origin!==location.origin) return;
    const m=event.data;
    const send=(data)=>frame.contentWindow?.postMessage(data,location.origin);
    if(m?.type==='shopping-ready') send({type:'shopping-init',snapshot:JSON.parse(snapshot)});
    if(m?.type==='shopping-close') panel.close();
    if(m?.type==='shopping-command') queue=queue.then(async()=>{
      try{send({type:'shopping-result',id:m.id,...JSON.parse(await command(JSON.stringify(m.command)))});}
      catch{send({type:'shopping-result',id:m.id,error:'No se pudo guardar.'});}
    });
  }
  window.addEventListener('message',receive);
  panel.addEventListener('close',()=>{window.removeEventListener('message',receive);panel.remove();resolve();},{once:true});
  document.body.append(panel);panel.append(frame);panel.showModal();
});
