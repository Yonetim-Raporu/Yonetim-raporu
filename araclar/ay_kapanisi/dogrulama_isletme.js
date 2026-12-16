const fs=require('fs'),vm=require('vm');
const P=require('path').join(__dirname,'..','..','apps_script')+'/';
const detay=JSON.parse(fs.readFileSync('/home/claude/detay.json')).values;
let veriler=JSON.parse(fs.readFileSync('/home/claude/veriler.json')).values;
const mode=process.argv[2]||'ayni';
if(mode==='yeni') veriler=veriler.filter(r=>!(r[0]==='2026'&&r[1]==='Kasım'&&/şube raporları/i.test(r[7]||'')));
if(mode==='degisen') veriler=veriler.map(r=>(r[0]==='2026'&&r[1]==='Kasım'&&r[2]==='Pangev'&&r[4]==='Aylık satılan süt')?r.map((x,i)=>i===5?'124366':x):r);
const W=[];
function sheet(d){return{getLastRow:()=>d.length,getDataRange:()=>({getValues:()=>d}),getRange:(r,c,nr,nc)=>({getValues:()=>d.slice(r-1,r-1+nr).map(x=>{const a=x.slice(c-1,c-1+nc);while(a.length<nc)a.push('');return a;}),setValue:v=>W.push(['set',r,c,v]),setValues:v=>W.push(['add',r,v.length,v])})};}
const ctx={console,Math,Date,String,Number,Object,Array,RegExp,JSON,TZ_:'Europe/Istanbul',DETAY_SAYFA_:'Hayvan_Detay',BILGI_BANKASI_ID:'b',
 Utilities:{formatDate:(d,tz,f)=>({yyyy:'2026',M:'12','dd.MM.yyyy':'16.12.2026'})[f]},
 SpreadsheetApp:{getActiveSpreadsheet:()=>({getSheetByName:()=>sheet(detay)}),openById:()=>({getSheetByName:()=>sheet(veriler)})}};
vm.createContext(ctx);
const kay=fs.readFileSync(P+'Kaynaklar.gs','utf8');
vm.runInContext(kay.match(/function eskTrSayi_\([\s\S]*?\n}\n/)[0],ctx);
vm.runInContext(fs.readFileSync(P+'AyKapanisi.gs','utf8'),ctx);
console.log(ctx.akIsletmeKapanis_());
W.forEach(w=>console.log(JSON.stringify(w).slice(0,400)));
