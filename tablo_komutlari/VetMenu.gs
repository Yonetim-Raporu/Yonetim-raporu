/**
 * Kayıt gir menüsü (2027 veteriner, bakım onarım, ESK, tarım icmal ve işletme raporu dosyalarında aynı kod).
 * Formu sayfanın başlık satırından kurar (ilk 6 satırda en az 3 dolu hücresi olan ilk satır; çoğunda 1., tarım
 * icmalinin çiftlik sayfalarında 4. satır); formüllü (gri) sütunlara yazmaz; seçenekleri Listeler sayfasından alır.
 * Yalnızca bu dosyaya yazar; dışarıya veri göndermez.
 * @OnlyCurrentDoc
 */
var VM_HARIC_ = ['Açıklama', 'Listeler', 'ÖZET', 'AYLIK ÖZET', 'GÜNLÜK BAKIM', 'ARAÇ ÖZETİ', 'ÜRETİM ÖZETİ', 'ÜRÜN STOK DURUMU', 'TARLA BAZINDA ÜRÜN', 'MALİYET ÖZETİ', 'GİRDİ STOK DURUMU'];
var VM_TEDAVI_ = ['TEDAVİ', 'BUZAĞILIK TEDAVİ'];
/** Her güne tek satır yazılan sayfalar: aynı tarih ikinci kez yazılmaz (işletme raporu). */
var VM_GUNLUK_ = ['HAYVAN SAYISI', 'SÜT', 'SÜRÜDEN ÇIKANLAR', 'PERSONEL SAYISI', 'BAKIM HİZMET GİDERİ'];
/** Başlık → Listeler sayfasındaki liste adı. */
var VM_LISTE_ = [
  [/^HAYVAN GRUBU$/, 'Hayvan grubu'], [/^GEBELİK DURUMU$/, 'Gebelik durumu'], [/^TEŞHİS$/, 'Teşhis'],
  [/CİNSİYET$/, 'Cinsiyet'], [/^DÜVE \/ İNEK$/, 'Düve / İnek'], [/^İKİZ \/ TEK$/, 'İkiz / Tek'], [/IRK$/, 'Irk'],
  [/^BUZAĞI \d DURUM$/, 'Buzağı durumu'], [/^TESPİT$/, 'Tespit'], [/^SİGORTA$/, 'Sigorta'], [/^KESİM TİPİ$/, 'Kesim tipi'],
  [/^KESİM ŞEKLİ$/, 'Kesim şekli'], [/^UYGULANAN GRUP$/, 'Aşı grubu'], [/^GELDİĞİ YER$/, 'Çiftlik / yer'],
  // Tarım icmali
  [/^ÜRÜN( ADI)?$/, 'Ürün'], [/^ÇİFTLİK$/, 'Çiftlik'], [/^GİDER KALEMİ$/, 'Gider kalemi'], [/^GELİR KALEMİ$/, 'Gelir kalemi'],
  [/^GELİŞİM DÖNEMİ$/, 'Gelişim dönemi'], [/^HAREKET TÜRÜ$/, 'Stok hareketi'], [/^ALICI TÜRÜ$/, 'Alıcı türü'],
  [/^MALZEME$/, 'Girdi malzemesi'], [/^GİRDİ HAREKETİ$/, 'Girdi hareketi']
];
/** Sayfaya özel başlık eşleşmeleri. */
var VM_SAYFA_LISTE_ = {
  'TEDAVİ': { 'SONUÇ': 'Tedavi sonucu' }, 'BUZAĞILIK TEDAVİ': { 'SONUÇ': 'Tedavi sonucu' },
  'GEBELİK MUAYENESİ': { 'SONUÇ': 'Gebelik sonucu' }, 'ABORT - ÖLÜ DOĞUM': { 'TÜR': 'Abort türü' },
  'SENKRONİZASYON': { 'UYGULAMA': 'Senkronizasyon' }
};
/** İlaç alanları: Listeler'deki "İlaç listesi" (TİCARİ AD | etken madde | stok kodu) üzerinden aranır, birden fazla ilaç " + " ile eklenir. */
var VM_ILAC_ = /^TEDAVİ \(İLAÇLAR\)$|^İLAÇ VE DOZ$|^AŞI ADI$/;
/** Numara niteliğindeki sütunlar metin olarak yazılır; seri girişte her kayıttan sonra temizlenir. */
var VM_KIMLIK_ = /KÜPE|TASMA|KEMER|İŞLETME NO|KULÜBE \/|BELGE NO|KARTELA|BİLET NO|KANTAR FİŞİ|PLAKA|İRSALİYE/;
/** Yalnızca bu başlıklar sayı kutusu olur; diğerlerine (uygulama yapan, konum, ahır …) yazı yazılır. */
var VM_SAYI_ = /Miktar$|MİKTAR|DEKAR|\(da\)|^Tutar|[Ss]aati \/ km|Periyot|Model yılı|SAYISI|ADET$|TARTIM|TONAJ|AĞIRLI|^İCMAL$|EKSİK|ÖLEN$|^ÖLÜ \/ KESİM$|\(KG\)|₺|\(L\)|°C|\(%\)|^PH$|LAKTİK|YOĞUNLUK|SOMATİK|BAKTERİ|^ERKEK$|^DİŞİ$|MAMA|UYGULANAN$|İNEK|DÜVE|GÖSTEREN|TOHUMLANAN|GÜN\)|\(BAŞ\)|\(KİŞİ\)/;

function onOpen() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), ad = ss.getName();
  var baslik = /VETER[İI]NER/i.test(ad) ? 'Veteriner İşlemleri' : /TARIM/i.test(ad) ? 'Tarım İşlemleri' :
    /İŞLETME RAPORU/i.test(ad) ? 'İşletme İşlemleri' : 'Yönetici İşlemleri';
  var m = SpreadsheetApp.getUi().createMenu(baslik);
  if (tfSayfalar_(ss).length) m.addItem('Tarımsal faaliyet ekle', 'tfFormuAc');
  // İşletme raporu (GunlukRapor.gs): günlük giriş tek ekranda.
  if (typeof grFormuAc === 'function' && ss.getSheetByName('HAYVAN SAYISI') && ss.getSheetByName('PERSONEL SAYISI')) m.addItem('Günlük rapor gir', 'grFormuAc');
  m.addItem('Kayıt gir', 'vetFormuAc');
  if (VM_TEDAVI_.some(function (n) { return ss.getSheetByName(n); })) m.addItem('Tedavi sonucunu güncelle', 'vetSonucAc');
  if (/VETER[İI]NER/i.test(ad)) m.addItem('Rapor hazırla', 'vrFormuAc');
  if (ss.getSheetByName('ÜRÜN GELİŞİM') && ss.getSheetByName('TARLA HARİTASI')) m.addItem('Ürün gelişim satırlarını güncelle', 'ugSatirlariGuncelle');
  if (ss.getSheetByName('ÜRÜN GELİŞİM') && ss.getSheetByName('TARLA HARİTASI')) m.addItem('Tarla haritası anlık aktarımını kur (bir kez, dosya sahibi)', 'thAktarimKur');
  // Sayfa grupları (SayfaGruplari.gs) bu menünün alt menüsü olarak da eklenir.
  if (typeof sgUygula_ === 'function') m.addSeparator().addSubMenu(SpreadsheetApp.getUi().createMenu('Sayfa grupları')
    .addItem('Tüm sayfalar', 'sgTumu').addSeparator()
    .addItem('Genel', 'sgGenel').addItem('Günlük faaliyet', 'sgGunluk').addItem('Ürün takibi', 'sgUrun')
    .addItem('Maliyet ve sonuç', 'sgMaliyet').addItem('Depo', 'sgDepo'));
  m.addToUi();
  // Aynı dosyada Tarla Haritası menüsü de varsa (TarlaHaritaMenu.gs) onu da ekle.
  if (typeof thMenu_ === 'function') thMenu_();
  // Sayfa grupları (SayfaGruplari.gs) varsa açılışta tüm sayfaları görünür yap.
  if (typeof sgAcilis_ === 'function') sgAcilis_();
  // ÜRÜN GELİŞİM: TARLA HARİTASI'nda olup henüz satırı açılmamış tarla + ürünler eklenir.
  try { ugSatirlariTamamla_(ss); } catch (err) { /* yalnızca görüntüleme yetkisi olanlarda yazılamaz */ }
}

/** Başlık satırı: ilk 6 satırda en az 3 dolu hücresi olan ilk satır (yoksa 1). */
function vmBaslikSatiri_(sh) {
  var sut = Math.max(sh.getLastColumn(), 1), n = Math.min(Math.max(sh.getLastRow(), 1), 6);
  var v = sh.getRange(1, 1, n, sut).getDisplayValues();
  for (var i = 0; i < v.length; i++) {
    if (v[i].filter(function (x) { return String(x).trim() !== ''; }).length >= 3) return i + 1;
  }
  return 1;
}

function vmListeler_(ss) {
  var sh = ss.getSheetByName('Listeler'), l = {};
  if (!sh || sh.getLastRow() < 1) return l;
  var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getDisplayValues();
  for (var c = 0; c < v[0].length; c++) {
    var ad = String(v[0][c]).trim();
    if (!ad) continue;
    l[ad] = [];
    for (var r = 1; r < v.length; r++) if (String(v[r][c]).trim()) l[ad].push(String(v[r][c]).trim());
  }
  return l;
}

/** Sayfanın form alanları: başlık, sütun, tür (tarih/sayı/metin/kimlik), liste. Formüllü sütunlar alınmaz. */
function vmAlanlar_(sh, listeler) {
  var sut = sh.getLastColumn();
  if (sut < 1) return [];
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sut).getDisplayValues()[0], r2 = sh.getRange(hs + 1, 1, 1, sut);
  var form = r2.getFormulas()[0], bicim = r2.getNumberFormats()[0], ozel = VM_SAYFA_LISTE_[sh.getName()] || {}, alan = [];
  // Depodan kullanım sayfası (ÜRÜN MALİYET): MALZEME yalnızca çiftliğin deposundaki stoktan seçilir.
  var stokSayfa = bas.some(function (x) { return String(x).trim() === 'DEKARA MİKTAR'; });
  for (var c = 0; c < sut; c++) {
    var b = String(bas[c]).trim();
    if (!b || form[c]) continue;
    if (stokSayfa && b === 'MALZEME') { alan.push({ b: b, c: c + 1, tur: 'stok', liste: null }); continue; }
    var ln = ozel[b];
    // Tarla (parsel) listesi; resmî PARSEL sayfasındaki ada-parsel numarası hariç.
    if (!ln && /^PARSEL( \/ TARLA)?$/.test(b) && sh.getName() !== 'PARSEL') {
      var fk = 'Parsel – ' + sh.getName().replace(/\s+/g, '').toLocaleUpperCase('tr-TR');
      ln = listeler[fk] ? fk : 'Parsel (tümü)';
    }
    if (!ln && listeler[b]) ln = b;  // Listeler'de başlıkla aynı adlı liste
    if (!ln) for (var i = 0; i < VM_LISTE_.length; i++) if (VM_LISTE_[i][0].test(b)) { ln = VM_LISTE_[i][1]; break; }
    var tur = /zaman(ı)?$/i.test(b) ? 'zaman' : /TARİH|[Tt]arih/.test(b) || /dd|yyyy/.test(bicim[c]) ? 'tarih' : c === 0 && /^(Kayıt|Talep|Bakım kayıt) no$/i.test(b) ? 'sira' : VM_KIMLIK_.test(b) ? 'kimlik' :
      !ln && VM_SAYI_.test(b) && !/DOZ/.test(b) ? 'sayi' : 'metin';
    if (!ln && VM_ILAC_.test(b) && listeler['İlaç listesi']) { alan.push({ b: b, c: c + 1, tur: 'ilac', liste: listeler['İlaç listesi'] }); continue; }
    alan.push({ b: b, c: c + 1, tur: tur, liste: ln && listeler[ln] ? listeler[ln] : null });
  }
  return alan;
}

/** Listeler'deki "Stok – <ÇİFTLİK>" / "Stok miktarı – <ÇİFTLİK>" sütunları: { 'ASLIM': [[malzeme, kalan, birim], ...] }. */
function vmStoklar_(listeler) {
  var o = {}, birim = {}, ad = listeler['Girdi malzemesi'] || [], br = listeler['Girdi birimi'] || [];
  ad.forEach(function (m, i) { birim[m] = br[i] || ''; });
  Object.keys(listeler).forEach(function (k) {
    var m = /^Stok – (.+)$/.exec(k);
    if (!m) return;
    var cf = m[1].trim().toLocaleUpperCase('tr-TR'), mik = listeler['Stok miktarı – ' + m[1].trim()] || [];
    o[cf] = listeler[k].map(function (x, i) {
      var n = Number(String(mik[i] || '0').replace(/\./g, '').replace(',', '.'));
      return [x, isNaN(n) ? 0 : n, birim[x] || ''];
    });
  });
  return o;
}

/** Listeler'deki "Parsel – <ÇİFTLİK>" sütunları: { 'ASLIM': [...], ... }. */
function vmParseller_(listeler) {
  var o = {};
  Object.keys(listeler).forEach(function (k) { var m = /^Parsel – (.+)$/.exec(k); if (m) o[m[1].trim().toLocaleUpperCase('tr-TR')] = listeler[k]; });
  return o;
}

function vmSayfalar_(ss) {
  return ss.getSheets().filter(function (s) { return VM_HARIC_.indexOf(s.getName()) < 0; });
}

/** A sütunundaki son dolu satırdan sonraki satır (formüller aşağı doğru hazır olduğu için getLastRow kullanılmaz). */
function vmBosSatir_(sh) {
  var ilk = vmBaslikSatiri_(sh) + 1, n = Math.max(sh.getLastRow(), ilk), a = sh.getRange(ilk, 1, n - ilk + 1, 1).getValues();
  for (var i = a.length - 1; i >= 0; i--) if (a[i][0] !== '' && a[i][0] !== null) return ilk + i + 1;
  return ilk;
}

/** Sütundaki YIL-NNNN biçimli en büyük numaradan sonraki numara (yıl, dosyadaki 4 haneli yıldan; yoksa bu yıl). */
function vmSiraNo_(sh, c) {
  var m = SpreadsheetApp.getActiveSpreadsheet().getName().match(/(20\d\d)/), yil = m ? m[1] : String(new Date().getFullYear());
  var n = Math.max(sh.getLastRow(), 2), a = sh.getRange(2, c, n - 1, 1).getDisplayValues(), en = 0;
  a.forEach(function (x) { var k = String(x[0]).match(/^(\d{4})-(\d+)$/); if (k && k[1] === yil) en = Math.max(en, +k[2]); });
  return yil + '-' + ('000' + (en + 1)).slice(-4);
}

function vmTarih_(s) { var p = String(s).split('-'); return new Date(+p[0], +p[1] - 1, +p[2]); }

var VM_STIL_ = '<style>body{font-family:Arial;font-size:13px;margin:8px}label{display:block;margin-top:7px;font-weight:bold;font-size:12px}' +
  'input,select{width:100%;padding:5px;box-sizing:border-box;font-size:13px}.izgara{display:grid;grid-template-columns:1fr 1fr;gap:0 12px}' +
  'button{margin-top:12px;padding:9px 18px;background:#3d7a55;color:#fff;border:0;font-size:14px;cursor:pointer}' +
  '#sonuc{margin-top:10px;font-weight:bold}.not{color:#555;font-size:12px;margin-top:4px}table{width:100%;border-collapse:collapse;margin-top:8px}' +
  'td,th{border:1px solid #ccc;padding:4px;font-size:12px}th{background:#3d7a55;color:#fff}' +
  '.oneri{border:1px solid #bbb;max-height:220px;overflow-y:auto;background:#fff}.oneri div{padding:4px 6px;cursor:pointer;border-bottom:1px solid #eee;font-size:12px}' +
  '.oneri div:hover{background:#e6f2ea}.oneri small{color:#666}</style>';

function vetFormuAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), listeler = vmListeler_(ss), aktif = ss.getActiveSheet().getName(), tanim = {};
  var sayfalar = vmSayfalar_(ss);
  sayfalar.forEach(function (s) { tanim[s.getName()] = vmAlanlar_(s, listeler); });
  var adlar = sayfalar.map(function (s) { return s.getName(); });
  if (adlar.indexOf(aktif) < 0) aktif = adlar[0];
  var veri = JSON.stringify({ t: tanim, a: adlar, s: aktif, p: vmParseller_(listeler), m: vmStoklar_(listeler) }).replace(/</g, '\\u003c');
  var html = VM_STIL_ +
    '<label>Kayıt türü (sayfa)</label><select id="sayfa" onchange="kur()"></select>' +
    '<div class="izgara" id="alanlar"></div>' +
    '<div class="not">Listeli kutularda yazmaya başlayınca seçenekler çıkar. İlaç kutusuna tıklayınca ilaç listesi açılır; ticari ad, etken madde ya da stok kodundan birkaç harf yazınca daralır. Seçilen ilaç eklenir, sonraki ilaç için yeniden seçin. MALZEME yalnızca seçilen çiftliğin deposunda stoğu olan malzemelerden, kalan miktarıyla seçilir. Gri (formül) sütunlar kendiliğinden hesaplanır.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<script>var V=' + veri + ',seri={};' +
    'function el(t){return document.createElement(t);}' +
    'function kur(){var s=document.getElementById("sayfa").value,k=document.getElementById("alanlar");k.innerHTML="";' +
    'V.t[s].forEach(function(a,i){var l=el("label");l.textContent=a.b;var x=el(a.tur=="stok"?"select":"input");x.id="a"+i;' +
    'if(a.tur=="tarih")x.type="date";else if(a.tur=="zaman")x.type="datetime-local";else if(a.tur=="sayi"){x.type="number";x.step="any";}' +
    'if(a.tur=="sira")x.placeholder="Boş bırakılırsa sıradaki numara verilir";' +
    'if(a.tur=="ilac")ilacKur(x,a.liste,l);else if(a.liste){var d=el("datalist");d.id="l"+i;a.liste.forEach(function(o){var op=el("option");op.value=o;d.appendChild(op);});x.setAttribute("list","l"+i);k.appendChild(d);}' +
    // Çiftlik seçilince tarla listesi o çiftliğin tarlalarına daralır.
    'if(a.b=="ÇİFTLİK")x.addEventListener("change",function(){var t=V.p[x.value.trim().toLocaleUpperCase("tr")];V.t[s].forEach(function(z,j){if(/^PARSEL/.test(z.b)&&z.liste&&s!="PARSEL"){var d=document.getElementById("l"+j);d.innerHTML="";(t||z.liste).forEach(function(o){var op=el("option");op.value=o;d.appendChild(op);});}});mlz(s);});' +
    // Malzeme seçilince BİRİM kendiliğinden yazılır.
    'if(a.tur=="stok")x.addEventListener("change",function(){var o=x.options[x.selectedIndex],b=o&&o.dataset.b;if(b)V.t[s].forEach(function(z,j){if(z.b=="BİRİM")document.getElementById("a"+j).value=b;});});' +
    'if(seri[s]&&seri[s][a.b]!=null&&a.tur!="kimlik"&&a.tur!="sira")x.value=seri[s][a.b];' +
    'var d2=el("div");d2.appendChild(l);d2.appendChild(x);if(x._oneri)d2.appendChild(x._oneri);k.appendChild(d2);});mlz(s);document.getElementById("sonuc").textContent="";}' +
    // Depodaki stok: yalnızca kalanı olan malzemeler, kalan miktarıyla.
    'function mlz(s){var cf="";V.t[s].forEach(function(z,j){if(z.b=="ÇİFTLİK")cf=document.getElementById("a"+j).value.trim().toLocaleUpperCase("tr");});' +
    'V.t[s].forEach(function(z,j){if(z.tur!="stok")return;var x=document.getElementById("a"+j),eski=x.value||(seri[s]&&seri[s][z.b])||"";x.innerHTML="";' +
    'var o=el("option");o.value="";o.textContent=cf?"— Depo dışı gider (malzeme yok) —":"— Önce çiftlik seçin —";x.appendChild(o);' +
    'var L=(V.m[cf]||[]).filter(function(r){return r[1]>0;});L.forEach(function(r){var p=el("option");p.value=r[0];p.dataset.b=r[2];p.textContent=r[0]+" — kalan "+r[1].toLocaleString("tr-TR")+" "+r[2];x.appendChild(p);});' +
    'if(cf&&!L.length){var q=el("option");q.value="";q.disabled=true;q.textContent="Bu çiftliğin deposunda stok yok";x.appendChild(q);}x.value=eski;if(x.value!==eski)x.value="";});}' +
    // İlaç kutusu: son "+" işaretinden sonra yazılan parça ticari ad, etken madde ya da stok koduna göre aranır.
    'function nrm(t){return String(t).toLocaleLowerCase("tr").replace(/ı/g,"i");}' +
    'function ilacKur(x,L,l){var o=el("div");o.className="oneri";o.style.display="none";x._oneri=o;x.autocomplete="off";' +
    'function goster(){var p=x.value.split("+"),q=nrm(p[p.length-1].trim());o.innerHTML="";' +
    'var B=q?L.filter(function(r){return nrm(r).indexOf(q)>=0;}):L;if(!B.length){o.style.display="none";return;}' +
    'B.forEach(function(r){var k=r.split(" | "),d=el("div"),b=el("b"),m=el("small");b.textContent=k[0];m.textContent=" "+(k[1]||"")+(k[2]?" · "+k[2]:"");d.appendChild(b);d.appendChild(m);' +
    'd.onmousedown=function(e){e.preventDefault();p[p.length-1]=(p.length>1?" ":"")+k[0];x.value=p.join("+")+" + ";o.style.display="none";x.focus();};o.appendChild(d);});o.style.display="";}' +
    'x.addEventListener("input",goster);x.addEventListener("focus",goster);x.addEventListener("click",goster);x.addEventListener("blur",function(){o.style.display="none";});}' +
    'function kaydet(){var s=document.getElementById("sayfa").value,d={sayfa:s,deger:{}};seri[s]={};' +
    'V.t[s].forEach(function(a,i){var v=document.getElementById("a"+i).value.trim();if(a.tur=="ilac")v=v.replace(/\\s*\\+$/,"");d.deger[a.c]=v;seri[s][a.b]=v;});' +
    'var r=document.getElementById("sonuc");r.style.color="#333";r.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){r.style.color="#1f6b3a";r.textContent=m;document.getElementById("btn").disabled=false;' +
    'V.t[s].forEach(function(a,i){if(a.tur=="kimlik"||a.tur=="sira")document.getElementById("a"+i).value="";});' +
    'var ilk=V.t[s].filter(function(a){return a.tur=="kimlik";})[0];if(ilk)document.getElementById("a"+V.t[s].indexOf(ilk)).focus();})' +
    '.withFailureHandler(function(e){r.style.color="#b00020";r.textContent=e.message;document.getElementById("btn").disabled=false;}).vetKaydet(d);}' +
    'var sel=document.getElementById("sayfa");V.a.forEach(function(n){var o=el("option");o.textContent=n;sel.appendChild(o);});sel.value=V.s;kur();' +
    '</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(720).setHeight(720), 'Kayıt gir');
}

function vetKaydet(d) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(d.sayfa);
  if (!sh) throw new Error('Sayfa bulunamadı: ' + d.sayfa);
  var alan = vmAlanlar_(sh, {});
  if (!alan.length) throw new Error('Bu sayfada yazılabilir sütun yok.');
  var ilk = alan[0];
  if (ilk.c === 1 && (ilk.tur === 'tarih' || ilk.tur === 'zaman') && !d.deger[1]) throw new Error(ilk.b + ' yazılmadı.');
  if (!alan.some(function (a) { return a.tur !== 'sira' && a.tur !== 'tarih' && a.tur !== 'zaman' && String(d.deger[a.c] || '') !== ''; }))
    throw new Error('Tarih ve numaradan başka hiçbir bilgi yazılmadı.');
  vmStokDenetle_(ss, alan, d.deger);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    if (VM_GUNLUK_.indexOf(d.sayfa) >= 0 && ilk.c === 1 && d.deger[1]) {
      var ayni = vmAyniTarih_(sh, vmTarih_(d.deger[1]));
      if (ayni) throw new Error('Bu tarihin kaydı ' + d.sayfa + ' sayfasında zaten var (satır ' + ayni + '). Düzeltme gerekiyorsa o satırı doğrudan düzeltin.');
    }
    var r = vmBosSatir_(sh), yeniNo = '';
    alan.forEach(function (a) {
      var v = String(d.deger[a.c] == null ? '' : d.deger[a.c]).trim();
      if (v === '' && a.tur === 'sira') v = vmSiraNo_(sh, a.c);
      if (v === '') return;
      var cell = sh.getRange(r, a.c);
      if (a.tur === 'sira') { cell.setNumberFormat('@').setValue(v); yeniNo = v; }
      else if (a.tur === 'zaman') { var z = v.split('T'), t = vmTarih_(z[0]), hm = String(z[1] || '0:0').split(':'); t.setHours(+hm[0], +hm[1]); cell.setValue(t); }
      else if (a.tur === 'tarih') cell.setValue(vmTarih_(v));
      else if (a.tur === 'kimlik') cell.setNumberFormat('@').setValue(v);
      else if (/^-?\d+([.,]\d+)?$/.test(v)) cell.setValue(Number(v.replace(',', '.')));
      else cell.setValue(v);
    });
    return 'Kaydedildi (' + d.sayfa + ', satır ' + r + (yeniNo ? ', no ' + yeniNo : '') + '). Aynı türden sonraki kayıt için yalnızca numaraları değiştirip yeniden Kaydet\'e basabilirsiniz.';
  } finally { lock.releaseLock(); }
}

/** A sütununda aynı tarih varsa satır numarası, yoksa 0. */
function vmAyniTarih_(sh, t) {
  var n = sh.getLastRow();
  if (n < 2) return 0;
  var a = sh.getRange(2, 1, n - 1, 1).getValues(), k = t.toDateString();
  for (var i = 0; i < a.length; i++) if (a[i][0] instanceof Date && a[i][0].toDateString() === k) return i + 2;
  return 0;
}

/** Depodan kullanım: malzeme çiftliğin deposunda olmalı, kullanılan miktar kalanı aşmamalı. */
function vmStokDenetle_(ss, alan, deger) {
  var ma = alan.filter(function (a) { return a.tur === 'stok'; })[0];
  if (!ma) return;
  var malz = String(deger[ma.c] || '').trim();
  if (!malz) return;
  function v(b) { var a = alan.filter(function (x) { return x.b === b; })[0]; return a ? String(deger[a.c] || '').trim() : ''; }
  function n(b) { var x = Number(v(b).replace(',', '.')); return isNaN(x) ? 0 : x; }
  var cf = v('ÇİFTLİK').toLocaleUpperCase('tr-TR');
  if (!cf) throw new Error('Depodan malzeme için önce ÇİFTLİK seçilmelidir.');
  var stok = (vmStoklar_(vmListeler_(ss))[cf] || []).filter(function (r) { return r[0] === malz; })[0];
  if (!stok) throw new Error('"' + malz + '" ' + cf + ' deposunda kayıtlı değil; listeden seçin.');
  var kul = n('DEKARA MİKTAR') > 0 && n('UYGULANAN DEKAR') > 0 ? n('DEKARA MİKTAR') * n('UYGULANAN DEKAR') : n('TOPLU MİKTAR (dekar dışı)');
  if (!(kul > 0)) throw new Error('Kullanılan miktar yazılmadı: dekara miktar ve uygulanan dekar girin.');
  if (kul > stok[1] + 1e-9) throw new Error('Depoda yeterli stok yok: ' + malz + ' kalan ' + stok[1].toLocaleString('tr-TR') + ' ' + stok[2] + ', kullanılmak istenen ' + kul.toLocaleString('tr-TR') + '.');
}

/* ---------- Tedavi sonucunu güncelle ---------- */
function vetSonucAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sayfa = VM_TEDAVI_.filter(function (n) { return ss.getSheetByName(n); });
  if (!sayfa.length) { SpreadsheetApp.getUi().alert('Bu dosyada TEDAVİ sayfası yok.'); return; }
  var secenek = (vmListeler_(ss)['Tedavi sonucu'] || []).slice().sort(function (a, b) { return (a === 'Tedavi sürüyor') - (b === 'Tedavi sürüyor'); });
  var veri = JSON.stringify({ s: sayfa, o: secenek, bugun: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'yyyy-MM-dd') }).replace(/</g, '\\u003c');
  var html = VM_STIL_ + '<style>#liste{max-height:330px;overflow-y:auto}td input{width:auto}tr.sec{background:#e6f2ea}</style>' +
    '<div class="izgara"><div><label>Sayfa</label><select id="sayfa" onchange="yukle()"></select></div>' +
    '<div><label>Küpe / tasma no ile süz</label><input id="kupe" oninput="ciz()" placeholder="Boş bırakılırsa tümü"></div></div>' +
    '<label style="font-weight:normal"><input type="checkbox" id="hepsi" style="width:auto" onchange="yukle()"> Sonucu girilmiş kayıtları da göster (düzeltme için)</label>' +
    '<div id="liste"></div>' +
    '<div class="izgara"><div><label>Seçilenlerin sonucu</label><select id="sonuc"></select></div>' +
    '<div><label>Bitiş tarihi</label><input type="date" id="bitis"></div></div>' +
    '<button id="btn" onclick="kaydet()">Seçilenleri kaydet</button><div id="sonucYaz"></div>' +
    '<script>var V=' + veri + ',L=[];function el(t,x){var e=document.createElement(t);if(x!=null)e.textContent=x;return e;}' +
    'var sel=document.getElementById("sayfa");V.s.forEach(function(n){sel.appendChild(el("option",n));});' +
    'V.o.forEach(function(o){document.getElementById("sonuc").appendChild(el("option",o));});document.getElementById("bitis").value=V.bugun;' +
    'function yaz(m,h){var r=document.getElementById("sonucYaz");r.style.color=h?"#b00020":"#1f6b3a";r.textContent=m;}' +
    'function yukle(m){yaz("Tedavideki hayvanlar yükleniyor…");document.getElementById("liste").innerHTML="";' +
    'var h=document.getElementById("hepsi").checked;' +
    'google.script.run.withSuccessHandler(function(x){L=x;ciz();var a=L.filter(function(k){return !k.sonuc||k.sonuc=="Tedavi sürüyor";}).length;' +
    'yaz((m?m+" ":"")+(h?L.length+" kayıt listelendi ("+a+" hayvan tedavide).":a?a+" hayvan tedavide.":"Tedavisi süren hayvan yok. Önceki sonuçları düzeltmek için yukarıdaki kutuyu işaretleyin."),!L.length&&!m);})' +
    '.withFailureHandler(function(e){yaz(e.message,1);}).vetTedaviAra(sel.value,"",h);}' +
    'function nrm(t){return String(t).replace(/\\s+/g,"").toLocaleUpperCase("tr");}' +
    'function ciz(){var q=nrm(document.getElementById("kupe").value),d=document.getElementById("liste");d.innerHTML="";' +
    'var G=L.filter(function(k){return !q||nrm(k.kupe).indexOf(q)>=0||nrm(k.tasma).indexOf(q)>=0;});if(!G.length)return;' +
    'var t=el("table"),h=t.insertRow(),th=el("th"),hep=el("input");hep.type="checkbox";hep.title="Tümünü seç";th.appendChild(hep);h.appendChild(th);' +
    '["Tarih","Gün","Tasma","Küpe no","Konum","Teşhis","Şimdiki sonuç"].forEach(function(x){h.appendChild(el("th",x));});' +
    'G.forEach(function(k){var r=t.insertRow(),c=el("input");c.type="checkbox";c.checked=!!k.s;c.onchange=function(){k.s=c.checked;r.className=c.checked?"sec":"";};' +
    'r.className=k.s?"sec":"";r.insertCell().appendChild(c);[k.tarih,k.gun,k.tasma,k.kupe,k.konum,k.teshis,k.sonuc||"—"].forEach(function(x){r.insertCell().textContent=x;});' +
    'r.cells[1].onclick=r.cells[3].onclick=r.cells[4].onclick=function(){c.click();};});' +
    'hep.onchange=function(){G.forEach(function(k){k.s=hep.checked;});ciz();};d.appendChild(t);}' +
    'function kaydet(){var S=L.filter(function(k){return k.s;});if(!S.length){yaz("Listeden en az bir hayvan seçin.",1);return;}' +
    'var b=document.getElementById("btn");b.disabled=true;yaz("Kaydediliyor…");' +
    'google.script.run.withSuccessHandler(function(m){b.disabled=false;yukle(m);})' +
    '.withFailureHandler(function(e){b.disabled=false;yaz(e.message,1);})' +
    '.vetSonucToplu(sel.value,S.map(function(k){return{r:k.r,kupe:k.kupe};}),document.getElementById("sonuc").value,document.getElementById("bitis").value);}' +
    'yukle();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(820).setHeight(640), 'Tedavi sonucunu güncelle');
}

function vmSutun_(sh) {
  var bas = sh.getRange(1, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (b) { return String(b).trim(); });
  var konum = bas.indexOf('KONUM / GRUP'); if (konum < 0) konum = bas.indexOf('KONUM');
  return { kupe: bas.indexOf('KÜPE NO'), tasma: bas.indexOf('TASMA NO'), konum: konum, teshis: bas.indexOf('TEŞHİS'),
    sonuc: bas.indexOf('SONUÇ'), bitis: bas.indexOf('BİTİŞ TARİHİ'), n: bas.length };
}

function vmNo_(x) { return String(x).replace(/\s+/g, '').toLocaleUpperCase('tr-TR'); }

/** Sonucu girilmemiş (boş ya da "Tedavi sürüyor") tedaviler; hepsi=true ise sonuçlananlar da (düzeltme). Küpe yazılırsa yalnızca o küpe. */
function vetTedaviAra(sayfa, kupe, hepsi) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(sayfa);
  if (VM_TEDAVI_.indexOf(sayfa) < 0 || !sh) throw new Error('Sayfa bulunamadı: ' + sayfa);
  var k = vmSutun_(sh), son = vmBosSatir_(sh) - 1;
  if (k.kupe < 0 || k.sonuc < 0) throw new Error(sayfa + ' sayfasında KÜPE NO ya da SONUÇ başlığı yok.');
  if (son < 2) return [];
  var v = sh.getRange(2, 1, son - 1, k.n).getValues(), aranan = vmNo_(kupe || ''), tz = Session.getScriptTimeZone(), bugun = new Date(), L = [];
  v.forEach(function (r, i) {
    var s = String(r[k.sonuc]).trim();
    if (!String(r[k.kupe]).trim() || (aranan && vmNo_(r[k.kupe]) !== aranan) || (!hepsi && s && s !== 'Tedavi sürüyor')) return;
    var t = r[0] instanceof Date ? r[0] : null;
    L.push({ r: i + 2, kupe: String(r[k.kupe]), tasma: k.tasma >= 0 ? String(r[k.tasma]) : '', konum: k.konum >= 0 ? String(r[k.konum]) : '',
      tarih: t ? Utilities.formatDate(t, tz, 'dd.MM.yyyy') : String(r[0]), gun: t ? Math.floor((bugun - t) / 864e5) : '',
      teshis: k.teshis >= 0 ? String(r[k.teshis]) : '', sonuc: s });
  });
  return L;
}

/** Seçilen tedavi satırlarına aynı sonucu (ve varsa bitiş tarihini) yazar. Satır başka kayda kaymışsa yazmaz. */
function vetSonucToplu(sayfa, liste, sonuc, bitis) {
  var sh = SpreadsheetApp.getActiveSpreadsheet().getSheetByName(sayfa);
  if (VM_TEDAVI_.indexOf(sayfa) < 0 || !sh) throw new Error('Sayfa bulunamadı: ' + sayfa);
  if (!sonuc) throw new Error('Sonuç seçilmedi.');
  if (!liste || !liste.length) throw new Error('Hayvan seçilmedi.');
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var k = vmSutun_(sh), yaz = 0, atla = [];
    liste.forEach(function (x) {
      if (vmNo_(sh.getRange(x.r, k.kupe + 1).getValue()) !== vmNo_(x.kupe)) { atla.push(x.kupe); return; }
      sh.getRange(x.r, k.sonuc + 1).setValue(sonuc);
      // "Tedavi sürüyor" seçilirse (düzeltme) bitiş tarihi silinir.
      if (k.bitis >= 0) { if (sonuc === 'Tedavi sürüyor') sh.getRange(x.r, k.bitis + 1).clearContent(); else if (bitis) sh.getRange(x.r, k.bitis + 1).setValue(vmTarih_(bitis)); }
      yaz++;
    });
    return yaz + ' hayvanın sonucu "' + sonuc + '" olarak kaydedildi.' + (atla.length ? ' Sayfa değiştiği için atlananlar: ' + atla.join(', ') + '.' : '');
  } finally { lock.releaseLock(); }
}


/* ---------- Tarımsal faaliyet ekle (tarım icmali: çiftlik sayfalarına gün gün) ---------- */
/** Çiftlik faaliyet sayfaları: başlık satırında TARİH, ÜRÜN ve UYGULAMA bulunan sayfalar (veterinerdeki SENKRONİZASYON sayılmaz). */
function tfSayfalar_(ss) {
  return ss.getSheets().filter(function (sh) {
    if (VM_HARIC_.indexOf(sh.getName()) >= 0 || sh.getLastColumn() < 3) return false;
    var b = sh.getRange(vmBaslikSatiri_(sh), 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
    return b.indexOf('TARİH') >= 0 && b.indexOf('ÜRÜN') >= 0 && b.some(function (x) { return x === 'UYGULAMA'; });
  });
}

function tfFormuAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), l = vmListeler_(ss), sayfalar = tfSayfalar_(ss).map(function (s) { return s.getName(); });
  var aktif = ss.getActiveSheet().getName();
  var pl = vmParseller_(l), tarla = {};
  // Çiftlik sayfası adı ("ŞEKER SÜT") → Listeler'deki çiftlik adı ("ŞEKERSÜT")
  sayfalar.forEach(function (n) { tarla[n] = pl[n.replace(/\s+/g, '').toLocaleUpperCase('tr-TR')] || l['Parsel (tümü)'] || []; });
  // Tarımsal işlemler: Listeler › "Tarımsal işlem grubu" + "Tarımsal işlem" (aynı satırda); liste personel tarafından genişletilebilir.
  var ig = l['Tarımsal işlem grubu'] || [], il = l['Tarımsal işlem'] || [], islem = il.map(function (x, i) { return [ig[i] || 'Diğer', x]; });
  // Girdi malzemeleri (Listeler › Girdi malzemesi / Girdi birimi): seçilen malzeme ÜRÜN MALİYET'e de yazılır (stoktan düşer).
  var mz = l['Girdi malzemesi'] || [], mb = l['Girdi birimi'] || [], birim = {};
  mz.forEach(function (m, i) { birim[m] = mb[i] || ''; });
  var veri = JSON.stringify({ s: sayfalar, a: sayfalar.indexOf(aktif) >= 0 ? aktif : sayfalar[0], u: l['Ürün'] || [], t: tarla, i: islem, m: mz, b: birim,
    bugun: Utilities.formatDate(new Date(), 'Europe/Istanbul', 'yyyy-MM-dd') }).replace(/</g, '\\u003c');
  var html = VM_STIL_ + '<style>.satir{border:1px solid #ddd;border-radius:6px;padding:6px 8px;margin-top:8px}.sil{background:#999;margin:4px 0 0;padding:4px 10px;font-size:12px}' +
    '.ikinci{background:#fff;color:#3d7a55;border:1px solid #3d7a55}</style>' +
    '<div class="izgara"><div><label>Çiftlik</label><select id="cf"></select></div><div><label>Tarih</label><input type="date" id="tarih"></div></div>' +
    '<label style="font-weight:normal"><input type="checkbox" id="yok" style="width:auto" onchange="yokDegisti()"> Bu gün zirai faaliyet yapılmadı</label>' +
    '<div id="satirlar"></div><button class="ikinci" id="ekle" onclick="satirEkle()">+ Faaliyet satırı ekle</button>' +
    '<div class="not">Her faaliyet bir satır olarak yazılır. Tarımsal işlem, tarla (parsel) ve ürün listeden seçilir; listede olmayan işlem için "Diğer" seçilip yazılır; gübre, ilaç ve tohum listeden seçilip dekara miktar girilirse ÜRÜN MALİYET\'e de yazılır ve depodan düşer; dekar her satıra yazılır. İşlem hangi tarlada yapıldıysa o tarla seçilir. Tarla hazırlığında ekilecek ürün yazılır. Açıklamaya kişi adı yazılmaz.</div>' +
    '<button id="btn" onclick="kaydet()">Kaydet</button><div id="sonuc"></div>' +
    '<datalist id="urunler"></datalist><datalist id="tarlalar"></datalist><datalist id="malzemeler"></datalist>' +
    '<script>var V=' + veri + ';function el(t){return document.createElement(t);}' +
    'var cf=document.getElementById("cf");V.s.forEach(function(n){var o=el("option");o.textContent=n;cf.appendChild(o);});cf.value=V.a;' +
    'function tarlaKur(){var d=document.getElementById("tarlalar");d.innerHTML="";(V.t[cf.value]||[]).forEach(function(u){var o=el("option");o.value=u;d.appendChild(o);});}cf.onchange=tarlaKur;tarlaKur();' +
    'document.getElementById("tarih").value=V.bugun;var dl=document.getElementById("urunler");V.u.forEach(function(u){var o=el("option");o.value=u;dl.appendChild(o);});' +
    'var dm=document.getElementById("malzemeler");V.m.forEach(function(u){var o=el("option");o.value=u;dm.appendChild(o);});' +
    'var A=[["urun","Ürün","text"],["alan","Zirai alan (da)","number"],["uygulama","Tarımsal işlem","islem"],["gubre","Kullanılan gübre / ilaç / tohum","malzeme"],["parsel","Parsel","text"],["aciklama","Açıklama","text"]];' +
    'function islemKutusu(w){var x=el("select"),y=el("input");x.dataset.k="uygulama";y.dataset.k="uygulamaDiger";y.placeholder="İşlemi yazın";y.style.display="none";y.style.marginTop="4px";' +
    'var o=el("option");o.value="";o.textContent="— işlem seçin —";x.appendChild(o);var gr={};V.i.forEach(function(r){if(!gr[r[0]]){gr[r[0]]=el("optgroup");gr[r[0]].label=r[0];x.appendChild(gr[r[0]]);}var p=el("option");p.textContent=r[1];gr[r[0]].appendChild(p);});' +
    'o=el("option");o.value="__diger";o.textContent="Diğer (listede yok)…";x.appendChild(o);x.onchange=function(){y.style.display=x.value=="__diger"?"":"none";};w.appendChild(x);w.appendChild(y);}' +
    'function malzemeKutusu(w){var x=el("input"),y=el("input"),b=el("span");x.dataset.k="malzeme";x.setAttribute("list","malzemeler");x.placeholder="Listeden seçin (yoksa yazın)";' +
    'y.dataset.k="doz";y.type="number";y.step="any";y.placeholder="Dekara miktar";y.style.width="60%";y.style.marginTop="4px";b.style.marginLeft="6px";' +
    'x.oninput=function(){b.textContent=V.b[x.value.trim()]?V.b[x.value.trim()]+"/da":"";};w.appendChild(x);w.appendChild(y);w.appendChild(b);}' +
    'function satirEkle(){var d=el("div");d.className="satir";var g=el("div");g.className="izgara";A.forEach(function(a){var w=el("div"),l=el("label");l.textContent=a[1];if(a[2]=="islem"){w.appendChild(l);islemKutusu(w);g.appendChild(w);return;}if(a[2]=="malzeme"){w.appendChild(l);malzemeKutusu(w);g.appendChild(w);return;}var x=el("input");x.type=a[2];x.dataset.k=a[0];' +
    'if(a[2]=="number")x.step="any";if(a[0]=="urun")x.setAttribute("list","urunler");if(a[0]=="parsel")x.setAttribute("list","tarlalar");w.appendChild(l);w.appendChild(x);g.appendChild(w);});d.appendChild(g);' +
    'var s=el("button");s.className="sil";s.textContent="Satırı sil";s.onclick=function(){d.remove();};d.appendChild(s);document.getElementById("satirlar").appendChild(d);}' +
    'function yokDegisti(){var y=document.getElementById("yok").checked;document.getElementById("satirlar").style.display=y?"none":"";document.getElementById("ekle").style.display=y?"none":"";}' +
    'function kaydet(){var d={sayfa:cf.value,tarih:document.getElementById("tarih").value,yok:document.getElementById("yok").checked,satirlar:[]};' +
    'if(!d.yok)document.querySelectorAll(".satir").forEach(function(s){var r={};s.querySelectorAll("input,select").forEach(function(x){r[x.dataset.k]=x.value.trim();});if(r.uygulama=="__diger")r.uygulama=r.uygulamaDiger||"";delete r.uygulamaDiger;if(r.malzeme)r.gubre=r.malzeme+(r.doz?" "+r.doz+" "+((V.b[r.malzeme]||"")+"/da").trim():"");if(r.urun||r.uygulama||r.gubre||r.aciklama)d.satirlar.push(r);});' +
    'var r=document.getElementById("sonuc");r.style.color="#333";r.textContent="Kaydediliyor…";document.getElementById("btn").disabled=true;' +
    'google.script.run.withSuccessHandler(function(m){r.style.color="#1f6b3a";r.textContent=m;document.getElementById("btn").disabled=false;document.getElementById("satirlar").innerHTML="";satirEkle();})' +
    '.withFailureHandler(function(e){r.style.color="#b00020";r.textContent=e.message;document.getElementById("btn").disabled=false;}).tfKaydet(d);}' +
    'satirEkle();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(720).setHeight(720), 'Tarımsal faaliyet ekle');
}

function tfKaydet(d) {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), sh = ss.getSheetByName(d.sayfa);
  if (!sh || tfSayfalar_(ss).map(function (s) { return s.getName(); }).indexOf(d.sayfa) < 0) throw new Error('Çiftlik sayfası bulunamadı: ' + d.sayfa);
  if (!d.tarih) throw new Error('Tarih seçilmedi.');
  if (!d.yok && !d.satirlar.length) throw new Error('Faaliyet yazılmadı. Faaliyet yoksa "Bu gün zirai faaliyet yapılmadı" kutusunu işaretleyin.');
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  function sut(re) { for (var i = 0; i < bas.length; i++) if (re.test(bas[i])) return i + 1; return 0; }
  var c = { tarih: sut(/^TARİH$/), urun: sut(/^ÜRÜN$/), alan: sut(/ALAN|DEKAR/), uygulama: sut(/^UYGULAMA$/), gubre: sut(/GÜBRELEME|İLAÇLAMA/),
    parsel: sut(/^PARSEL$/), aciklama: sut(/^AÇIKLAMA$/) };
  var satirlar = d.yok ? [{ aciklama: 'ZİRAİ FAALİYET YAPILMAMIŞTIR.' }] : d.satirlar;
  var mal = tfMaliyetSatirlari_(ss, d, satirlar);
  var lock = LockService.getDocumentLock(); lock.waitLock(20000);
  try {
    var r = vmBosSatir_(sh), t = vmTarih_(d.tarih);
    satirlar.forEach(function (x, i) {
      var v = []; for (var j = 0; j < bas.length; j++) v.push(null);
      function koy(k, deger) { if (c[k] && deger !== undefined && deger !== '') v[c[k] - 1] = deger; }
      koy('tarih', t); koy('urun', x.urun); koy('uygulama', x.uygulama); koy('gubre', x.gubre); koy('parsel', x.parsel); koy('aciklama', x.aciklama);
      if (x.alan) koy('alan', Number(String(x.alan).replace(',', '.')));
      v.forEach(function (deger, j) { if (deger !== null) sh.getRange(r + i, j + 1).setValue(deger); });
    });
    var mn = tfMaliyetYaz_(ss, mal);
    return (mn ? 'ÜRÜN MALİYET\'e ' + mn + ' malzeme satırı yazıldı. ' : '') + d.sayfa + ' · ' + d.tarih.split('-').reverse().join('.') + ': ' + (d.yok ? 'faaliyet yapılmadı olarak kaydedildi.' : satirlar.length + ' faaliyet kaydedildi (satır ' + r + (satirlar.length > 1 ? '–' + (r + satirlar.length - 1) : '') + ').');
  } finally { lock.releaseLock(); }
}

/** Günlük faaliyette Listeler'deki girdi malzemesi seçilip dekara miktar girilen satırlar → ÜRÜN MALİYET satırları.
 * Gider kalemi işlemden belirlenir; tutar ve stok alış fiyatı ÜRÜN MALİYET'teki formüllerle hesaplanır. Kişisel veri yoktur. */
var TF_GIDER_ = [[/^Taban gübresi/, 'Taban gübresi'], [/^Üst gübre/, 'Üst gübre (%46 üre)'], [/^Yaprak gübresi/, 'Makro-mikro element'],
  [/fertigasyon/i, 'Sıvı gübre'], [/serimi/, 'Gübre serimi'], [/ilaçlaması|mücadelesi/, 'İlaç ve ilaçlama'], [/ekim|dikim/i, 'Tohum']];
function tfMaliyetSatirlari_(ss, d, satirlar) {
  var l = vmListeler_(ss), mz = l['Girdi malzemesi'] || [], mb = l['Girdi birimi'] || [], cf = d.sayfa.replace(/\s+/g, '').toLocaleUpperCase('tr-TR');
  var o = [];
  satirlar.forEach(function (x) {
    var i = mz.indexOf(String(x.malzeme || '').trim()), doz = Number(String(x.doz || '').replace(',', '.'));
    if (i < 0 || !(doz > 0)) return;
    var alan = Number(String(x.alan || '').replace(',', '.'));
    if (!(alan > 0)) throw new Error(x.malzeme + ' için zirai alan (da) girilmedi; kullanılan miktar dekarla hesaplanır.');
    var gk = 'Diğer';
    for (var k = 0; k < TF_GIDER_.length; k++) if (TF_GIDER_[k][0].test(String(x.uygulama || ''))) { gk = TF_GIDER_[k][1]; break; }
    o.push({ tarih: vmTarih_(d.tarih), cf: cf, parsel: x.parsel || '', urun: x.urun || '', gk: gk, malzeme: mz[i], doz: doz, alan: alan, birim: mb[i] || '' });
  });
  return o;
}
function tfMaliyetYaz_(ss, mal) {
  if (!mal.length) return 0;
  var sh = ss.getSheetByName('ÜRÜN MALİYET');
  if (!sh) throw new Error('ÜRÜN MALİYET sayfası bulunamadı; malzeme satırı yazılamadı.');
  var bas = sh.getRange(1, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  function c(ad) { return bas.indexOf(ad) + 1; }
  var r = vmBosSatir_(sh);
  mal.forEach(function (m, i) {
    [['TARİH', m.tarih], ['ÇİFTLİK', m.cf], ['PARSEL / TARLA', m.parsel], ['ÜRÜN', m.urun], ['GİDER KALEMİ', m.gk], ['MALZEME', m.malzeme],
      ['DEKARA MİKTAR', m.doz], ['UYGULANAN DEKAR', m.alan], ['BİRİM', m.birim], ['AÇIKLAMA', 'Günlük faaliyet formundan']].forEach(function (k) {
      if (c(k[0]) && k[1] !== '') sh.getRange(r + i, c(k[0])).setValue(k[1]);
    });
  });
  return mal.length;
}

/* ---------- Tarla listesi çiftliğe göre (tarım icmali) ---------- */
/** ÇİFTLİK hücresi değişince aynı satırdaki tarla (PARSEL) kutusunun listesi o çiftliğin tarlalarına daralır.
 * Basit tetikleyici: yalnızca bu dosyada çalışır, dışarıya veri göndermez. */
/** Menü: ÜRÜN GELİŞİM satırlarını TARLA HARİTASI'na göre tamamlar. */
function ugSatirlariGuncelle() {
  var n = ugSatirlariTamamla_(SpreadsheetApp.getActiveSpreadsheet());
  SpreadsheetApp.getActiveSpreadsheet().toast(n ? n + ' yeni satır açıldı.' : 'Tüm tarla + ürün satırları zaten açık.', 'Ürün gelişim', 5);
}

/**
 * ÜRÜN GELİŞİM: TARLA HARİTASI'ndaki her tarla + ürün için bir satır (ÇİFTLİK, ÜRÜN, PARSEL / TARLA) açar.
 * İki ürünlü tarla ("Arpa:110+Buğday:290") iki satır olur; ürün adı Listeler › Ürün listesinden tanınır
 * (listede olmayan "ISLAH EDİLEN ALAN" gibi kullanımlar atlanır). Var olan satırlara dokunulmaz, satır silinmez;
 * yeni satırlar son dolu satırın altına eklenir. Ekilen dekar sayfadaki formülle TARLA HARİTASI'ndan gelir.
 */
function ugSatirlariTamamla_(ss) {
  var ug = ss.getSheetByName('ÜRÜN GELİŞİM'), ps = ss.getSheetByName('TARLA HARİTASI'), ls = ss.getSheetByName('Listeler');
  if (!ug || !ps || !ls || ps.getLastRow() < 2) return 0;
  function b_(x) { return String(x).trim().toLocaleUpperCase('tr-TR'); }
  var urunler = ls.getRange(2, 1, Math.max(ls.getLastRow() - 1, 1), 1).getValues()
    .map(function (r) { return String(r[0]).trim(); }).filter(String)
    .sort(function (a, b) { return b.length - a.length; });
  var p = ps.getRange(1, 1, ps.getLastRow(), ps.getLastColumn()).getValues(), h = p[0].map(function (x) { return String(x).trim(); });
  var iC = h.indexOf('ÇİFTLİK'), iT = h.indexOf('PARSEL'), iU = h.indexOf('ÜRÜN');
  var gh = ug.getRange(1, 1, 1, ug.getLastColumn()).getValues()[0].map(function (x) { return String(x).trim(); });
  var gC = gh.indexOf('ÇİFTLİK'), gU = gh.indexOf('ÜRÜN'), gT = gh.indexOf('PARSEL / TARLA');
  if (iC < 0 || iT < 0 || iU < 0 || gC < 0 || gU !== gC + 1 || gT !== gC + 2) return 0;
  var son = ug.getLastRow(), var_ = {}, dolu = 1;
  if (son > 1) ug.getRange(2, gC + 1, son - 1, 3).getValues().forEach(function (r, i) {
    if (String(r[0]).trim() || String(r[1]).trim() || String(r[2]).trim()) dolu = i + 2;
    var_[b_(r[0]) + '|' + b_(r[1]) + '|' + b_(r[2])] = 1;
  });
  var yeni = [];
  p.slice(1).forEach(function (r) {
    var c = String(r[iC]).trim(), t = String(r[iT]).trim();
    if (!c || !t) return;
    c = thCiftlik_(c);
    thUrunMetni_(r[iU]).split('+').forEach(function (parca) {
      var s = b_(parca), ad = urunler.filter(function (u) { return s.indexOf(b_(u)) === 0; })[0];
      if (!ad) return;
      var k = b_(c) + '|' + b_(ad) + '|' + b_(t);
      if (var_[k]) return;
      var_[k] = 1;
      yeni.push([c, ad, t]);
    });
  });
  if (yeni.length) ug.getRange(dolu + 1, gC + 1, yeni.length, 3).setValues(yeni);
  return yeni.length;
}

/**
 * TARLA HARİTASI sayfasında açılan yeni tarla ya da ürün ÜRÜN GELİŞİM'e anında eklenir (alanlar formülle gelir).
 * Haritaya (uygulama) saatlik eşitlemede ya da Anlık güncellemede geçer.
 * Yüklenebilir onEdit tetikleyicisi dosya sahibi adına çalışır. Bir kez kurulur.
 */
function thAktarimKur() {
  var ss = SpreadsheetApp.getActiveSpreadsheet();
  var kurulu = ScriptApp.getProjectTriggers().some(function (t) { return t.getHandlerFunction() === 'thDuzenleme'; });
  if (!kurulu) ScriptApp.newTrigger('thDuzenleme').forSpreadsheet(ss).onEdit().create();
  var n = ugSatirlariTamamla_(ss);
  ss.toast('Anlık aktarım etkin (' + n + ' yeni satır açıldı).', 'Tarla haritası', 6);
}

function thDuzenleme(e) {
  var r = e && e.range;
  if (!r || r.getSheet().getName() !== 'TARLA HARİTASI' || r.getLastRow() < 2) return;
  try { ugSatirlariTamamla_(r.getSheet().getParent()); } catch (err) { /* ürün gelişim satırları açılışta tamamlanır */ }
}

/** "Arpa:230+Buğday:230/140,50" → "ARPA 230 da + BUĞDAY 230 da" (sunucudaki tiUrunMetni_ ile aynı kural). */
function thUrunMetni_(ur) {
  var ozel = { 'silajlık mısır': 'MISIR SİLAJI', 'yağlık ayçiçeği': 'AYÇİÇEĞİ' };
  function ad(x) {
    var p = String(x).split('#'), a = p[0].trim();
    a = ozel[a.toLocaleLowerCase('tr')] || a.toLocaleUpperCase('tr');
    return p[1] ? a + ' (' + p[1].trim() + ')' : a;
  }
  var par = String(ur).replace(/\/[^+]*$/, '').trim().split('+');
  if (par.length < 2) return ad(par[0].replace(/:.*$/, ''));
  return par.map(function (x) { var m = x.split(':'); return ad(m[0]) + (m[1] ? ' ' + m[1].trim() + ' da' : ''); }).join(' + ');
}

function thCiftlik_(x) {
  var k = String(x).trim().toLocaleLowerCase('tr');
  if (k.indexOf('şeker') === 0 || k.indexOf('fethiye') >= 0) return 'ŞEKERSÜT';
  if (k.indexOf('aslım') >= 0) return 'ASLIM';
  if (k.indexOf('taşağıl') >= 0 || k.indexOf('ormanlık') >= 0) return 'TAŞAĞIL';
  if (k.indexOf('fidanlık') >= 0) return 'FİDANLIK';
  return String(x).trim().toLocaleUpperCase('tr');
}

function onEdit(e) {
  try { tfTarlaListesiDaralt_(e.range); } catch (err) { /* düzenlemeyi engellemesin */ }
  try { tfMalzemeListesiDaralt_(e.range); } catch (err) { /* düzenlemeyi engellemesin */ }
}

/** ÜRÜN MALİYET: ÇİFTLİK seçilince aynı satırdaki MALZEME listesi o çiftliğin deposundaki malzemelere daralır; liste dışı ad kabul edilmez. */
function tfMalzemeListesiDaralt_(rng) {
  var sh = rng.getSheet();
  if (sh.getLastColumn() < 2) return;
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var cc = bas.indexOf('ÇİFTLİK') + 1, mc = bas.indexOf('MALZEME') + 1;
  if (!cc || !mc || bas.indexOf('DEKARA MİKTAR') < 0 || rng.getColumn() > cc || rng.getLastColumn() < cc) return;
  var ls = sh.getParent().getSheetByName('Listeler');
  if (!ls) return;
  var lb = ls.getRange(1, 1, 1, ls.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var tum = lb.indexOf('Girdi malzemesi') + 1;
  var r0 = Math.max(rng.getRow(), hs + 1), r1 = rng.getLastRow();
  if (r1 < r0) return;
  sh.getRange(r0, cc, r1 - r0 + 1, 1).getDisplayValues().forEach(function (x, k) {
    var c = lb.indexOf('Stok – ' + String(x[0]).trim().toLocaleUpperCase('tr-TR')) + 1 || tum;
    if (!c) return;
    var kural = SpreadsheetApp.newDataValidation().requireValueInRange(ls.getRange(2, c, 149, 1), true).setAllowInvalid(false)
      .setHelpText('Bu çiftliğin deposundaki malzemelerden seçin.').build();
    sh.getRange(r0 + k, mc).setDataValidation(kural);
  });
}

function tfTarlaListesiDaralt_(rng) {
  var sh = rng.getSheet();
  if (sh.getName() === 'PARSEL' || VM_HARIC_.indexOf(sh.getName()) >= 0 || sh.getLastColumn() < 2) return;
  var hs = vmBaslikSatiri_(sh), bas = sh.getRange(hs, 1, 1, sh.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var cc = bas.indexOf('ÇİFTLİK') + 1, pc = 0;
  for (var i = 0; i < bas.length; i++) if (/^PARSEL( \/ TARLA)?$/.test(bas[i])) { pc = i + 1; break; }
  if (!cc || !pc || rng.getColumn() > cc || rng.getLastColumn() < cc) return;
  var ls = sh.getParent().getSheetByName('Listeler');
  if (!ls) return;
  var lb = ls.getRange(1, 1, 1, ls.getLastColumn()).getDisplayValues()[0].map(function (x) { return String(x).trim(); });
  var tum = lb.indexOf('Parsel (tümü)') + 1;
  var r0 = Math.max(rng.getRow(), hs + 1), r1 = rng.getLastRow();
  if (r1 < r0) return;
  var cfl = sh.getRange(r0, cc, r1 - r0 + 1, 1).getDisplayValues();
  cfl.forEach(function (x, k) {
    var c = lb.indexOf('Parsel – ' + String(x[0]).trim().toLocaleUpperCase('tr-TR')) + 1 || tum;
    if (!c) return;
    var kural = SpreadsheetApp.newDataValidation().requireValueInRange(ls.getRange(2, c, 199, 1), true).setAllowInvalid(true).build();
    sh.getRange(r0 + k, pc).setDataValidation(kural);
  });
}

/* ---------- Rapor hazırla (veteriner dosyaları) ---------- */
/** Kişi adı içeren sütunlar rapora alınmaz (KVKK). */
var VR_KISI_ = /UYGULAMA YAPAN|SORUMLU|TOHUMLAYAN|EKSPER|UYGULAYAN/;
/** Bölümler: sayfa, başlık, dağılım (tek alan ya da [neden, sonuç] çapraz), toplanacak adet sütunu, liste sütunları. */
var VR_BOLUM_ = [
  { s: 'DOĞUM', b: 'DOĞUMLAR', d: ['İKİZ / TEK', 'DÜVE / İNEK'], buz: true,
    l: ['DOĞUM TARİHİ', 'TASMA NO', 'KÜPE NO', 'DÜVE / İNEK', 'İKİZ / TEK', 'BUZAĞI 1 CİNSİYET', 'BUZAĞI 1 DURUM', 'BUZAĞI 2 CİNSİYET', 'BUZAĞI 2 DURUM', 'AÇIKLAMA'] },
  { s: 'ABORT - ÖLÜ DOĞUM', b: 'ABORT VE ÖLÜ DOĞUM', d: ['TÜR', 'DÜVE / İNEK'],
    l: ['TARİH', 'TÜR', 'TASMA NO', 'KÜPE NO', 'DÜVE / İNEK', 'LAKTASYON SAYISI', 'GEBELİK GÜNÜ', 'CİNSİYET', 'AÇIKLAMA'] },
  { s: 'TOHUMLAMA', b: 'TOHUMLAMA', d: ['TESPİT', 'DÜVE / İNEK', 'BOĞA ADI'],
    l: ['TOHUMLAMA TARİHİ', 'TASMA NO', 'KÜPE NO', 'DÜVE / İNEK', 'BOĞA ADI', 'TOHUMLAMA SAYISI', 'TESPİT', 'AÇIKLAMA'] },
  { s: 'SENKRONİZASYON', b: 'SENKRONİZASYON', d: ['UYGULAMA', 'DURUM'],
    l: ['TARİH', 'TASMA NO', 'KÜPE NO', 'KONUM', 'SGS (DOĞUM SONRASI GÜN)', 'UYGULAMA', 'İLAÇ VE DOZ', 'DURUM', 'AÇIKLAMA'] },
  { s: 'GEBELİK MUAYENESİ', b: 'GEBELİK MUAYENESİ', d: ['SONUÇ', 'DÜVE / İNEK'],
    l: ['MUAYENE TARİHİ', 'TASMA NO', 'KÜPE NO', 'DÜVE / İNEK', 'KONUM', 'TOHUMLAMA SAYISI', 'TOHUMLAMA SONRASI GÜN', 'SONUÇ', 'AÇIKLAMA'] },
  { s: 'TEDAVİ', b: 'TEDAVİLER (İNEK / DÜVE) – TEŞHİS VE SONUÇ', x: ['TEŞHİS', 'SONUÇ'], d: ['HAYVAN GRUBU', 'KONUM / GRUP'],
    l: ['TARİH', 'BİTİŞ TARİHİ', 'TASMA NO', 'KÜPE NO', 'HAYVAN GRUBU', 'TEŞHİS', 'TEŞHİS DETAYI', 'TEDAVİ (İLAÇLAR)', 'SONUÇ'] },
  { s: 'BUZAĞILIK TEDAVİ', b: 'BUZAĞI TEDAVİLERİ – TEŞHİS VE SONUÇ', x: ['TEŞHİS', 'SONUÇ'], d: ['CİNSİYET'],
    l: ['TARİH', 'KÜPE NO', 'CİNSİYET', 'GÜN', 'TEŞHİS', 'TEŞHİS DETAYI', 'TEDAVİ (İLAÇLAR)', 'SONUÇ'] },
  { s: 'ÖLÜM', b: 'ÖLÜMLER – SEBEP', d: ['TEŞHİS', 'ÖLÜM SEBEBİ / OTOPSİ SONUCU', 'HAYVAN GRUBU', 'SİGORTA'],
    l: ['ÖLÜM TARİHİ', 'KÜPE NO', 'HAYVAN GRUBU', 'CİNSİYET', 'YAŞ', 'KONUM', 'ÖLÜM SEBEBİ / OTOPSİ SONUCU', 'TEŞHİS', 'SİGORTA'] },
  { s: 'KESİM', b: 'KESİMLER – NEDEN', d: ['KESİM TİPİ', 'KESİM NEDENİ', 'TEŞHİS'],
    l: ['KESİM TARİHİ', 'KÜPE NO', 'HAYVAN GRUBU', 'KESİM TİPİ', 'KESİM ŞEKLİ', 'KESİM NEDENİ', 'TEŞHİS', 'CANLI AĞIRLIK (KG)', 'KARKAS (KG)'] },
  { s: 'HAYVAN GİRİŞ', b: 'HAYVAN GİRİŞİ', d: ['HAYVAN GRUBU', 'GELDİĞİ YER'], adet: 'ADET',
    l: ['GİRİŞ TARİHİ', 'KÜPE NO', 'GELDİĞİ YER', 'IRK', 'CİNSİYET', 'HAYVAN GRUBU', 'ADET', 'CANLI AĞIRLIK (KG)'] },
  { s: 'HAYVAN SATIŞ - ÇIKIŞ', b: 'HAYVAN SATIŞ / ÇIKIŞ', d: ['HAYVAN GRUBU', 'SATILDIĞI / GİTTİĞİ YER'], adet: 'ADET',
    l: ['TARİH', 'KÜPE NO', 'HAYVAN GRUBU', 'CİNSİYET', 'ADET', 'CANLI AĞIRLIK (KG)', 'SATILDIĞI / GİTTİĞİ YER'] },
  { s: 'AŞI UYGULAMALARI', b: 'AŞI UYGULAMALARI', d: ['AŞI ADI', 'UYGULANAN GRUP'], adet: 'HAYVAN SAYISI',
    l: ['UYGULAMA TARİHİ', 'AŞI ADI', 'UYGULANAN GRUP', 'KONUM', 'HAYVAN SAYISI', '1. RAPEL TARİHİ', '2. RAPEL TARİHİ'] }
];
/** Günlük sayım sayfaları: dönem içindeki sayısal sütunların ortalaması ve son kayıt. */
var VR_GUNLUK_ = [{ s: 'GÜNLÜK SÜRÜ DURUMU', b: 'GÜNLÜK SÜRÜ DURUMU' }, { s: 'BUZAĞILIK GÜNLÜK', b: 'BUZAĞILIK GÜNLÜK' }, { s: 'SÜT ANALİZ', b: 'SÜT ANALİZİ' }];

function vrFormuAc() {
  var ss = SpreadsheetApp.getActiveSpreadsheet(), bugun = Utilities.formatDate(new Date(), 'Europe/Istanbul', 'yyyy-MM-dd');
  var dy = +((ss.getName().match(/20\d\d/) || [])[0] || bugun.slice(0, 4)), by = +bugun.slice(0, 4);
  var yillar = [dy - 1, dy, by].filter(function (y, i, a) { return a.indexOf(y) === i; }).sort();
  var veri = JSON.stringify({ bugun: bugun, y: yillar, vy: yillar.indexOf(by) >= 0 ? by : dy });
  var html = VM_STIL_ +
    '<div class="izgara"><div><label>Rapor türü</label><select id="tur" onchange="kur()"><option>Günlük</option><option>Haftalık</option><option selected>Aylık</option><option>Yıllık</option></select></div>' +
    '<div id="yilK"><label>Yıl</label><select id="yil" onchange="kur()"></select></div></div>' +
    '<div id="secK"><label id="secE">Ay</label><select id="sec"></select></div>' +
    '<div id="tarK" style="display:none"><label>Gün</label><input type="date" id="tarih"></div>' +
    '<div class="not">Haftalar pazartesi başlar. Yıllık rapor içinde bulunulan yıl için bugüne kadar, geçmiş yıl için yılın tamamını kapsar. ' +
    'Rapor ayrı bir pencerede açılır, dosyada sekme oluşturmaz; penceredeki Yazdır / PDF düğmesiyle kâğıda ya da PDF olarak alınır. Kişi adları rapora alınmaz.</div>' +
    '<button id="btn" onclick="hazirla()">Hazırla</button><div id="sonuc"></div>' +
    '<script>var V=' + veri + ',AY=["Ocak","Şubat","Mart","Nisan","Mayıs","Haziran","Temmuz","Ağustos","Eylül","Ekim","Kasım","Aralık"];' +
    'function $(i){return document.getElementById(i);}function el(t,x,v){var e=document.createElement(t);e.textContent=x;if(v!=null)e.value=v;return e;}' +
    'function iso(d){return d.getFullYear()+"-"+("0"+(d.getMonth()+1)).slice(-2)+"-"+("0"+d.getDate()).slice(-2);}' +
    'function gg(d){return ("0"+d.getDate()).slice(-2)+"."+("0"+(d.getMonth()+1)).slice(-2);}' +
    'V.y.forEach(function(y){$("yil").appendChild(el("option",y,y));});$("yil").value=V.vy;$("tarih").value=V.bugun;' +
    'var B=V.bugun.split("-"),BG=new Date(+B[0],+B[1]-1,+B[2]);' +
    'function kur(){var t=$("tur").value,y=+$("yil").value,s=$("sec");s.innerHTML="";' +
    '$("tarK").style.display=t=="Günlük"?"":"none";$("yilK").style.display=t=="Günlük"?"none":"";$("secK").style.display=(t=="Aylık"||t=="Haftalık")?"":"none";' +
    'if(t=="Aylık"){$("secE").textContent="Ay";AY.forEach(function(a,i){s.appendChild(el("option",a,iso(new Date(y,i,1))));});s.value=iso(new Date(y,y==BG.getFullYear()?BG.getMonth():0,1));}' +
    'if(t=="Haftalık"){$("secE").textContent="Hafta";var p=new Date(y,0,1);p.setDate(p.getDate()-((p.getDay()+6)%7));var n=1,sec="";' +
    'while(p.getFullYear()<=y){var son=new Date(p.getFullYear(),p.getMonth(),p.getDate()+6);' +
    's.appendChild(el("option",n+". hafta · "+gg(p)+" – "+gg(son)+"."+son.getFullYear(),iso(p)));if(BG>=p&&BG<=son)sec=iso(p);n++;p=new Date(p.getFullYear(),p.getMonth(),p.getDate()+7);}' +
    'if(sec)s.value=sec;}}' +
    'function hazirla(){var t=$("tur").value,y=+$("yil").value,d;' +
    'if(t=="Günlük")d=$("tarih").value;else if(t=="Yıllık")d=y==BG.getFullYear()?V.bugun:y+"-12-31";else d=$("sec").value;' +
    'var b=$("btn"),r=$("sonuc");if(!d){r.style.color="#b00020";r.textContent="Tarih seçilmedi.";return;}b.disabled=true;r.style.color="#333";r.textContent="Rapor hazırlanıyor…";' +
    'google.script.run.withSuccessHandler(function(m){r.style.color="#1f6b3a";r.textContent=m;})' +
    '.withFailureHandler(function(e){b.disabled=false;r.style.color="#b00020";r.textContent=e.message;}).vrHazirla(t,d);}kur();</script>';
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(520).setHeight(340), 'Rapor hazırla');
}

/** Dönem başı ve sonu (ÖZET sekmesiyle aynı kural). */
function vrDonem_(tur, t) {
  var y = t.getFullYear(), m = t.getMonth(), d = t.getDate();
  if (tur === 'Günlük') return [new Date(y, m, d), new Date(y, m, d)];
  if (tur === 'Haftalık') { var g = (t.getDay() + 6) % 7, b = new Date(y, m, d - g); return [b, new Date(y, m, d - g + 6)]; }
  if (tur === 'Aylık') return [new Date(y, m, 1), new Date(y, m + 1, 0)];
  return [new Date(y, 0, 1), new Date(y, m, d)];
}

function vrHazirla(tur, tarih) {
  if (!tarih) throw new Error('Tarih seçilmedi.');
  var ss = SpreadsheetApp.getActiveSpreadsheet(), tz = ss.getSpreadsheetTimeZone(), dn = vrDonem_(tur, vmTarih_(tarih));
  var bas = dn[0].getTime(), bit = dn[1].getTime() + 864e5;  // bitiş günü dahil
  var fmt = function (t) { return Utilities.formatDate(t, tz, 'dd.MM.yyyy'); };
  var out = [], bicim = [], W = 10;
  function satir(a, tip) { var r = a.slice(0, W); while (r.length < W) r.push(''); out.push(r); bicim.push(tip || ''); }
  function oku(ad) {
    var sh = ss.getSheetByName(ad);
    if (!sh || sh.getLastRow() < 2) return null;
    var v = sh.getRange(1, 1, sh.getLastRow(), sh.getLastColumn()).getValues();
    var h = v[0].map(function (x) { return String(x).trim(); }), L = [];
    v.slice(1).forEach(function (r) {
      var t = r[0];
      if (!(t instanceof Date) || t.getTime() < bas || t.getTime() >= bit) return;
      L.push(r);
    });
    L.sort(function (a, b) { return a[0] - b[0]; });
    return { h: h, L: L };
  }
  function deg(r, h, ad) { var i = h.indexOf(ad); if (i < 0) return ''; var x = r[i]; return x instanceof Date ? fmt(x) : String(x === null ? '' : x).trim(); }
  function sayi(x) { var n = Number(String(x).replace(',', '.')); return isNaN(n) ? 0 : n; }

  var cf = (ss.getName().match(/ŞEKERSÜT|ASLIM|TAŞAĞIL|PAN-GEV|PANGEV/i) || [''])[0];
  satir([(cf ? cf.toLocaleUpperCase('tr-TR') + ' – ' : '') + 'VETERİNER FAALİYET RAPORU'], 'baslik');
  satir([tur + ' rapor · Dönem: ' + fmt(dn[0]) + ' – ' + fmt(dn[1]) + ' · Hazırlanma: ' + Utilities.formatDate(new Date(), tz, 'dd.MM.yyyy HH:mm')], 'not');
  satir(['Kişi adları (uygulama yapan, sorumlu, tohumlayan, eksper) rapora alınmamıştır.'], 'not');
  satir([]);

  var veri = {}, ozet = [];
  VR_BOLUM_.forEach(function (b) {
    var o = oku(b.s); veri[b.s] = o;
    var n = o ? (b.adet ? o.L.reduce(function (t, r) { var a = deg(r, o.h, b.adet); return t + (a === '' ? 1 : sayi(a)); }, 0) : o.L.length) : 0;
    ozet.push([b.b.replace(/ – .*/, '') + (b.adet ? ' (' + (b.adet === 'ADET' ? 'baş' : 'hayvan') + ')' : ''), n]);
  });
  satir(['ÖZET'], 'bolum');
  satir(['Kategori', 'Adet'], 'tablo');
  ozet.forEach(function (x) { satir(x); });
  satir([]);

  VR_BOLUM_.forEach(function (b) {
    var o = veri[b.s];
    if (!o) return;
    satir([b.b + ' (' + o.L.length + ' kayıt)'], 'bolum');
    if (!o.L.length) { satir(['Bu dönemde kayıt yok.'], 'not'); satir([]); return; }
    // Neden → sonuç çapraz tablosu
    if (b.x && o.h.indexOf(b.x[0]) >= 0) {
      var sonuclar = [], tablo = {};
      o.L.forEach(function (r) {
        var n = deg(r, o.h, b.x[0]) || 'Belirtilmemiş', s = deg(r, o.h, b.x[1]) || 'Sonuç girilmedi';
        if (sonuclar.indexOf(s) < 0) sonuclar.push(s);
        tablo[n] = tablo[n] || {}; tablo[n][s] = (tablo[n][s] || 0) + 1;
      });
      sonuclar = sonuclar.slice(0, W - 2);
      satir(['Teşhis (neden)'].concat(sonuclar, ['TOPLAM']), 'tablo');
      Object.keys(tablo).sort(function (a, c) { return vrTop_(tablo[c]) - vrTop_(tablo[a]); }).forEach(function (n) {
        satir([n].concat(sonuclar.map(function (s) { return tablo[n][s] || 0; }), [vrTop_(tablo[n])]));
      });
      satir([]);
    }
    // Tek alan dağılımları (yan yana küçük tablolar yerine alt alta)
    (b.d || []).forEach(function (alan) {
      if (o.h.indexOf(alan) < 0) return;
      var say = {};
      o.L.forEach(function (r) { var k = deg(r, o.h, alan) || 'Belirtilmemiş'; var a = b.adet ? deg(r, o.h, b.adet) : ''; say[k] = (say[k] || 0) + (b.adet ? (a === '' ? 1 : sayi(a)) : 1); });
      satir([alan.charAt(0) + alan.slice(1).toLocaleLowerCase('tr-TR') + ' dağılımı', b.adet ? 'Adet' : 'Kayıt'], 'tablo');
      Object.keys(say).sort(function (a, c) { return say[c] - say[a]; }).forEach(function (k) { satir([k, say[k]]); });
    });
    if (b.buz) {
      var bz = {};
      o.L.forEach(function (r) { [1, 2].forEach(function (i) {
        var c = deg(r, o.h, 'BUZAĞI ' + i + ' CİNSİYET'), d = deg(r, o.h, 'BUZAĞI ' + i + ' DURUM');
        if (!c && !d) return; var k = (c || 'Cinsiyet belirtilmemiş') + ' – ' + (d || 'durum belirtilmemiş'); bz[k] = (bz[k] || 0) + 1; }); });
      satir(['Doğan buzağı (cinsiyet – durum)', 'Adet'], 'tablo');
      Object.keys(bz).sort().forEach(function (k) { satir([k, bz[k]]); });
    }
    // Kayıt listesi (kişi adı sütunları hariç)
    var kol = b.l.filter(function (x) { return o.h.indexOf(x) >= 0 && !VR_KISI_.test(x); }).slice(0, W);
    satir(['Kayıt listesi'], 'altbaslik');
    satir(kol, 'tablo');
    o.L.forEach(function (r) { satir(kol.map(function (k) { return deg(r, o.h, k); })); });
    satir([]);
  });

  VR_GUNLUK_.forEach(function (g) {
    var o = oku(g.s);
    if (!o) return;
    satir([g.b + ' (' + o.L.length + ' gün)'], 'bolum');
    if (!o.L.length) { satir(['Bu dönemde kayıt yok.'], 'not'); satir([]); return; }
    satir(['Gösterge', 'Ortalama', 'En düşük', 'En yüksek', 'Son kayıt'], 'tablo');
    o.h.forEach(function (k, i) {
      if (i === 0 || !k || /AÇIKLAMA|DÖNEM/.test(k)) return;
      var v = o.L.map(function (r) { return r[i]; }).filter(function (x) { return x !== '' && x !== null && !isNaN(Number(x)); }).map(Number);
      if (!v.length) return;
      var ort = v.reduce(function (a, c) { return a + c; }, 0) / v.length;
      satir([k, Math.round(ort * 100) / 100, Math.min.apply(null, v), Math.max.apply(null, v), v[v.length - 1]]);
    });
    satir([]);
  });

  var html = vrHtml_(out, bicim, W);
  SpreadsheetApp.getUi().showModalDialog(HtmlService.createHtmlOutput(html).setWidth(1100).setHeight(720),
    'Veteriner faaliyet raporu · ' + fmt(dn[0]) + ' – ' + fmt(dn[1]));
  return 'Rapor hazırlandı.';
}

/** Rapor satırlarını pencere için HTML'e çevirir; "Yazdır / PDF" düğmesi raporu yeni sekmede yazdırma için açar. */
function vrHtml_(out, bicim, W) {
  function e(x) { return String(x).replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;'); }
  var g = '', tablo = false;
  function kapat() { if (tablo) { g += '</table>'; tablo = false; } }
  out.forEach(function (r, i) {
    var t = bicim[i], dolu = r.filter(function (x) { return x !== ''; });
    var son = r.length; while (son > 0 && r[son - 1] === '') son--;
    if (t === 'baslik') { kapat(); g += '<h1>' + e(r[0]) + '</h1>'; }
    else if (t === 'bolum') { kapat(); g += '<h2>' + e(r[0]) + '</h2>'; }
    else if (t === 'altbaslik') { kapat(); g += '<h3>' + e(r[0]) + '</h3>'; }
    else if (t === 'not') { kapat(); g += '<p class="n">' + e(r[0]) + '</p>'; }
    else if (t === 'tablo') { kapat(); g += '<table><tr>' + r.slice(0, son).map(function (x) { return '<th>' + e(x) + '</th>'; }).join('') + '</tr>'; tablo = true; }
    else if (!dolu.length) kapat();
    else { if (!tablo) { g += '<table>'; tablo = true; } g += '<tr>' + r.slice(0, son).map(function (x) { return '<td' + (typeof x === 'number' ? ' class="s"' : '') + '>' + e(typeof x === 'number' ? String(x).replace('.', ',') : x) + '</td>'; }).join('') + '</tr>'; }
  });
  kapat();
  var stil = '<style>body{font-family:Arial;font-size:12px;margin:10px;color:#222}h1{background:#21734d;color:#fff;font-size:17px;padding:8px 10px;margin:0 0 6px}' +
    'h2{background:#3d7a55;color:#fff;font-size:13px;padding:5px 8px;margin:16px 0 6px}h3{font-size:12px;font-style:italic;margin:8px 0 4px}.n{color:#555;font-style:italic;margin:2px 0}' +
    'table{border-collapse:collapse;margin:4px 0 8px}th,td{border:1px solid #ccc;padding:3px 7px;text-align:left;vertical-align:top}th{background:#d9ebdf}td.s{text-align:center}' +
    '.ust{position:sticky;top:0;background:#fff;padding:4px 0 6px;text-align:right}button{padding:7px 14px;background:#3d7a55;color:#fff;border:0;font-size:13px;cursor:pointer}' +
    '@media print{.ust{display:none}h1,h2,th{-webkit-print-color-adjust:exact;print-color-adjust:exact}}</style>';
  var rapor = stil + g;
  return '<div class="ust"><button onclick="yazdir()">Yazdır / PDF</button></div><div id="r">' + rapor + '</div>' +
    '<script>function yazdir(){var w=window.open("","_blank");if(!w){window.print();return;}' +
    'w.document.write("<!DOCTYPE html><html><head><meta charset=\\"utf-8\\"><title>Veteriner faaliyet raporu</title></head><body>"+document.getElementById("r").innerHTML+"</body></html>");' +
    'w.document.close();w.focus();setTimeout(function(){w.print();},400);}</script>';
}

function vrTop_(o) { return Object.keys(o).reduce(function (t, k) { return t + o[k]; }, 0); }
