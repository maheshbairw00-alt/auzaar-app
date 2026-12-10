"""
`flutter create` से बने android फ़ोल्डर में ज़रूरी बदलाव करता है।
GitHub Actions इसे अपने-आप चलाता है – आपको कुछ नहीं करना।

1. ऐप का नाम "औज़ार" और package com.auzaar.app
2. इंटरनेट की इजाज़त, कॉल / WhatsApp खोलने की इजाज़त
3. minSdk कम से कम 23 (Firebase के लिए)
4. अगर signing key मौजूद है (GitHub Secrets से) तो release APK उसी से साइन हो
"""
import os
import re
import sys

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "android")
APP_ID = "com.auzaar.app"


def read(p):
    with open(p, encoding="utf-8") as f:
        return f.read()


def write(p, s):
    with open(p, "w", encoding="utf-8") as f:
        f.write(s)


def patch_manifest():
    p = os.path.join(ROOT, "app", "src", "main", "AndroidManifest.xml")
    s = read(p)
    if "android.permission.INTERNET" not in s:
        s = re.sub(r"(<manifest[^>]*>)",
                   r'\1\n    <uses-permission android:name="android.permission.INTERNET"/>',
                   s, count=1)
    s = re.sub(r'android:label="[^"]*"', 'android:label="औज़ार"', s, count=1)
    extra = (
        '        <intent>\n'
        '            <action android:name="android.intent.action.DIAL"/>\n'
        '            <data android:scheme="tel"/>\n'
        '        </intent>\n'
        '        <intent>\n'
        '            <action android:name="android.intent.action.VIEW"/>\n'
        '            <data android:scheme="https"/>\n'
        '        </intent>\n'
    )
    if 'android:scheme="tel"' not in s:
        if "</queries>" in s:
            s = s.replace("</queries>", extra + "    </queries>", 1)
        else:
            s = s.replace("</manifest>", "    <queries>\n" + extra + "    </queries>\n</manifest>", 1)
    write(p, s)
    print("manifest ✓")


def patch_gradle():
    kts = os.path.join(ROOT, "app", "build.gradle.kts")
    groovy = os.path.join(ROOT, "app", "build.gradle")
    is_kts = os.path.exists(kts)
    p = kts if is_kts else groovy
    s = read(p)

    # applicationId
    s = re.sub(r'applicationId\s*=\s*"[^"]+"', f'applicationId = "{APP_ID}"', s)
    s = re.sub(r'applicationId\s+"[^"]+"', f'applicationId "{APP_ID}"', s)

    # minSdk >= 23
    if is_kts:
        s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion",
                   "minSdk = maxOf(flutter.minSdkVersion, 23)", s)
    else:
        s = re.sub(r"minSdkVersion\s+flutter\.minSdkVersion",
                   "minSdkVersion Math.max(flutter.minSdkVersion, 23)", s)
        s = re.sub(r"minSdk\s*=\s*flutter\.minSdkVersion",
                   "minSdk = Math.max(flutter.minSdkVersion, 23)", s)

    # release signing (सिर्फ़ तब जब key फ़ाइल मौजूद हो)
    key = os.path.join(ROOT, "app", "upload.jks")
    if os.path.exists(key) and "signingConfigs" not in s:
        if is_kts:
            block = (
                '    signingConfigs {\n'
                '        create("release") {\n'
                '            storeFile = file("upload.jks")\n'
                '            storePassword = System.getenv("KEYSTORE_PASSWORD")\n'
                '            keyAlias = System.getenv("KEY_ALIAS") ?: "upload"\n'
                '            keyPassword = System.getenv("KEYSTORE_PASSWORD")\n'
                '        }\n'
                '    }\n\n'
                '    buildTypes {'
            )
            s = s.replace("    buildTypes {", block, 1)
            s = re.sub(r'signingConfig\s*=\s*signingConfigs\.getByName\("debug"\)',
                       'signingConfig = signingConfigs.getByName("release")', s)
        else:
            block = (
                '    signingConfigs {\n'
                '        release {\n'
                '            storeFile file("upload.jks")\n'
                '            storePassword System.getenv("KEYSTORE_PASSWORD")\n'
                '            keyAlias System.getenv("KEY_ALIAS") ?: "upload"\n'
                '            keyPassword System.getenv("KEYSTORE_PASSWORD")\n'
                '        }\n'
                '    }\n\n'
                '    buildTypes {'
            )
            s = s.replace("    buildTypes {", block, 1)
            s = re.sub(r"signingConfig\s*=?\s*signingConfigs\.debug",
                       "signingConfig signingConfigs.release", s)
        print("release signing ✓")
    else:
        print("release signing: key नहीं मिली – debug key से साइन होगा")

    write(p, s)
    print("gradle ✓")


if __name__ == "__main__":
    if not os.path.isdir(ROOT):
        sys.exit("android फ़ोल्डर नहीं मिला – पहले flutter create चलाएँ")
    patch_manifest()
    patch_gradle()
