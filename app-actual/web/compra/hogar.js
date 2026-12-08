'use strict';
// A direct data channel carries the household records. Signalling stays in the invitation.
const peers=new Set();
let pendingPeer=null, pendingOffer=null;
function familyStatus(text){$('connection').textContent=text;}
function deliver(channel,record){
  if(channel.readyState==='open')channel.send(JSON.stringify(record));
}
function attach(peer,channel){
  peers.add(channel);
  channel.onopen=()=>{
    familyStatus('Hogar conectado. Se comparten las listas, las compras y el presupuesto mientras estas páginas estén abiertas.');
    for(const record of records.values())deliver(channel,record);
  };
  channel.onmessage=event=>{
    try{
      const record=JSON.parse(event.data);
      if(!merge(record))return;
      for(const other of peers)if(other!==channel)deliver(other,record);
      render();if(record.kind==='sale'||record.kind==='budget')guard(flush);
    }catch{familyStatus('Se ha recibido un cambio que no se pudo guardar.');}
  };
  channel.onclose=()=>{peers.delete(channel);familyStatus('Conexión cerrada. La copia de este dispositivo sigue disponible.');peer.close();};
}
addEventListener('shopping-change',e=>{for(const peer of peers)deliver(peer,e.detail);});
function connection(){
  const peer=new RTCPeerConnection({iceServers:[{urls:'stun:stun.l.google.com:19302'}]});
  peer.ondatachannel=e=>attach(peer,e.channel);
  peer.onconnectionstatechange=()=>{if(peer.connectionState==='failed')familyStatus('No se pudo conectar esta red. Prueba en la misma wifi o comparte la copia de la lista.');};
  return peer;
}
async function gather(peer,description){
  await peer.setLocalDescription(description);
  if(peer.iceGatheringState!=='complete')await new Promise(resolve=>{
    const finish=()=>{clearTimeout(timer);peer.removeEventListener('icegatheringstatechange',changed);resolve();};
    const changed=()=>{if(peer.iceGatheringState==='complete')finish();};
    const timer=setTimeout(finish,4500);peer.addEventListener('icegatheringstatechange',changed);
  });
  return btoa(JSON.stringify(peer.localDescription.toJSON()));
}
function received(type){
  let s;try{s=JSON.parse(atob($('remote').value.trim()));}catch{throw Error('El código recibido está incompleto.');}
  if(s.type!==type||typeof s.sdp!=='string')throw Error('El código no corresponde a este paso.');
  return s;
}
function familyButton(id,fn){$(id).onclick=()=>fn().catch(e=>familyStatus(e.message));}
familyButton('invite',async()=>{
  if(pendingOffer && pendingOffer.connectionState!=='connected')pendingOffer.close();
  pendingOffer=connection();attach(pendingOffer,pendingOffer.createDataChannel('sobremesa'));
  $('local').value=await gather(pendingOffer,await pendingOffer.createOffer());familyStatus('Envía tu invitación. Después pega el código de respuesta.');
});
familyButton('join',async()=>{
  const offer=received('offer');
  if(pendingPeer&&pendingPeer.connectionState!=='connected')pendingPeer.close();pendingPeer=connection();
  await pendingPeer.setRemoteDescription(offer);$('local').value=await gather(pendingPeer,await pendingPeer.createAnswer());
  familyStatus('Envía este código de respuesta a quien creó la invitación.');
});
familyButton('accept',async()=>{if(!pendingOffer)throw Error('Primero crea la invitación.');await pendingOffer.setRemoteDescription(received('answer'));familyStatus('Conectando el hogar…');});
familyButton('copyCode',async()=>{if(!$('local').value)throw Error('Primero genera un código.');await navigator.clipboard.writeText($('local').value);familyStatus('Código copiado.');});
