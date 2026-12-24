"""`flutter create` ile oluşan Android dosyalarını uygulamaya göre ayarlar.

- Uygulama adı "Yönetim Raporu"
- İnternet, bildirim ve uygulama içi güncelleme izinleri
- minSdk 24, Java 17
- Sabit imza: YONETIM_KEYSTORE_PASSWORD tanımlıysa ci/yonetim-raporu.p12 ile
  imzalanır; böylece yeni sürüm eskisinin üzerine kurulabilir.

Birden fazla çalıştırılsa da aynı sonucu verir.
"""
import os
import re
import sys

KOK = sys.argv[1] if len(sys.argv) > 1 else "."
APP = os.path.join(KOK, "android", "app")
MANIFEST = os.path.join(APP, "src", "main", "AndroidManifest.xml")


def oku(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def yaz(p, s):
    with open(p, "w", encoding="utf-8") as f:
        f.write(s)


# --- AndroidManifest.xml ---------------------------------------------------
m = oku(MANIFEST)
m = re.sub(r'android:label="[^"]*"', 'android:label="Yönetim Raporu"', m, count=1)

izinler = [
    "android.permission.INTERNET",
    "android.permission.REQUEST_INSTALL_PACKAGES",
    "android.permission.POST_NOTIFICATIONS",
]
eklenecek = "".join(
    f'    <uses-permission android:name="{i}"/>\n' for i in izinler if i not in m
)
if "WRITE_EXTERNAL_STORAGE" not in m:
    eklenecek += '    <uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="28"/>\n'
if eklenecek:
    m = re.sub(r"(<manifest[^>]*>\n)", lambda x: x.group(1) + eklenecek, m, count=1)

if "OtaUpdateFileProvider" not in m:
    ota = """        <provider
            android:name="sk.fourq.otaupdate.OtaUpdateFileProvider"
            android:authorities="${applicationId}.ota_update_provider"
            android:exported="false"
            android:grantUriPermissions="true">
            <meta-data
                android:name="android.support.FILE_PROVIDER_PATHS"
                android:resource="@xml/filepaths" />
        </provider>
        <receiver android:name="sk.fourq.otaupdate.InstallResultReceiver" android:exported="false">
            <intent-filter>
                <action android:name="${applicationId}.ACTION_INSTALL_COMPLETE"/>
            </intent-filter>
        </receiver>
"""
    m = m.replace("    </application>", ota + "    </application>", 1)
# WhatsApp (https) ve e-posta bağlantılarını açabilmek için (Android 11+).
if "<queries>" not in m:
    sorgu = """    <queries>
        <intent>
            <action android:name="android.intent.action.VIEW" />
            <data android:scheme="https" />
        </intent>
        <intent>
            <action android:name="android.intent.action.SENDTO" />
            <data android:scheme="mailto" />
        </intent>
    </queries>
"""
    m = m.replace("</manifest>", sorgu + "</manifest>", 1)
yaz(MANIFEST, m)

xml_klasor = os.path.join(APP, "src", "main", "res", "xml")
os.makedirs(xml_klasor, exist_ok=True)
yaz(os.path.join(xml_klasor, "filepaths.xml"), """<?xml version="1.0" encoding="utf-8"?>
<paths xmlns:android="http://schemas.android.com/apk/res/android">
    <files-path name="internal_apk_storage" path="ota_update/"/>
</paths>
""")

# --- build.gradle(.kts) ----------------------------------------------------
kts = os.path.join(APP, "build.gradle.kts")
groovy = os.path.join(APP, "build.gradle")
if os.path.exists(kts):
    p, kotlin_dsl = kts, True
elif os.path.exists(groovy):
    p, kotlin_dsl = groovy, False
else:
    sys.exit("android/app/build.gradle bulunamadı")

g = oku(p)
g = re.sub(r"minSdk(Version)?\s*=?\s*flutter\.minSdkVersion", "minSdk = 24", g)
# flutter_local_notifications 23 → androidx.core 1.19 en az compileSdk 37 ister.
g = re.sub(r"compileSdk(Version)?\s*=?\s*flutter\.compileSdkVersion", "compileSdk = 37", g)
g = g.replace("VERSION_1_8", "VERSION_17").replace("VERSION_11", "VERSION_17")
g = g.replace("JVM_1_8", "JVM_17").replace("JVM_11", "JVM_17")
g = re.sub(r"jvmTarget\s*=\s*['\"](1\.8|11)['\"]", 'jvmTarget = "17"', g)

# ota_update paketi core library desugaring ister.
DESUGAR = "com.android.tools:desugar_jdk_libs:2.1.5"
if "CoreLibraryDesugaringEnabled" not in g and "coreLibraryDesugaringEnabled" not in g:
    satir = (
        "isCoreLibraryDesugaringEnabled = true"
        if kotlin_dsl
        else "coreLibraryDesugaringEnabled true"
    )
    if "compileOptions {" not in g:
        sys.exit("compileOptions bloğu bulunamadı")
    g = g.replace("compileOptions {", "compileOptions {\n        " + satir, 1)
if "desugar_jdk_libs" not in g:
    bagimlilik = (
        f'    coreLibraryDesugaring("{DESUGAR}")'
        if kotlin_dsl
        else f"    coreLibraryDesugaring '{DESUGAR}'"
    )
    g = g.rstrip() + "\n\ndependencies {\n" + bagimlilik + "\n}\n"

if "yonetim-raporu.p12" not in g:
    if kotlin_dsl:
        imza = """    signingConfigs {
        getByName("debug") {
            val sifre = System.getenv("YONETIM_KEYSTORE_PASSWORD")
            if (!sifre.isNullOrEmpty()) {
                storeFile = file("../../ci/yonetim-raporu.p12")
                storeType = "PKCS12"
                storePassword = sifre
                keyAlias = "yonetimraporu"
                keyPassword = sifre
            }
        }
    }
"""
    else:
        imza = """    signingConfigs {
        debug {
            def sifre = System.getenv("YONETIM_KEYSTORE_PASSWORD")
            if (sifre) {
                storeFile file('../../ci/yonetim-raporu.p12')
                storeType 'PKCS12'
                storePassword sifre
                keyAlias 'yonetimraporu'
                keyPassword sifre
            }
        }
    }
"""
    g, n = re.subn(r"(\nandroid \{\n)", lambda x: x.group(1) + imza, g, count=1)
    if n != 1:
        sys.exit("android { bloğu bulunamadı")
# Sürüm derlemesinde lint'i kapat: bazı eklentilerde (url_launcher) Android
# lint, Java 17 ile çalışırken hata verip derlemeyi durduruyor.
if "checkReleaseBuilds" not in g:
    lint = (
        "    lint {\n        checkReleaseBuilds = false\n        abortOnError = false\n    }\n"
        if kotlin_dsl
        else "    lintOptions {\n        checkReleaseBuilds false\n        abortOnError false\n    }\n"
    )
    g, n = re.subn(r"(\nandroid \{\n)", lambda x: x.group(1) + lint, g, count=1)
    if n != 1:
        sys.exit("android { bloğu bulunamadı (lint)")
yaz(p, g)
print("Android ayarları uygulandı:", p)

# --- Eklentilerin compileSdk değeri ------------------------------------------
# Bazı eklentiler (file_picker) eski compileSdk ile derlenir; bağımlılıkları 36–37 ister (androidx.core 1.19 → 37).
kok_g = os.path.join(KOK, "android", "build.gradle.kts")
if os.path.exists(kok_g):
    k = oku(kok_g)
    if "compileSdkVersion(37)" not in k:
        blok = """subprojects {
    afterEvaluate {
        val a = extensions.findByName("android")
        if (a is com.android.build.gradle.BaseExtension) a.compileSdkVersion(37)
    }
}

"""
        # evaluationDependsOn(":app") satırından önce olmalı; sonra eklenirse proje zaten değerlendirilmiş olur.
        i = k.find("subprojects {")
        k = (k[:i] + blok + k[i:]) if i >= 0 else (k.rstrip() + "\n\n" + blok)
        yaz(kok_g, k)

# --- R8: ML Kit metin okuma yalnızca Latin modeliyle kullanılır --------------
# Eklenti Çince/Japonca/Korece/Devanagari seçeneklerine de başvurur; bu sınıflar
# pakette olmadığından R8 sürüm derlemesini durdurur. Flutter, app/proguard-rules.pro
# dosyasını sürüm derlemesine kendisi ekler.
yaz(os.path.join(APP, "proguard-rules.pro"), """-dontwarn com.google.mlkit.vision.text.chinese.**
-dontwarn com.google.mlkit.vision.text.devanagari.**
-dontwarn com.google.mlkit.vision.text.japanese.**
-dontwarn com.google.mlkit.vision.text.korean.**
-keep class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_** { *; }
-keep class com.google_mlkit_text_recognition.** { *; }
-keep class com.google_mlkit_commons.** { *; }
""")

# --- Uygulama simgesi (assets/simge/mipmap › res/mipmap-*) ----------------
import shutil

SIMGE = os.path.join(KOK, "assets", "simge", "mipmap")
if os.path.isdir(SIMGE):
    for klasor in os.listdir(SIMGE):
        hedef = os.path.join(APP, "src", "main", "res", klasor)
        os.makedirs(hedef, exist_ok=True)
        shutil.copyfile(os.path.join(SIMGE, klasor, "ic_launcher.png"), os.path.join(hedef, "ic_launcher.png"))
    print("Uygulama simgesi kopyalandı.")

# --- Şirket aracı bağlantısı (Bluetooth / Android Auto) ----------------------
# Seçilen aracın bağlanma / kopma anları (yalnızca saat; konum yok) SharedPreferences'a yazılır.
m = oku(MANIFEST)
bt_izin = ""
if "android.permission.BLUETOOTH_CONNECT" not in m:
    bt_izin += '    <uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>\n'
if 'android.permission.BLUETOOTH"' not in m:
    bt_izin += '    <uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>\n'
if bt_izin:
    m = re.sub(r"(<manifest[^>]*>\n)", lambda x: x.group(1) + bt_izin, m, count=1)

paket = None
for kok, _, dosyalar in os.walk(os.path.join(APP, "src", "main")):
    for d in dosyalar:
        if d in ("MainActivity.kt", "MainActivity.java"):
            yol = os.path.join(kok, d)
            ilk = oku(yol)
            mm = re.search(r"^package\s+([\w.]+)", ilk, re.M)
            if mm:
                paket = mm.group(1)
                if d.endswith(".java"):
                    os.remove(yol)
                    yol = yol[:-5] + ".kt"
                ana_klasor = kok
if not paket:
    sys.exit("MainActivity bulunamadı")

if "AracBaglantiAlici" not in m:
    alici = f"""        <receiver android:name="{paket}.AracBaglantiAlici" android:exported="true">
            <intent-filter>
                <action android:name="android.bluetooth.device.action.ACL_CONNECTED"/>
                <action android:name="android.bluetooth.device.action.ACL_DISCONNECTED"/>
            </intent-filter>
        </receiver>
"""
    m = m.replace("    </application>", alici + "    </application>", 1)
yaz(MANIFEST, m)

yaz(os.path.join(ana_klasor, "MainActivity.kt"), f"""package {paket}

import android.Manifest
import android.bluetooth.BluetoothManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {{
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "yonetim/arac_baglanti").setMethodCallHandler {{ call, result ->
            if (call.method != "cihazlar") {{
                result.notImplemented()
                return@setMethodCallHandler
            }}
            if (Build.VERSION.SDK_INT >= 31 &&
                checkSelfPermission(Manifest.permission.BLUETOOTH_CONNECT) != PackageManager.PERMISSION_GRANTED) {{
                requestPermissions(arrayOf(Manifest.permission.BLUETOOTH_CONNECT), 4701)
                result.error("izin", "Bluetooth izni gerekli", null)
                return@setMethodCallHandler
            }}
            try {{
                val y = getSystemService(Context.BLUETOOTH_SERVICE) as BluetoothManager?
                val l = y?.adapter?.bondedDevices?.map {{ mapOf("ad" to (it.name ?: it.address), "adres" to it.address) }}
                result.success(l ?: emptyList<Map<String, String>>())
            }} catch (e: SecurityException) {{
                result.error("izin", "Bluetooth izni gerekli", null)
            }}
        }}
    }}
}}
""")

yaz(os.path.join(ana_klasor, "AracBaglantiAlici.kt"), f"""package {paket}

import android.bluetooth.BluetoothDevice
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/** Seçilen şirket aracına bağlanma (B) ve kopma (K) anlarını kaydeder; konum ya da başka veri tutmaz. */
class AracBaglantiAlici : BroadcastReceiver() {{
    @Suppress("DEPRECATION")
    private fun cihazAl(i: Intent): BluetoothDevice? =
        if (Build.VERSION.SDK_INT >= 33) i.getParcelableExtra(BluetoothDevice.EXTRA_DEVICE, BluetoothDevice::class.java)
        else i.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)

    override fun onReceive(c: Context, i: Intent) {{
        val tur = when (i.action) {{
            BluetoothDevice.ACTION_ACL_CONNECTED -> "B"
            BluetoothDevice.ACTION_ACL_DISCONNECTED -> "K"
            else -> return
        }}
        val cihaz = cihazAl(i)
        val p = c.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        val hedef = p.getString("flutter.arac_bt_adres", null) ?: return
        if (cihaz?.address != hedef) return
        val eski = (p.getString("flutter.arac_bt_olaylar", "") ?: "").split("\\n").filter {{ it.isNotBlank() }}
        val yeni = (eski + "$tur|${{System.currentTimeMillis()}}").takeLast(5000)
        p.edit().putString("flutter.arac_bt_olaylar", yeni.joinToString("\\n")).apply()
    }}
}}
""")
print("Şirket aracı bağlantı alıcısı eklendi:", paket)
