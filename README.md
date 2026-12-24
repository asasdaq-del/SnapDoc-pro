# SnapDoc Pro — خطوات البناء والرفع على Google Play

## 1) إنشاء المشروع
اختر معرّفاً خاصاً بك قبل أول رفع، لأنه **لا يمكن تغييره بعد النشر**. استبدل `com.yourname` باسمك أو نطاقك:

```
flutter create --org com.yourname snapdoc_pro
```

سيكون معرّف التطبيق `com.yourname.snapdoc_pro`.

ثم انسخ `pubspec.yaml` و`lib/` من هذه الحزمة فوق المشروع، واحذف `test/widget_test.dart` (ملف تجريبي لا يطابق هذا الكود)، ونفّذ:

```
flutter pub get
flutter analyze
```

## 2) إنشاء مفتاح التوقيع (مرة واحدة)

```
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

احفظ الملف وكلمة المرور في مكان آمن، ولا تشاركهما.

## 3) ملف `android/key.properties`

```
storePassword=كلمة_المرور
keyPassword=كلمة_المرور
keyAlias=upload
storeFile=/المسار/الكامل/upload-keystore.jks
```

على ويندوز اكتب المسار بشرطات مائلة `/`. لا ترفع هذا الملف إلى Git.

## 4) تعديل `android/app/build.gradle.kts`

في أعلى الملف، قبل `plugins`:

```kotlin
import java.util.Properties
import java.io.FileInputStream
```

بعد `plugins { ... }` وقبل `android {`:

```kotlin
val keystoreProperties = Properties()
val keystorePropertiesFile = rootProject.file("key.properties")
if (keystorePropertiesFile.exists()) {
    keystoreProperties.load(FileInputStream(keystorePropertiesFile))
}
```

داخل `android { }` وقبل `buildTypes`:

```kotlin
    signingConfigs {
        create("release") {
            keyAlias = keystoreProperties["keyAlias"] as String
            keyPassword = keystoreProperties["keyPassword"] as String
            storeFile = keystoreProperties["storeFile"]?.let { file(it) }
            storePassword = keystoreProperties["storePassword"] as String
        }
    }
```

وداخل `buildTypes { release { } }` استبدل سطر `signingConfigs.getByName("debug")` بـ:

```kotlin
            signingConfig = signingConfigs.getByName("release")
```

## 5) البناء والرفع

```
flutter build appbundle --release
```

ارفع `build/app/outputs/bundle/release/app-release.aab` إلى Google Play Console.

أنشئ منتج **In-app product** بالمعرّف `snapdoc_pro_lifetime` وفعّله، ثم جرّب الشراء من مسار اختبار داخلي.

عند كل تحديث لاحق ارفع رقم الإصدار في `pubspec.yaml` (مثلاً `1.0.1+2`).
