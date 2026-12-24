'use strict';
const $=id=>document.getElementById(id);
const money=c=>new Intl.NumberFormat('es-ES',{style:'currency',currency:'EUR'}).format(c/100);
const number=n=>new Intl.NumberFormat('es-ES',{maximumFractionDigits:2}).format(n);
const day=d=>[d.getFullYear(),String(d.getMonth()+1).padStart(2,'0'),String(d.getDate()).padStart(2,'0')].join('-');
const today=()=>day(new Date());
const example=new URLSearchParams(location.search).has('ejemplo');
// Example records live only in this page, including its initial budget.
const scope=window.frameElement?.dataset.accountScope;
if(!example && !scope){location.replace('../');throw new Error('Inicia sesión');}
const shopStorage={
  getItem:k=>example?null:localStorage.getItem(scope+k),
  setItem:(k,v)=>{if(!example)localStorage.setItem(scope+k,v);}
};
const prefix='sobremesa.compra.v1:';
const device=shopStorage.getItem('sobremesa.compra.device')||crypto.randomUUID();
shopStorage.setItem('sobremesa.compra.device',device);
const records=new Map();
let clock=0, active=shopStorage.getItem('sobremesa.compra.selected')||'weekly', tab=new URLSearchParams(location.search).has('comparador')?'compare':'list', busy=false;
let snapshot=JSON.parse(shopStorage.getItem('sobremesa.compra.context')||'{}');
const calls=new Map();
const writer=crypto.randomUUID();
const key=(kind,id)=>kind+':'+id;
function validRecord(r){
  return r && ['list','row','budget','sale','stats','quote','markets'].includes(r.kind) && typeof r.id==='string' && r.id.length<=250 &&
    Number.isSafeInteger(r.rev) && r.rev>=0 && typeof r.author==='string' && r.value && typeof r.value==='object';
}
function merge(r,persist=true){
  if(!validRecord(r))return false;
  const k=key(r.kind,r.id),old=records.get(k);
  if(old && (old.rev>r.rev || (old.rev===r.rev && old.author>=r.author)))return false;
  if(persist)shopStorage.setItem(prefix+k,JSON.stringify(r));
  records.set(k,r);clock=Math.max(clock,r.rev);return true;
}
for(const k of Object.keys(localStorage).filter(k=>!example && k.startsWith(scope+prefix)).map(k=>k.slice(scope.length)))merge(JSON.parse(shopStorage.getItem(k)),false);
function put(kind,id,value){
  const r={kind,id,value,rev:clock+1,author:writer};merge(r);
  window.dispatchEvent(new CustomEvent('shopping-change',{detail:r}));
}
window.addEventListener('storage',e=>{if(!example&&e.key?.startsWith(scope+prefix)&&e.newValue&&merge(JSON.parse(e.newValue),false))render();});
const get=(kind,id)=>records.get(key(kind,id))?.value;
const all=kind=>Array.from(records.values()).filter(r=>r.kind===kind&&!r.value.deleted);
if(!get('list','weekly'))put('list','weekly',{name:'Compra semanal'});
function rows(){return all('row').filter(r=>r.value.list===active&&!purchased().has(r.id));}
function purchased(){return new Set(all('sale').flatMap(r=>r.value.items||[]));}
function say(s){$('status').textContent=s;}
function el(tag,text){const n=document.createElement(tag);if(text!=null)n.textContent=text;return n;}
function button(text,fn){const b=el('button',text);b.type='button';b.onclick=()=>guard(fn);return b;}
function guard(fn){return Promise.resolve().then(fn).catch(e=>say(e.message||'No se pudo completar la operación.'));}
function on(id,fn){$(id).onclick=()=>guard(fn);}
function budget(){return get('budget','home')||{limit:Number(snapshot.profile?.amount)||0,people:Number(snapshot.profile?.people)||1,monthly:snapshot.profile?.period==='Mensual'};}
const embedded=!example && parent!==window;
async function rpc(command){
  if(!embedded)throw Error('Abre Listas y presupuesto desde Sobremesa para actualizar la cocina.');
  const id=crypto.randomUUID();
  return new Promise((resolve,reject)=>{
    const timer=setTimeout(()=>{calls.delete(id);reject(Error('La cocina no ha respondido. Vuelve a intentarlo.'));},30000);
    calls.set(id,{resolve,reject,timer});parent.postMessage({type:'shopping-command',id,command},location.origin);
  });
}
function setSnapshot(s){
  snapshot=s;shopStorage.setItem('sobremesa.compra.context',JSON.stringify(s));
  const stats={};
  for(const entry of s.ledger||[]){
    if(entry.shoppingId || !['cookedCost','ticket'].includes(entry.type))continue;
    const d=stats[entry.date]||={spend:0,cooked:0,partial:false};
    if(entry.type==='ticket')d.spend+=entry.cents;
    else {d.cooked+=entry.cents;d.partial||=entry.incomplete;}
  }
  const value={dates:stats,manual:s.manual||{}};
  if(JSON.stringify(get('stats',device))!==JSON.stringify(value))put('stats',device,value);
}
addEventListener('message',e=>{
  if(!embedded||e.source!==parent||e.origin!==location.origin)return;
  const m=e.data;
  if(m.type==='shopping-init'){
    setSnapshot(m.snapshot); tab=m.snapshot.tab==='budget'?'budget':'list';render();
    if(m.snapshot.tab==='menu'||get('list',active)?.menuLinked)guard(importMenu);
    guard(flush);
  } else if(m.type==='shopping-result'){
    const call=calls.get(m.id);if(!call)return;calls.delete(m.id);clearTimeout(call.timer);
    if(m.error)call.reject(Error(m.error));else{setSnapshot(m.snapshot);call.resolve();}
  }
});
function edit(title,fields,submit='Guardar'){
  const d=$('modal'), form=$('editor'), box=$('fields');box.replaceChildren();$('modalTitle').textContent=title;
  form.querySelector('button[value=save]').textContent=submit;
  for(const f of fields){
    const l=el('label',f.label),i=el(f.options?'select':'input');i.name=f.id;
    if(f.options)for(const opt of f.options){const o=el('option',opt);i.append(o);}
    else{i.type=f.type||'text';i.required=!f.optional;if(i.type==='number'){i.min=f.min??0;i.max=99999999;i.step=f.step||'any';}i.maxLength=160;}
    if(f.value!=null)i.value=f.value;l.append(i);box.append(l);
  }
  return new Promise(resolve=>{let result=null;
    form.onsubmit=e=>{e.preventDefault();result=Object.fromEntries(new FormData(form));d.close();};
    d.onclose=()=>resolve(result);$('cancel').onclick=()=>d.close();d.showModal();
  });
}
const sections=['Frutas y verduras','Carnicería','Pescadería','Lácteos','Panadería','Despensa','Congelados','Hogar y limpieza','Otros'];
function sectionFor(name){
  const n=name.toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'');
  for(const [section,pattern] of [
    ['Hogar y limpieza',/papel higienico|papel de cocina|detergente|lavavajillas|jabon|champu|lejia|servilleta|bolsas de basura/],
    ['Frutas y verduras',/tomat|patata|ceboll|zanahoria|calabac|manzana|platano|pimiento|lechuga|espinaca|limon|naranja/],
    ['Carnicería',/pollo|ternera|cerdo|pavo|cordero|carne/],['Pescadería',/merluza|salmon|atun|pescado|sardina/],
    ['Lácteos',/leche|yogur|queso|nata|mantequilla/],['Congelados',/congelad/],['Panadería',/pan de|barra de pan|baguette/]
  ])if(pattern.test(n))return section;
  return 'Despensa';
}
async function editRow(record,request=false){
  const v=record?.value||{};
  const data=await edit(request?'Solicitar un producto':record?'Editar producto':'Añadir producto',[
    {id:'name',label:'Producto',value:v.name},{id:'quantity',label:'Cantidad',type:'number',min:0.001,value:v.quantity??1},
    {id:'unit',label:'Unidad',options:[...new Set([v.unit||'ud','ud','g','kg','ml','L','envases'])]},
    {id:'price',label:'Precio estimado de toda la línea (€)',type:'number',step:'.01',value:v.cents==null?'':v.cents/100,optional:true},
    {id:'section',label:'Sección',options:[...new Set([v.section||'Automática','Automática',...sections])]},
    {id:'food',label:'Al confirmar la compra',options:v.food===false?['Solo registrar gasto','Añadir a despensa']:['Añadir a despensa','Solo registrar gasto']},
    ...(request?[{id:'by',label:'Solicitado por',value:snapshot.name||''}]:[])]);
  if(!data)return;
  if(!data.name.trim())throw Error('Escribe el nombre del producto.');
  const section=data.section==='Automática'?sectionFor(data.name):data.section;
  put('row',record?.id||crypto.randomUUID(),{...v,list:active,name:data.name.trim(),quantity:+data.quantity,unit:data.unit,
    cents:data.price===''?null:Math.round(+data.price*100),section,food:data.food==='Añadir a despensa'&&section!=='Hogar y limpieza',by:data.by||v.by||'',checked:v.checked||false});
  render();
}
async function createList(template=false){
  const templates=all('list').filter(r=>r.value.template);
  const data=await edit(template?'Guardar como lista habitual':'Nueva lista',[{id:'name',label:'Nombre',value:template?get('list',active).name+' habitual':''},
    ...(!template&&templates.length?[{id:'base',label:'Partir de',options:['Lista vacía',...templates.map(r=>r.value.name)]}]:[])]);
  if(!data?.name.trim())return;
  const id=crypto.randomUUID(),source=template?active:templates.find(r=>r.value.name===data.base)?.id;
  put('list',id,{name:data.name.trim(),template});
  if(source)for(const r of all('row').filter(r=>r.value.list===source&&!purchased().has(r.id)))put('row',crypto.randomUUID(),{...r.value,list:id,checked:false});
  if(!template)active=id;render();say(template?'Lista habitual guardada.':'Lista creada.');
}
async function importMenu(){
  if(embedded)await rpc({type:'refresh'});
  const ings=snapshot.ingredients||[];
  const existing=rows();
  if(!get('list',active)?.menuLinked)put('list',active,{...get('list',active),menuLinked:true});
  for(const ing of ings){
    const size=ing.pack||0,qty=size?Math.ceil(ing.quantity/size)*size:Math.ceil(ing.quantity);
    const old=existing.find(r=>r.value.source==='menu'&&r.value.name===ing.name);
    const fresh={list:active,name:ing.name,quantity:qty,unit:'g',section:ing.section,food:true,source:'menu',
      packs:size?Math.ceil(ing.quantity/size)+' × '+number(size)+' g':'',cents:ing.rate==null?null:Math.round(ing.rate*qty/10),checked:old?.value.checked||false};
    put('row',old?.id||crypto.randomUUID(),fresh);
  }
  for(const old of existing.filter(r=>r.value.source==='menu'&&!ings.some(i=>i.name===r.value.name)))put('row',old.id,{...old.value,deleted:true});
  render();say(ings.length?'Lista actualizada con los ingredientes pendientes de '+snapshot.period+'.':'El menú seleccionado no tiene ingredientes pendientes.');
}
function sum(list){return list.reduce((s,r)=>s+(r.value.cents??0),0);}
function totalLabel(list){return money(sum(list))+(list.some(r=>r.value.cents==null)?' + sin precio':'');}
function renderList(){
  const list=rows(),checked=list.filter(r=>r.value.checked),lists=$('lists');lists.replaceChildren();
  for(const r of all('list')){const o=el('option',r.value.name+(r.value.template?' · habitual':''));o.value=r.id;lists.append(o);}lists.value=active;
  $('list').querySelector('h1').textContent=get('list',active)?.name||'Lista de compra';
  $('progress').textContent=checked.length+' de '+list.length+' productos comprados';$('bar').max=list.length||1;$('bar').value=checked.length;
  $('total').textContent=totalLabel(list);$('pending').textContent=totalLabel(list.filter(r=>!r.value.checked));
  $('confirm').disabled=!checked.length||get('list',active)?.template||busy;
  const box=$('rows');box.replaceChildren();if(!list.length)box.append(el('p','Añade un producto o trae los ingredientes de tu menú.'));
  for(const section of [...new Set(list.map(r=>r.value.section))].sort()){
    box.append(el('h3',section));
    for(const r of list.filter(r=>r.value.section===section)){
      const v=r.value,line=el('div'),label=el('label'),check=el('input'),name=el('span',v.name);
      line.className='line';check.type='checkbox';check.checked=v.checked;
      check.onchange=()=>{put('row',r.id,{...get('row',r.id),checked:check.checked});render();};
      name.append(el('small',number(v.quantity)+' '+v.unit+(v.packs?' · '+v.packs:'')+(v.by?' · Pide '+v.by:'')));
      label.append(check,name);line.append(label,el('span',v.cents==null?'Sin precio':money(v.cents)),button('Editar',()=>editRow(r)),button('×',()=>{put('row',r.id,{...v,deleted:true});render();}));
      line.lastChild.setAttribute('aria-label','Quitar '+v.name);box.append(line);
    }
  }
}
function boundaries(monthly){
  const now=new Date(),start=new Date(now.getFullYear(),now.getMonth(),monthly?1:now.getDate()-(now.getDay()+6)%7);
  const end=monthly?new Date(now.getFullYear(),now.getMonth()+1,0):new Date(start.getFullYear(),start.getMonth(),start.getDate()+6);
  return {start:day(start),end:day(end),days:monthly?end.getDate():7};
}
function actual(start,end,monthly){
  let spent=0,cooked=0,partial=false;
  for(const r of all('stats')){
    for(const [date,v] of Object.entries(r.value.dates||{}))if(date>=start&&date<=end){spent+=v.spend;cooked+=v.cooked;partial||=v.partial;}
    spent+=Number(r.value.manual?.['sobremesa.home.spent.'+(monthly?'month':'week')+'.'+start])||0;
  }
  for(const r of all('sale'))if(r.value.date>=start&&r.value.date<=end)spent+=r.value.cents;
  return {spent,cooked,partial};
}
function metrics(simulated){
  const monthly=$('period').value==='month',p=boundaries(monthly),limit=Math.round(Number($('limit').value)*100),people=Math.max(1,Number($('people').value)||1),real=actual(p.start,p.end,monthly);
  if(!simulated)$('spent').value=(real.spent/100).toFixed(2);
  const spent=Math.round(Number($('spent').value)*100),left=limit-spent;
  $('simulationBalance').textContent='Saldo con estos ajustes · '+money(left);
  const planned=rows().filter(r=>!r.value.checked),box=$('figures');box.replaceChildren();
  for(const [name,value] of [['Presupuesto disponible',money(left)],['Presupuesto utilizado',limit?Math.round(spent/limit*100)+' %':'Sin límite'],['Presupuesto diario',money(limit/p.days)],['Por persona y día',money(limit/p.days/people)],['Compra prevista · lista activa',totalLabel(planned)],['Ingredientes consumidos',money(real.cooked)+(real.partial?' · parcial':'')]]){
    const cell=el('div',name);cell.append(el('strong',value));box.append(cell);
  }
  const costs=(snapshot.dishes||[]).filter(d=>d.date>=p.start&&d.date<=p.end);
  const cost=costs.reduce((s,d)=>s+(d.cost||0)*100*d.people,0);
  $('forecast').textContent=costs.length?'Menú del periodo · '+money(cost)+(costs.some(d=>d.cost==null)?' parcial':'')+(cost>limit?' · Supera el presupuesto.':''):'Todavía no hay comidas planificadas para este periodo.';
  const endMode=get('budget','home')?.endMode;
  $('monthEnd').textContent=endMode?'Desactivar modo fin de mes':'Activar modo fin de mes';
  if(endMode){const daysLeft=Math.round((Date.parse(p.end)-Date.parse(today()))/86400000)+1;
    $('forecast').textContent+=' Disponible hasta el cierre: '+money(Math.max(0,left)/daysLeft/people)+' por persona y día.';}
}
function renderBudget(){
  const b=budget();$('period').value=b.monthly?'month':'week';$('limit').value=b.limit;$('people').value=b.people;metrics(false);
  const meals=$('meals');meals.replaceChildren();
  for(const d of snapshot.dishes||[]){
    const line=el('div',d.date+' · '+d.name);line.className='meal';line.append(el('small',' · '+(d.cost==null?'Precio pendiente':money(d.cost*100)+' por ración · '+money(d.cost*100*d.people)+' por comida')));
    if(d.alternative&&!d.locked)line.append(button('Cambiar por '+d.alternative.name+' · ahorra '+money((d.cost-d.alternative.cost)*100*d.people),async()=>{await rpc({type:'replace',date:d.date,slot:d.slot,oldId:d.id,newId:d.alternative.id});render();}));
    meals.append(line);
  }
  if (!meals.childElementCount) meals.append(el('p','Todavía no hay comidas planificadas.'));
  const months=$('months');months.replaceChildren();
  const dates=new Set([today().slice(0,7),...all('sale').map(r=>r.value.date.slice(0,7)),...all('stats').flatMap(r=>Object.keys(r.value.dates||{}).map(d=>d.slice(0,7)))]);
  const now=new Date();dates.add(day(new Date(now.getFullYear(),now.getMonth()-1,1)).slice(0,7));
  for(const m of [...dates].sort().reverse()){
    const v=actual(m+'-01',m+'-31',true);
    const previousDate=new Date(Number(m.slice(0,4)),Number(m.slice(5,7))-2,1);
    const prior=day(previousDate).slice(0,7);
    const delta=v.spent-actual(prior+'-01',prior+'-31',true).spent;
    const month = new Date(Number(m.slice(0,4)), Number(m.slice(5,7))-1, 1);
    const entry = el('article');
    entry.append(el('h3', month.toLocaleDateString('es-ES', {month:'long', year:'numeric'})));
    for (const [label, amount] of [['Compras', money(v.spent)], ['Ingredientes consumidos', money(v.cooked)+(v.partial?' (parcial)':'')]]) {
      const row = el('div', label);
      row.append(el('strong', amount));
      entry.append(row);
    }
    if (dates.has(prior)) entry.append(el('small',(delta>=0?'+':'')+money(delta)+' frente al mes anterior'));
    months.append(entry);
  }
}
function render(){
  if(!get('list',active))active='weekly';shopStorage.setItem('sobremesa.compra.selected',active);
  $('list').hidden=tab!=='list';$('budget').hidden=tab!=='budget';
  document.querySelectorAll('[data-tab]').forEach(b=>b.setAttribute('aria-current',String(tab===b.dataset.tab)));
  renderList();renderBudget();
  $('compare').hidden=tab!=='compare';
  if(tab==='compare')renderComparison();
  $('exampleLink').href=tab==='compare'?'?ejemplo&comparador':'?ejemplo';
}
let flushing=false,flushAgain=false;
async function flush(){
  if(!embedded)return;
  if(flushing){flushAgain=true;return;}
  flushing=true;
  try{
    for(const r of all('sale')){
      const marker='sobremesa.compra.applied.'+r.id;
      if(shopStorage.getItem(marker))continue;
      await rpc({type:'checkout',id:r.id,...r.value});shopStorage.setItem(marker,'1');
    }
    const b=get('budget','home');
    if(b && (Number(snapshot.profile?.amount)!==b.limit||Number(snapshot.profile?.people)!==b.people||(snapshot.profile?.period==='Mensual')!==b.monthly))await rpc({type:'budget',...b});
  }finally{flushing=false;render();if(flushAgain){flushAgain=false;guard(flush);}}
}
async function checkout(expense=false){
  if(busy)return;const checked=expense?[]:rows().filter(r=>r.value.checked);
  if(!expense&&!checked.length)return;
  const fields=[{id:'store',label:expense?'Concepto del gasto':'Tienda',value:expense?'':'Compra semanal'},{id:'date',label:'Fecha',type:'date',value:today()}];
  if(!expense)fields.push({id:'travel',label:'Desplazamiento real de esta compra (€)',type:'number',step:'.01',value:0});
  if(expense)fields.push({id:'amount',label:'Gasto real (€)',type:'number',step:'.01'});
  else for(const [i,r] of checked.entries())fields.push({id:'p'+i,label:r.value.name+' · importe pagado (€)',type:'number',step:'.01',value:r.value.cents==null?'':r.value.cents/100});
  const data=await edit(expense?'Registrar gasto real':'Confirmar productos comprados',fields,'Confirmar');
  if(!data)return;
  if(data.date>today())throw Error('Elige una fecha de compra hasta hoy.');
  if(checked.some(r=>records.get(key('row',r.id))!==r||purchased().has(r.id)))throw Error('La lista ha cambiado. Revisa los productos antes de confirmar.');
  const paid=expense?[{name:data.store,quantity:1,unit:'ud',food:false,cents:Math.round(Number(data.amount)*100)}]:checked.map((r,i)=>({...r.value,cents:Math.round(Number(data['p'+i])*100)}));
  const id=expense?crypto.randomUUID():checked.map(r=>r.id).sort().join('/');
  const hash=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(id));
  const saleId=Array.from(new Uint8Array(hash),n=>n.toString(16).padStart(2,'0')).join('');
  const reference=expense?null:savingsReference(checked,data.date);
  put('sale',saleId,{reference,travel:Math.round(Number(data.travel||0)*100),store:data.store,date:data.date,rows:paid,items:checked.map(r=>r.id),cents:paid.reduce((s,r)=>s+r.cents,0)});
  busy=true;render();
  try{await flush();say(embedded?'Compra y gasto registrados.':'Compra guardada. Abre Sobremesa para incorporar los lotes a la despensa.');}finally{busy=false;render();}
}
$('lists').onchange=()=>{active=$('lists').value;render();};
on('add',()=>editRow());on('request',()=>editRow(null,true));on('create',()=>createList());on('template',()=>createList(true));on('confirm',()=>checkout());on('expense',()=>checkout(true));on('fromMenu',importMenu);
document.querySelectorAll('[data-tab]').forEach(b=>b.onclick=()=>{tab=b.dataset.tab;render();});
document.querySelectorAll('.budget-switch button').forEach(button => {
  button.onclick = () => {
    $('budget').dataset.view = button.dataset.view;
    for (const item of button.parentElement.children) item.setAttribute('aria-current', String(item === button));
  };
});
$('simulation').oninput=e=>{
  if(e.target.id==='period'){
    const b=budget(), monthly=$('period').value==='month';
    const value=b.limits?.[$('period').value] ?? (monthly===b.monthly?b.limit:0);
    $('limit').value=value;metrics(false);
  }else metrics(true);
};
$('simulation').onsubmit=e=>{e.preventDefault();guard(async()=>{
  const b={...budget(),limit:Number($('limit').value),people:Number($('people').value),monthly:$('period').value==='month'};
  b.limits={...budget().limits,[b.monthly?'month':'week']:b.limit};
  put('budget','home',b);await flush();render();say('Presupuesto guardado para el hogar.');
});};
on('monthEnd',()=>{const b=budget();put('budget','home',{...b,endMode:!b.endMode});render();});
on('economy',async()=>{const ok=await edit('Generar menú económico',[{id:'period',label:'Se actualizarán las comidas sin bloquear',options:[snapshot.period||'Semana']}],'Generar menú');
  if(ok){await rpc({type:'generate',endMode:!!budget().endMode,remaining:Math.max(0,Number($('limit').value)-Number($('spent').value))});render();say('Menú económico actualizado.');}});
on('back',()=>embedded?parent.postMessage({type:'shopping-close'},location.origin):location.assign('../'));
on('share',()=>$('family').showModal());on('closeFamily',()=>$('family').close());
on('exportList',async()=>{await navigator.clipboard.writeText([get('list',active).name,...rows().map(r=>(r.value.checked?'☑ ':'☐ ')+r.value.name+' · '+number(r.value.quantity)+' '+r.value.unit),'Total estimado: '+totalLabel(rows())].join('\n'));$('connection').textContent='Lista copiada.';});
on('chooseStores',configureMarkets);on('newQuote',recordMarketPrice);
if(example){
  const products=[
    ['Tomates',500,'g',150,'Frutas y verduras'],
    ['Patatas',1,'kg',180,'Frutas y verduras'],
    ['Cebollas',500,'g',90,'Frutas y verduras'],
    ['Pechuga de pollo',600,'g',420,'Carnicería'],
    ['Leche',1,'L',105,'Lácteos'],
    ['Yogures',4,'unidades',180,'Lácteos'],
    ['Arroz',1,'kg',145,'Despensa'],
  ];
  for(const [name,quantity,unit,cents,section] of products)
    put('row',name,{name,quantity,unit,cents,section,list:'weekly',food:true,checked:name==='Tomates'});
  put('budget','home',{limit:80,people:4,monthly:false});
  put('stats','ejemplo',{dates:{[today()]:{spend:4200,cooked:0,partial:false}}});
  for(const id of ['share','exampleLink','fromMenu','economy','confirm','offline'])$(id).hidden=true;
  $('exampleNote').hidden=false;
}
render();
if(embedded)parent.postMessage({type:'shopping-ready'},location.origin);
if(!example && 'serviceWorker' in navigator)navigator.serviceWorker.register('./sw.js').then(()=>navigator.serviceWorker.ready).then(()=>{$('offline').textContent='Lista disponible sin conexión. ';const a=el('a','Abrir lista independiente');a.href='./';a.target='_blank';$('offline').append(a);}).catch(()=>{$('offline').textContent='Este navegador no ha podido preparar el acceso sin conexión.';});

