const fs=require('fs'),vm=require('vm');
const P=require('path').join(__dirname,'..','..','apps_script')+'/';
// --- real data (copied from sources read 15.12.2026) ---
const kasK=[0,142,210,70,0,0,0,0,211,190,210,0,4,0,0,225,0,226,226,1,0,0,0,3,4,225,225,0,5,75];
const kasO=[0,0,0,0,0,0,0,0,1,0,0,1,0,0,0,0,0,0,0,0,0,0,0,0,1,1,0,1,3,1];
const kasL=[4108,3966,3756,3686,3686,3686,4550,4598,4386,4196,3986,3985,4283,4283,4283,4058,4058,3832,3606,3605,4002,4227,4227,4224,4219,3993,3768,3767,3759,3683];
const ekiK=[0,0,0,0,0,208,0,0,0,0,0,0,209,210,0,2,0,2,186,103,0,5,2,0,0,142,192,140,0,0,3];
const ekiL=[734,734,734,734,734,526,526,526,1327,2525,2525,2525,2316,2106,3634,4883,4883,4881,4695,4592,4592,4587,4585,4585,4585,4443,4251,4111,4111,4111,4108];
function tr(n){return n.toLocaleString('de-DE');}
function maliyet(ay,yil,K,O,L,onceki){const p=String(ay).padStart(2,'0');
 const d=[['BÜYÜKBAŞ'],['GELEN HAYVAN SAYISI','','HAYVAN BAŞI BAKIM GİDERİ (BAŞ/KG)','','','','','₺50,00'],['GÜN','TARİH','KESİLEN HAYVAN SAYISI PANAGRO (BAŞ)','KESİME SEVK EDİLİP YOLDA ÖLEN','KESİLEN HAYVAN SAYISI ŞEHİR İÇİ (BAŞ)','PADOKTA ÖLEN HAYVAN SAYISI (BAŞ)','AHIRDA KALAN (BAKILAN) HAYVAN SAYISI','GÜNLÜK']];
 d.push(['',onceki,'x','0','0','0','99.999','₺1']);
 K.forEach((k,i)=>d.push([String(i+1),String(i+1).padStart(2,'0')+'.'+p+'.'+yil,tr(k),'0','0',String(O[i]),tr(L[i]),'₺'+tr(L[i]*50)+',00']));
 d.push(['','','0','0','0','0','','₺0,00']);
 d.push(['GENEL TOPLAM','',tr(K.reduce((a,b)=>a+b)),'0','0',tr(O.reduce((a,b)=>a+b)),tr(L.reduce((a,b)=>a+b)),'₺']);
 d.push([],['BİRİM FİYAT','₺50,00']);return d;}
const eylul=[['B'],['G','','H','','','','','₺50,00'],['GÜN','TARİH'],['','30.09.2026','1','0','0','0','734','₺'],['30','30.09.2026','140','0','0','0','734','₺36.700,00'],['GENEL TOPLAM','','1.884','0','0','2','50.188','₺']];
const sapKas=[7620,6640,7920,8800,14500,14080,20700,6880,15400,14100,14060,12320,9040,7400,7900,7700,7780,18480,18400,17200,13640,14000,9240];
const sapKasT=['01','02','03','04','06','07','09','10','12','13','14','15','16','17','18','19','20','21','24','26','27','28','30'];
const sapEki=[12140,9240,7220,7420,18480,18480,7320,14860,18480,9460,7680,9020,9460,9060,18480,14100,13200,6600,13200,6600];
const sapEkiT=['02','06','10','11','12','15','17','18','19','20','21','22','23','23','25','27','28','29','30','31'];
function sap(T,V,ay){const d=[['NO',' TARİH','TAŞAĞIL KARTELA ','ARAÇ','NET . TONAJ / KG','BALYA ADET','','özet','','x']];
 T.forEach((t,i)=>d.push([String(i+1),t+'.'+ay+'.2026','1','M',tr(V[i])+' ','','','Eylül 2025','223.560']));d.push(['','','','',tr(V.reduce((a,b)=>a+b))+' ']);return d;}
const H=['Ay','Gelen hayvan','Bakılan hayvan-gün','Ort. baş/gün','Panagro kesim','Dış kesim','Ölen','Bakım geliri (TL)','Kira geliri (TL)','Sap balyası satışı (TL)','Sap maliyeti (TL)','İşletme gideri (TL)','Kâr/Zarar (TL)','Durum','Not'];
const eskAylik=[H,
 ['Temmuz 2026',4432,78546,2534,2382,0,12,3927300,900000,548320,408308,6457056,-1462408,'Gerçek','n'],
 ['Ağustos 2026',1102,65134,2101,2057,0,4,3256700,900000,7518300,6766470,6762366,-1824711,'Gerçek','n'],
 ['Eylül 2026',677,50188,1673,1884,0,7,2509400,900000,558160,415634,5670941,-2239258,'Gerçek','n'],
 ['Ekim 2026',4778,94209,3039,1404,0,3,4710450,900000,922000,686567,5136491,473959,'Tahmini','EKİM-NOT'],
 ['Kasım 2026',1836,120466,4016,2252,0,13,6023300,900000,1095200,815541,6296788,626512,'Tahmini','KASIM-NOT'],
 ['Ocak 2024','','','','','','','','','','','',-803299,'Gerçek','x']];
const eskBilgi=[['Bölüm','Başlık','Değer','Açıklama'],['Fiyat','İşletme kira bedeli','900.000 TL/ay','x'],
 ['Alım','Sap balyası (Panagro → ESK satış)','Fiyat 3,5 TL/kg (Eyl 2025 – Şub 2026), 4 TL/kg (sonrası); maliyet 2,9786 TL/kg','x']];
// --- stubs ---
function mkSheet(name,data){let d=JSON.parse(JSON.stringify(data));const w=[];return{writes:w,getName:()=>name,getDataRange:()=>({getValues:()=>d,getDisplayValues:()=>d.map(r=>r.map(x=>typeof x==='number'?tr(x):String(x)))}),
 getRange:(r,c,nr,nc)=>({setValue:v=>{w.push(['set',r,c,v]);(d[r-1]||(d[r-1]=[]))[c-1]=v;},setValues:v=>{w.push(['setValues',r,c,v]);d[r-1]=v[0];}}),
 appendRow:v=>{w.push(['append',v]);d.push(v);},insertRowAfter:r=>{w.push(['insertAfter',r]);d.splice(r,0,[]);},data:()=>d};}
let aylikSh=mkSheet('ESK_Aylık',eskAylik), bilgiSh=mkSheet('ESK_Bilgi',eskBilgi);
const maliyetSS={getSheets:()=>[mkSheet('KASIM 2026',maliyet(11,2026,kasK,kasO,kasL,'31.10.2026')),mkSheet('EKİM 2026',maliyet(10,2026,ekiK,ekiK.map(()=>0),ekiL,'30.09.2026')),mkSheet('EYLÜL 2026',eylul)]};
const sapSS={getSheets:()=>[mkSheet('KASIM 2026',sap(sapKasT,sapKas,'11')),mkSheet('EKİM 2026  ',sap(sapEkiT,sapEki,'10'))]};
const ctx={console,Math,JSON,Date,String,Number,Object,Array,RegExp,
 Utilities:{formatDate:(d,tz,f)=>({yyyy:'2026',M:'12','dd.MM.yyyy':'15.12.2026'})[f]},
 SpreadsheetApp:{getActiveSpreadsheet:()=>({getSheetByName:n=>n==='ESK_Aylık'?aylikSh:n==='ESK_Bilgi'?bilgiSh:null}),openById:id=>maliyetSS,open:f=>sapSS},
};
vm.createContext(ctx);
const kay=fs.readFileSync(P+'Kaynaklar.gs','utf8');
// only helper functions from Kaynaklar.gs
for(const fn of ['eskTrSayi_','eskTarih_','eskSutunlar_']){const m=kay.match(new RegExp('function '+fn+'\\([\\s\\S]*?\\n}\\n'));vm.runInContext(m[0],ctx);}
vm.runInContext("var ESK_AYLAR_=['OCAK','ŞUBAT','MART','NİSAN','MAYIS','HAZİRAN','TEMMUZ','AĞUSTOS','EYLÜL','EKİM','KASIM','ARALIK'];var ESK_KAYNAK_={maliyet:'m'};var TZ_='Europe/Istanbul';var SAYFALAR={eskAylik:'ESK_Aylık',eskBilgi:'ESK_Bilgi'};"+
 "function eskTablolar_(){return [{id:'sap'}];}"+
 "function anaTablo_(){return SpreadsheetApp.getActiveSpreadsheet();}function maliVeri_(){return null;}"+
 "var EKV={olum:[{yil:2026,ay:11,adet:13},{yil:2026,ay:10,adet:3}],gelir:[{yil:2026,ay:10,smm:4824766.31,faaliyet:311725,gider:5136491.31}]};function eskEk_(){return EKV;}",ctx);
vm.runInContext(fs.readFileSync(P+'AyKapanisi.gs','utf8'),ctx);
const test=process.argv[2]||'ayni';
if(test==='ayni'){console.log(ctx.akEskKapanis_());console.log('writes',JSON.stringify(aylikSh.writes));}
if(test==='hesap'){for(const a of [10,11]){const h=ctx.akEskHesap_(2026,a,eskAylik);console.log(a,JSON.stringify(h));}}
if(test==='yeni'){ // Kasım satırı yokken
 const t=eskAylik.filter(r=>r[0]!=='Kasım 2026'); aylikSh=mkSheet('ESK_Aylık',t);
 console.log(ctx.akEskAy_(2026,11)); console.log(JSON.stringify(aylikSh.writes)); console.log(JSON.stringify(aylikSh.data().map(r=>r[0])));}
if(test==='degisen'){ // Kasım ölen 11, Durum Devam ediyor
 const t=JSON.parse(JSON.stringify(eskAylik)); t[5][6]=11; t[5][13]='Devam ediyor'; aylikSh=mkSheet('ESK_Aylık',t);
 console.log(ctx.akEskAy_(2026,11)); console.log(JSON.stringify(aylikSh.writes));}
if(test==='gercek'){const t=JSON.parse(JSON.stringify(eskAylik)); t[5][13]='Gerçek'; t[5][6]=1; aylikSh=mkSheet('ESK_Aylık',t); console.log(ctx.akEskAy_(2026,11), aylikSh.writes.length);}
if(test==='eksik'){ // Kasım tablosu 29. güne kadar
 maliyetSS.getSheets=()=>[mkSheet('KASIM 2026',maliyet(11,2026,kasK.slice(0,29),kasO.slice(0,29),kasL.slice(0,29),'31.10.2026')),mkSheet('EKİM 2026',maliyet(10,2026,ekiK,ekiK.map(()=>0),ekiL,'30.09.2026'))];
 console.log(ctx.akEskAy_(2026,11), aylikSh.writes.length);}

if(test==='dosya'){ // 24.12.2026 Esk çalışma değerleri: boş faaliyet gideri tahmini, eksiksiz ay eşleme, KDV'li bakım geliri
 const g=(ay,satis,bakim,smm,diger,f,fin)=>({yil:2026,ay,satis,bakim,smm,digerMaliyet:diger,faaliyet:f,finansman:fin});
 const t=JSON.parse(JSON.stringify(eskAylik)); t[4]=['Ekim 2026',4778,94209,3039,1404,0,3,4710450,900000,922000,686567,5023573,608354,'Gerçek','n'];
 const kur=l=>{ctx.EKV.gelir=l; aylikSh=mkSheet('ESK_Aylık',JSON.parse(JSON.stringify(t)));};
 const bos=[g(8,11704125,3285825,6577400,6766470),g(9,3431683,2531683,5359216,0),g(10,5631927,4731927,4824766,0),g(11,7525630,6625630,5000000)];
 kur(bos); console.log(ctx.akEskHesap_(2026,11,t).degerler.slice(-2),ctx.akEskHesap_(2026,11,t).not);
 console.log(ctx.akEskDosya_(),aylikSh.writes.length);
 kur([g(8,11704125,3285825,6577400,6766470,184966,0),g(9,3431683,2531683,5359216,0,311725,0),g(10,5631927,4731927,4824766,0,198807,0)]);
 console.log('resmi değerlerle aynı →',ctx.akEskDosya_(),aylikSh.writes.length);
 kur([g(9,3431683,2531683,5300000,0,311725,0),g(10,6100000,5181495,4824766,0,198807,0)]);
 console.log(ctx.akEskDosya_(),JSON.stringify(aylikSh.writes)); console.log('2. çalışma →',ctx.akEskDosya_());}
