document.querySelector('#period').addEventListener('change',event=>{
 const annual=event.target.value==='year';
 for(const [index,price] of [...document.querySelectorAll('[data-month]')].entries()){
 price.textContent=annual?price.dataset.year:price.dataset.month;
 price.nextElementSibling.textContent=(annual?'al año':'al mes')+(index===1?' por hogar':'');
 }
});
