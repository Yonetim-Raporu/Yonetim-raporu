"""Sentetik SAĞLIK RAPORLARI dosyaları (gerçek veri değil)."""
import datetime as dt, os, random, sys, json
import openpyxl
random.seed(int(sys.argv[2]) if len(sys.argv) > 2 else 1)
out = sys.argv[1]; os.makedirs(out, exist_ok=True)
TES = ['mastit sağ ön', 'MASTİT', 'kör meme kuruya', 'pnömoni', 'PNÖMONİ', 'pnmonı', 'ishal', 'İSHAL', 'metrit', 'Metirit akıntı',
  'TB şüphe', 'TBC', 'LDA', 'sol deplasman', 'şap', 'ŞAP hastalığı', 'kontrol', 'KONTROL', 'TR123456789', 'ŞEKERSÜT 12', '12,5', '-', '0',
  'tespit edilemedi', 'aşı sonrası şok', 'kistik over', 'yattı kalkamıyor', 'YATIII', 'topallık', 'tırnak ülser', 'göbek iltihabı',
  'süt humması', 'ketoz', 'retensiyo', 'abort', 'yavru attı', 'ölü doğum', 'zayıf doğdu', 'kırık bacak', 'göz', 'kulak', 'ateş',
  'durgun', 'iştahsız', 'kalp', 'karaciğer', 'idrar taşı', 'apse', 'yara', 'şişlik', 'ödem', 'ani ölüm', 'şok', 'yaşlı', 'verim düşük',
  'bilinmeyen durum', 'HASTALIK', 'TEŞHİS', None, '', 'PNEUMONİE - BOYNUZ KIRIĞI', 'ishal/ateş', 'mastit+metrit', 'boynuz', 'FRESH kontrol',
  'Gebe 5', 'enterit', 'septisemi', 'peritonit', 'timpani gaz', 'asidoz', 'rumen', 'kolik', 'artrit', 'felç', 'kanama', 'anomali', 'leptospiroz']
def tarih(y=None):
    y = y or random.choice([2022, 2023, 2024, 2025, 2026])
    d = dt.datetime(y, random.randint(1, 12), random.randint(1, 28))
    r = random.random()
    if r < 0.08: return d.strftime('%d.%m.%Y')
    if r < 0.10: return '31.02.%d' % y
    if r < 0.12: return None
    if r < 0.14: return dt.datetime(2027, 3, 1)
    return d
def kim(): return random.choice([None, '', 'TR%06d' % random.randint(1, 60), random.randint(1, 80), 'S-%d' % random.randint(1, 40), 0])
def ch(l): return random.choice(l)
GRUPLAR = ['İNEK', 'düve', 'Buzağı', 'DİŞİ DANA', 'erkek dana', 'Sağmal', 'kuru', None, 'REVİR', 'iglo', 'boğa']
def wb(ad, sayfalar):
    w = openpyxl.Workbook(); w.remove(w.active)
    for baslik, rows in sayfalar:
        s = w.create_sheet(baslik)
        for r in rows: s.append(r)
    w.save(os.path.join(out, ad + '.xlsx'))
AYLAR = ['OCAK', 'ŞUBAT', 'MART 2025', 'Nisan', 'AĞUTOS', 'ARALIK', 'ÖZET', 'EKİM']
def revir(y):
    s = []
    for ay in AYLAR:
        rows = [[dt.datetime(y, 3, 2)], ['TASMA', 'KÜPE NO', 'TEŞHİS', 'TEDAVİ']]
        for _ in range(40):
            if random.random() < 0.15: rows.append([tarih(y), None, None]); continue
            rows.append([kim(), kim(), ch(TES), 'x'])
        s.append((ay, rows))
    return s
for y in (2024, 2026): wb('sek_revir_%d' % y, revir(y))
def buz(y):
    s = []
    for ay in AYLAR:
        rows = [['başlık'], ['TARİH', 'KÜPE', 'KULUBE NO', 'HASTALIK']]
        for _ in range(40): rows.append([tarih(y) if random.random() < 0.3 else None, kim(), kim(), ch(TES)])
        s.append((ay, rows))
    return s
wb('sek_buz_2025', buz(2025)); wb('sek_buz_2026', buz(2026))
def dogol(y):
    s = []
    for ay in AYLAR[:5]:
        rows = [['KULAK NO', 'D.T.', 'CİNSİYET', 'ANNE NO', 'TARİH', 'GEBELİK GÜNÜ', 'ÖLEN KULAK NO', 'x', 'y', 'ÖLÜM TARİHİ', 'ÖLÜM SEBEBİ']]
        for _ in range(30):
            rows.append([kim(), tarih(y), ch(['Dişi', 'erkek', 'ÖLÜ', 'D', None]), kim(), tarih(y) if random.random() < .3 else None,
                         ch(['ABORT', 'ölü doğum', '120', None, 'mumifiye']), kim(), None, None, tarih(y) if random.random() < .4 else None, ch(TES)])
        s.append((ay, rows))
    return s
wb('sek_dogol_2023', dogol(2023)); wb('sek_dogol_2024', dogol(2024))
def kesim():
    rows = []
    for _ in range(3):
        rows.append(['KÜPE', 'HASTALIK', 'DURUM'])
        for _ in range(10): rows.append([kim(), ch(TES), ch(GRUPLAR)])
    return [('05.11.2022', rows), ('Sayfa1', rows[:15])]
wb('sek_kesim_2022_11', kesim()); wb('sek_kesim_2023_01', kesim())
def dogum_s(ci):
    rows = [['KÜPE NO', 'D.TARİHİ', 'GRUP', 'D.TARİHİ', 'İKİZ', 'CİNSİYET', 'CİNSİYET 2', 'AÇIKLAMA']]
    for _ in range(40): rows.append([kim(), tarih(), ch(GRUPLAR), tarih(), ch(['İKİZ', None, 'tek']), ch(['Dişi', 'Erkek', 'ölü', '-', None]),
                                     ch(['Dişi', None, '- yok']), ch(['güç doğum', 'öldü', 'normal', 'ters', None, 'günsüz', 'abort'])])
    return rows
def ortak(ci):
    s = []
    s.append(('DOĞUM', dogum_s(ci)))
    s.append(('ABORT', [['KÜPE NO', 'GRUP', 'ABORT.TARİHİ', 'TARİH', 'AÇIKLAMA']] + [[kim(), ch(GRUPLAR), tarih(), tarih(), ch(['ölü doğum', 'abort', None, 'x'])] for _ in range(20)]))
    s.append(('ÖLÜ DOĞUM', [['KÜPE NO', 'GRUP', 'TARİH', 'AÇIKLAMA']] + [[kim(), ch(GRUPLAR), tarih(), ch(['ölü doğum', 'ABORT', None])] for _ in range(15)]))
    s.append(('TOHUMLAMA', [['TOH. TARİHİ', 'KÜPE', 'TASMA', 'GRUP', 'TOH. SAYISI', 'BOĞA ADI', 'TESPİT', 'TOHUMLAYAN']] +
              [[tarih(), kim(), kim(), ch(GRUPLAR), ch([1, 2, 3, 5, '2', None, '1,0', 0]), ch(['HOLSTEIN X', 'A', None, 'boğa 7']), ch(['senkronizasyon', 'Gözlem', None, 'SENK']), 'kişi'] for _ in range(60)]))
    sen = [['PROTOKOL']]
    for _ in range(25):
        r = random.random()
        if r < .3: sen.append([None, ch(['HAZIR', 'açık', 'Tohumlanmaya hazır', 'hazır değil'])])
        elif r < .7: sen.append([tarih(), ch(['GnRH', 'PGF', 'x', None])])
        else: sen.append(['not', None])
    s.append(('SENKRONİZASYON', sen))
    s.append(('GEBELİK MUAYENESİ', [['TARİH', 'KÜPE', 'İNEK/DÜVE', 'GEBELİK DURUMU']] + [[tarih(), kim(), ch(GRUPLAR), ch(['GEBE', 'boş', 'Boş kist', 'şüpheli', None])] for _ in range(50)]))
    s.append(('AŞI', [['UYGULAMA TARİHİ', 'YAPILAN AŞI', 'UYGULANAN GRUP']] + [[tarih(), ch(['şap  aşısı', 'IBR', None, 'Bovilis']), ch(['tüm  sürü', 'buzağı', None])] for _ in range(30)]))
    s.append(('SÜT ANALİZ', [['TARİH', 'MİKTAR', 'YAĞ', 'PROTEİN', 'KURU MADDE', 'PH', 'SOMATİK HÜCRE', 'BAKTERİ']] +
              [[tarih(), ch([1000, 1250.5, None]), ch([3.62, '3,55', None]), 3.212345, 12.0, ch([6.6, None]), ch([250000, '1.250,5']), None] for _ in range(10)]))
    s.append(('TIRNAK BAKIMI', [['BAKIM TARİHİ', 'KÜPE']] + [[tarih(), kim()] for _ in range(10)]))
    s.append(('MIKNATIS', [['UYGULAMA TARİHİ']] + [[tarih()] for _ in range(5)]))
    return s
def fethiye():
    s = ortak('Şekersüt')
    s.append(('ÖLÜM', [['ÖLÜM TARİHİ', 'GRUBU', 'KÜPE', 'ÖLÜM SEBEBİ']] + [[tarih(2026), ch(GRUPLAR), kim(), ch(TES)] for _ in range(30)]))
    s.append(('REVİR', [['TASMA NO', 'TEŞHİS', 'BAŞLANGIÇ']] + [[kim(), ch(TES), tarih(2026)] for _ in range(40)]))
    s.append(('BUZAĞI TEDAVİ', [['KÜPE', 'KULUBE', 'HASTALIK', 'BAŞLANGIÇ']] + [[kim(), kim(), ch(TES), tarih(2026)] for _ in range(40)]))
    s.append(('KESİM', [['TARİH', 'KÜPE', 'GRUBU', 'KESİM ŞEKLİ', 'HASTALIK']] + [[tarih(2026), kim(), ch(GRUPLAR), 'x', ch(TES + ['NORMAL', 'besi sonu', 'imha mastit'])] for _ in range(30)]))
    return s
wb('fethiye_2026', fethiye())
def aslim(y):
    s = ortak('Aslım')
    s[0] = ('DOĞUM', [['DOĞUM TARİHİ', 'DOĞUM ŞEKLİ', 'CİNSİYET', 'KULAK KÜPE', 'AÇIKLAMA']] + [[tarih(y), ch(['normal', 'güç', 'ölü doğum', None]), ch(['D', 'E', None]), kim(), ch(['ikiz', None])] for _ in range(20)])
    s.append(('ÖLÜM', [['ÖLÜM TARİHİ', 'OTOPSİ', 'AÇIKLAMA']] + [[tarih(y), ch(TES), ch(TES)] for _ in range(20)]))
    s.append(('TAŞAĞIL ÖLÜM', [['ÖLÜM TARİHİ', 'OTOPSİ', 'AÇIKLAMA']] + [[tarih(y), None, ch(TES)] for _ in range(10)]))
    s.append(('KESİM', [['KESİM TARİHİ', 'HAYVAN BİLGİSİ', 'KESİM DURUMU', 'KESİM TİPİ', 'AÇIKLAMA']] + [[tarih(y), ch(['24 DANA', '3 baş', 'x', None, '5 küpesiz dana']), ch(['ZORUNLU', 'normal', 'acil']), ch(['sigorta', None]), ch(TES)] for _ in range(20)]))
    s.append(('TEDAVİ', [['TARİH', 'KÜPE', 'TEŞHİS']] + [[tarih(y), ch(['24 DANA', None, '3 HAYVAN', 'TR1']), ch(TES)] for _ in range(30)]))
    s.append(('GELEN HAYVAN', [['TARİH', 'NEVİ', 'ADET', 'TONAJ']] + [[tarih(y), ch(['angus', None, 'SİMENTAL']), ch([10, '12', 0, None, 3.7]), ch([4500.5, None, '1.200,5'])] for _ in range(10)]))
    return s
wb('aslim_2025', aslim(2025)); wb('aslim_2026', aslim(2026))
def pangev(y):
    s = ortak('Pangev')
    s.append(('TEDAVİ', [['TARİH', 'TASMA', 'GRUP', 'TEŞHİS']] + [[tarih(y), kim(), ch(GRUPLAR), ch(TES + ['toplu ishal', 'TOPLU pnömoni'])] for _ in range(50)]))
    s.append(('ÖLÜM', [['TARİH', 'CİNSİYET', 'KONUM', 'AÇIKLAMA']] + [[tarih(y), ch(['erkek', 'dişi', None]), ch(GRUPLAR), ch(TES)] for _ in range(20)]))
    s.append(('KESİM', [['KESİM TARİHİ', 'TARİH', 'KONUM', 'AÇIKLAMA']] + [[tarih(y), tarih(y), ch(GRUPLAR), ch(TES + ['normal', 'satış'])] for _ in range(20)]))
    s.append(('HAYVAN SATIŞ', [['KAYIT NO', 'DURUM KODU', 'TARİH', 'SATILDIĞI TARİH', 'CANLI KG', 'SATIŞ FİYATI']] +
              [[kim(), ch(['erkek buzağı', 'DÜVE', 'inek', None, 'ERKEK BZ']), tarih(y), tarih(y), ch([45.5, 300, None, '1.250,25']), ch([12000, 15000.75, None])] for _ in range(20)]))
    return s
wb('pangev_2025', pangev(2025)); wb('pangev_2026', pangev(2026))
def toh(y):
    h = ['TARİH', 'SAĞMAL SAYISI', 'BOŞ İNEK', 'BUGÜN TOHUMLANAN İNEK', 'TOHUMLU İNEK', 'TOPLAM GEBE İNEK', 'KURU GEBE', 'GENÇ DÜVE', 'BOŞ DÜVE', 'TOHUMA UYGUN', 'BUGÜN TOHUMLANAN DÜVE', 'TOHUMLU DÜVE', 'TOPLAM GEBE DÜVE', 'KIZGINLIK']
    return [('OCAK', [h] + [[tarih(y)] + [ch([random.randint(0, 500), None, '12', 3.7]) for _ in h[1:]] for _ in range(40)])]
wb('toh_2025', toh(2025)); wb('toh_2026', toh(2026))
# getValues benzeri döküm (dikdörtgen; boş hücre null; tarih {"$d": ...})
dok = {}
for f in sorted(os.listdir(out)):
    if not f.endswith('.xlsx'): continue
    w = openpyxl.load_workbook(os.path.join(out, f), read_only=True, data_only=True)
    sayfalar = []
    for ws in w.worksheets:
        rows = [list(r) for r in ws.iter_rows(values_only=True)]
        gen = max([len(r) for r in rows] or [0])
        def c(v):
            if isinstance(v, (dt.datetime, dt.date)): return {'$d': v.strftime('%Y-%m-%d')}
            return v
        sayfalar.append({'ad': ws.title, 'rows': [[c(v) for v in r] + [None] * (gen - len(r)) for r in rows]})
    dok[f[:-5]] = sayfalar
json.dump(dok, open(os.path.join(out, 'dokum.json'), 'w'), ensure_ascii=False)
