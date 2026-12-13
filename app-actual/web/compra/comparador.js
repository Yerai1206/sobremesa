'use strict';
const comparisonStores=['Lidl','Aldi','Mercadona','Consum','Carrefour'];
const marketKey=s=>String(s??'').normalize('NFD').replace(/[\u0300-\u036f]/g,'').trim().toLowerCase().replace(/\s+/g,' ');
function marketUnit(unit){
  return ({g:['kg',.001],kg:['kg',1],ml:['L',.001],l:['L',1],ud:['ud',1],unidades:['ud',1],envases:['envase',1]})[marketKey(unit)]??[unit,1];
}
function marketSettings(){
  const preferred=snapshot.preferredStores;
  return get('markets','home')??{stores:preferred?.length?preferred.slice(0,10):comparisonStores,travel:{},ownOnly:false};
}
function demoQuotes(){
  if(!example)return [];
  const products=[['Tomates',500,'g'],['Patatas',1,'kg'],['Cebollas',500,'g'],['Pechuga de pollo',600,'g'],['Leche',1,'L'],['Yogures',4,'unidades'],['Arroz',1,'kg']];
  const prices=[[450,400,300,1500,540,770,360],[425,415,315,1595,550,800,375],[465,425,320,1650,585,845,390],[480,440,335,1680,605,870,405],[495,455,350,1705,625,885,415]];
  return comparisonStores.flatMap((store,s)=>products.map(([name,size,unit],i)=>({store,name,size,unit,cents:prices[s][i],date:'2026-01-01',source:'Simulación',variant:'Marca propia de ejemplo',own:true})));
}
function priceHistory(){
  const quotes=[...demoQuotes(),...(snapshot.manualPrices??[]).map(p=>({store:p.store,name:p.ingredient,size:p.grams,unit:'g',cents:p.cents,date:p.date,variant:p.ingredient,source:'Precio del hogar',own:false}))];
  for(const entry of [...(snapshot.ledger??[]).filter(e=>e.type==='ticket'&&!e.shoppingId),...all('sale').map(r=>r.value)]){
    if(!entry.store)continue;
    for(const row of entry.rows??[]){
      const quantity=row.quantity??row.amount;
      if(!(quantity>0&&row.cents>0))continue;
      // Old receipts count packs; their weight and volume were never recorded.
      const unit=row.unit??'ud', discrete=marketUnit(unit)[0]==='ud'&&Number.isInteger(quantity);
      quotes.push({store:entry.store,name:row.name,unit,size:discrete?1:quantity,cents:discrete?row.cents/quantity:row.cents,date:entry.date,source:'Compra registrada',variant:row.name,own:false});
    }
  }
  return [...quotes,...all('quote').map(r=>r.value)].filter(q=>typeof q.name==='string'&&q.size>0&&q.cents>0&&q.date<=today());
}
function latestQuotes(history,asOf){
  const latest=new Map();
  for(const q of history){
    const [basis,factor]=marketUnit(q.unit);
    const key=JSON.stringify([marketKey(q.store),marketKey(q.name),marketKey(q.variant),basis,q.size*factor]);
    if(!latest.has(key)||latest.get(key).date<=q.date)latest.set(key,q);
  }
  return [...latest.values()].filter(q=>!q.end||q.end>=asOf);
}
function basketLines(records){
  const groups=new Map();
  for(const {value:r} of records){
    const [basis,factor]=marketUnit(r.unit),key=JSON.stringify([marketKey(r.name),basis]);
    if(!groups.has(key))groups.set(key,{name:r.name,basis,quantity:0});
    groups.get(key).quantity+=r.quantity*factor;
  }
  return [...groups.values()];
}
function quoteLine(line,store,quotes,ownOnly){
  let best=null;
  for(const q of quotes){
    const [basis,factor]=marketUnit(q.unit);
    if(marketKey(q.store)!==marketKey(store)||marketKey(q.name)!==marketKey(line.name)||basis!==line.basis||(ownOnly&&!q.own))continue;
    const packs=Math.ceil(line.quantity/(q.size*factor)-1e-10);
    const cents=Math.round(packs*q.cents);
    if(!best||cents<best.cents)best={q,packs,cents};
  }
  return best;
}
function compareMarkets(items,asOf=today()){
  const settings=marketSettings(),lines=basketLines(items),history=priceHistory().filter(q=>q.date<=asOf),quotes=latestQuotes(history,asOf);
  const stores=settings.stores.map(name=>{
    const picks=lines.map(l=>quoteLine(l,name,quotes,settings.ownOnly)),trip=settings.travel[name]||0;
    return {name,picks,trip,total:trip+picks.reduce((n,p)=>n+(p?.cents||0),0),complete:lines.length>0&&picks.every(Boolean)};
  });
  const full=stores.filter(s=>s.complete).sort((a,b)=>a.total-b.total);
  let best=null;
  // For a fixed set of stops, each product can use its cheapest available format.
  for(let mask=1;lines.length&&mask<(1<<stores.length);mask++){
    const stops=stores.filter((_,i)=>mask&(1<<i));
    const assigned=lines.map((_,i)=>stops.filter(s=>s.picks[i]).sort((a,b)=>a.picks[i].cents-b.picks[i].cents)[0]);
    if(assigned.some(s=>!s))continue;
    const used=[...new Set(assigned)];
    const total=used.reduce((n,s)=>n+s.trip,0)+assigned.reduce((n,s,i)=>n+s.picks[i].cents,0);
    if(!best||total<best.total||(total===best.total&&used.length<best.used.length))best={total,assigned,used};
  }
  return {lines,stores,full,best,history};
}
function savingsReference(checked,asOf=today()){
  if(!checked.length)return null;
  const base=compareMarkets(checked,asOf).full.at(-1);
  return base?{store:base.name,cents:base.total,date:asOf}:null;
}
async function configureMarkets(){
  const settings=marketSettings();
  const choices=[...new Set([...comparisonStores,...settings.stores,...priceHistory().map(q=>q.store)])];
  const data=await edit('Supermercados habituales',[
    {id:'stores',label:'Establecimientos separados por comas',value:settings.stores.join(', ')},
    {id:'brands',label:'Productos equivalentes',options:settings.ownOnly?['Solo marcas blancas','Todas las marcas']:['Todas las marcas','Solo marcas blancas']}],'Continuar');
  if(!data)return;
  const names=[...new Set(data.stores.split(',').map(marketKey).filter(Boolean))].map(k=>choices.find(s=>marketKey(s)===k)??data.stores.split(',').find(s=>marketKey(s)===k).trim());
  if(!names.length||names.length>10)throw Error('Selecciona de uno a diez supermercados.');
  const travel=await edit('Coste por visita',names.map((s,i)=>({id:'s'+i,label:s+' · ida y vuelta (€)',type:'number',step:'.01',value:(settings.travel[s]||0)/100})));
  if(!travel)return;
  put('markets','home',{stores:names,travel:Object.fromEntries(names.map((s,i)=>[s,Math.round(Number(travel['s'+i])*100)])),ownOnly:data.brands==='Solo marcas blancas'});
  render();
}
async function recordMarketPrice(){
  const names=[...new Set(rows().map(r=>r.value.name))],settings=marketSettings();
  const data=await edit('Registrar precio de un formato',[
    {id:'name',label:'Producto equivalente de la lista',...(names.length?{options:names}:{})},
    {id:'store',label:'Supermercado',options:settings.stores},
    {id:'variant',label:'Marca y nombre del envase'},
    {id:'own',label:'Tipo de marca',options:['Marca comercial o sin identificar','Marca blanca']},
    {id:'size',label:'Contenido de un envase',type:'number',min:'.001',value:1},
    {id:'unit',label:'Unidad del contenido',options:['ud','g','kg','ml','L','envases']},
    {id:'price',label:'Precio del envase (€)',type:'number',min:'.01',step:'.01'},
    {id:'date',label:'Fecha observada',type:'date',value:today()},
    {id:'regular',label:'Precio habitual del mismo formato (€), si figura en la oferta',type:'number',step:'.01',optional:true},
    {id:'end',label:'Fin de la oferta, si figura',type:'date',optional:true}]);
  if(!data)return;
  if(data.date>today()||(data.end&&data.end<data.date)||!data.variant.trim()||!data.name.trim())throw Error('Comprueba el producto y las fechas.');
  put('quote',crypto.randomUUID(),{name:data.name.trim(),store:data.store,variant:data.variant.trim(),size:Number(data.size),unit:data.unit,cents:Math.round(Number(data.price)*100),regular:Math.round(Number(data.regular)*100),end:data.end,date:data.date,source:'Manual',own:data.own==='Marca blanca'});
  render();say('Precio guardado en el historial.');
}
function priceDescription(q){
  const [basis,factor]=marketUnit(q.unit);
  const offer=q.regular>q.cents?' · oferta registrada, antes '+money(q.regular)+(q.end?' hasta '+q.end:''):'';
  return q.variant+' · '+number(q.size)+' '+q.unit+' · '+money(q.cents)+' · '+money(q.cents/(q.size*factor))+'/'+basis+(q.own?' · marca blanca':'')+offer+' · '+q.source+' · '+q.date;
}
function renderComparison(){
  $('compareSource').textContent=example?'Simulación de una misma cesta con precios ficticios.':'Lista «'+get('list',active).name+'». Estimación con precios manuales y de compras registradas; comprueba la fecha de cada formato.';
  const {lines,stores,full,best,history}=compareMarkets(rows()),box=$('comparison');box.replaceChildren();
  if(!lines.length)box.append(el('p','Añade productos a la lista para comparar tu cesta.'));
  else {
    for(const s of [...full,...stores.filter(s=>!s.complete)]){
      const detail=el('details'),label=s.complete?money(s.total)+(s.total===full[0].total?' · Más barato':''):'Faltan '+s.picks.filter(p=>!p).length+' precios';
      detail.append(el('summary',s.name+' · '+label));
      s.picks.forEach((p,i)=>detail.append(el('p',lines[i].name+' · '+(p?p.packs+' × '+priceDescription(p.q)+' → '+money(p.cents):'Sin formato equivalente con precio'))));
      detail.append(el('p','Desplazamiento · '+money(s.trip)));box.append(detail);
    }
    if(full.length>1)box.append(el('h3','Diferencia entre cestas · '+money(full.at(-1).total-full[0].total)));
    if(full.length)box.append(el('p','Una sola parada · '+full.filter(s=>s.total===full[0].total).map(s=>s.name).join(' / ')+' · '+money(full[0].total)));
    if(best&&best.used.length>1){
      box.append(el('h3','Compra repartida · '+money(best.total)));
      for(const s of best.used)box.append(el('p',s.name+' · '+lines.filter((_,i)=>best.assigned[i]===s).map(l=>l.name).join(', ')+' · viaje '+money(s.trip)));
      if(full.length)box.append(el('p','Ahorro estimado frente a una sola parada · '+money(full[0].total-best.total)));
    }else if(best)box.append(el('p','Repartir la compra no reduce el total con los desplazamientos indicados.'));
    else box.append(el('p','Faltan precios para cubrir toda la lista.'));
  }
  const log=$('priceHistory');log.replaceChildren();
  for(const q of [...history].sort((a,b)=>b.date.localeCompare(a.date)))log.append(el('p',q.store+' · '+q.name+' · '+priceDescription(q)));
  if(!history.length)log.append(el('p','Todavía no hay precios registrados.'));
  const saved=$('savedMoney');saved.replaceChildren(el('h2','Ahorro en compras confirmadas'));
  const sales=all('sale').map(r=>r.value).filter(s=>s.reference);
  for(const s of sales){
    const diff=s.reference.cents-s.cents-(s.travel||0);
    saved.append(el('p',s.date+' · '+s.store+' · '+money(Math.abs(diff))+(diff>=0?' de ahorro':' de sobrecoste')+' frente a la cesta registrada en '+s.reference.store+' ('+money(s.reference.cents)+' con viaje).'));
  }
  if(!sales.length)saved.append(el('p','Al confirmar una compra con una cesta de referencia completa, aquí verás la diferencia frente al importe pagado, incluido el viaje.'));
}
