# SnapDoc Pro — ملفات المشروع الجاهزة للبناء

## خطوات التشغيل والبناء للرفع على Google Play
1. أنشئ مشروع Flutter جديد:
   `flutter create snapdoc_pro`
2. انسخ الملفات الموجودة في هذه الحزمة (`pubspec.yaml`, `lib/main.dart`, `lib/services/billing_service.dart`) إلى نفس المسارات داخل المشروع.
3. نزّل الحزم:
   `flutter pub get`
4. ابنِ حزمة النشر (App Bundle):
   `flutter build appbundle --release`
5. ارفع الملف `build/app/outputs/bundle/release/app-release.aab` إلى Google Play Console.
6. أنشئ منتج **In-app product** بالمعرّف `snapdoc_pro_lifetime` وفعّله قبل اختبار الشراء.
