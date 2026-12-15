# Sağlık arşivleri – Python / Apps Script eşdeğerlik kontrolü

`apps_script/SaglikArsivi.gs`, `olustur.py` ve `uygulamalar.py` betiklerinin birebir karşılığıdır.
Kurallardan biri değiştirildiğinde iki taraf birlikte güncellenir ve aşağıdaki kontrol çalıştırılır.
Yalnızca **sentetik** (rastgele üretilmiş) veri kullanılır; gerçek sağlık dosyaları gerekmez.

```
python3 sentetik_veri.py /tmp/v 1
python3 ../olustur.py /tmp/v /tmp/v/h.json
python3 ../uygulamalar.py /tmp/v /tmp/v/u.json
node karsilastir.js ../../../apps_script /tmp/v     # "AYNI" yazmalı
```
