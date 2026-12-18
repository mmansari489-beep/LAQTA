# إعداد تسجيل الدخول والدفع (Firebase + Google Play)

التطبيق جاهز ويشتغل الحين بدونهم (وضع الضيف ونقاط مجانية على الجوال). أول ما تسوي الخطوات هذي وترسل لي الملفات، يشتغل تسجيل الدخول والدفع الحقيقي.

---

## أولاً: Firebase (تسجيل الدخول)

1. ادخل [console.firebase.google.com](https://console.firebase.google.com) بحساب قوقل حقك، واضغط **Add project**، وسمّه `Laqta`.
2. من صفحة المشروع اضغط أيقونة **Android** وعبّي:
   - **Package name:** `com.laqta.app`
   - **SHA-1** (مفتاح التوقيع الحالي):
     ```
     E5:3B:D6:34:80:49:42:8D:B9:61:36:FC:47:DA:D0:0E:B3:02:B2:AC
     ```
   - بعد ما تسجّل التطبيق، روح **Project settings ← Your apps** وأضف كمان **SHA-256**:
     ```
     E3:1D:26:46:FD:F5:E2:55:12:C3:D8:29:D8:85:4A:80:9C:67:F9:60:85:1C:B9:05:DD:22:AC:2A:73:E6:BC:01
     ```
3. نزّل ملف **google-services.json** وأرسله لي (أنا أحطه في `android/app/`).
4. من القائمة: **Build ← Authentication ← Get started ← Sign-in method** وفعّل:
   - **Phone** (الدخول برقم الجوال)
   - **Google** (اختر إيميل الدعم وحفظ)
   - **Anonymous** (عشان «جرّب بدون حساب» ينربط بحسابه لما يسجّل بعدين)
5. رسائل الـSMS تحتاج خطة **Blaze** (الدفع حسب الاستخدام): **Upgrade** تحت يسار الصفحة، وحط بطاقة. ورسائل التجربة مجانية لو استخدمت أرقام تجربة:
   - في **Phone** أضف رقم تجربة، مثلاً `+966500000000` والرمز `123456`.
   - من **Settings ← SMS region policy** اسمح بالسعودية.
6. أرسل لي **Project ID** (يطلع في Project settings، مثل `laqta-12ab3`).

> لما يجي Google Play: بيعطيك SHA-1 ثاني (**App signing key**). أضفه بعدين في Firebase بنفس الطريقة.

---

## ثانياً: Google Play Console (الدفع)

1. سجّل في [play.google.com/console](https://play.google.com/console) (رسوم مرة وحدة **25 دولار**). اختر حساب **شخصي** أو **منظمة** (المنظمة تحتاج رقم D-U-N-S). وأكمل التحقق من الهوية.
2. **Create app**:
   - الاسم: `لقطة`
   - اللغة: العربية
   - التطبيق: App
   - مجاني: Free
3. ارفع أول نسخة في **Testing ← Internal testing**. لازم تكون مرفوعة قبل ما تقدر تضيف المنتجات (أنا أجهّز لك ملف AAB موقّع بمفتاح الإصدار).
4. **Monetize ← Products ← Subscriptions**: أنشئ 6 اشتراكات. كل واحد فيه **base plan** واحد بالسعر والمدة:

   | Product ID | المدة | السعر |
   |---|---|---|
   | `laqta_pro_monthly` | شهري | 19 ريال |
   | `laqta_pro_yearly` | سنوي | 190 ريال |
   | `laqta_premium_monthly` | شهري | 39 ريال |
   | `laqta_premium_yearly` | سنوي | 390 ريال |
   | `laqta_business_monthly` | شهري | 99 ريال |
   | `laqta_business_yearly` | سنوي | 990 ريال |

   فعّل كل واحد (**Activate**).
5. **Monetize ← Products ← In-app products**: أنشئ `laqta_topup_100` بسعر **9 ريال** (شحن 100 نقطة) وفعّله.
6. **Settings ← License testing**: أضف إيميلك وإيميلات اللي بيجربون. يشترون بدون ما ينسحب منهم فلوس.
7. **حساب الخدمة (للتحقق من الدفع في الخادم):**
   1. في [console.cloud.google.com](https://console.cloud.google.com) (نفس مشروع Firebase) فعّل **Google Play Android Developer API**.
   2. **IAM & Admin ← Service accounts ← Create**، باسم `laqta-billing`، وبعدها **Keys ← Add key ← JSON** ونزّل الملف.
   3. في Play Console: **Users and permissions ← Invite new users**، وحط إيميل حساب الخدمة. اعطه:
      - **View financial data**
      - **Manage orders and subscriptions**
   4. أرسل لي ملف JSON بطريقة آمنة. هذا مفتاح سري، لا تحطه في قروب ولا في الكود.

> ملاحظة: حسابات المطورين الشخصية الجديدة لازم تسوي **اختبار مغلق** مع 12 شخص لمدة 14 يوم قبل النشر للكل.

---

## وش أسوي أنا بعدها

- أحط `google-services.json` وأبني التطبيق، ويشتغل الدخول بالجوال وقوقل.
- في الخادم أضبط:
  ```
  FIREBASE_PROJECT_ID=<Project ID>
  AUTH_REQUIRED=true
  PLAY_PACKAGE_NAME=com.laqta.app
  GOOGLE_PLAY_SERVICE_ACCOUNT_FILE=/path/to/laqta-billing.json
  ```
- أجهّز مفتاح توقيع للإصدار، وأرفع النسخة على Play.

## سؤال الآيفون

الدفع عن طريق Google Play يشتغل على **أندرويد فقط**. الآيفون يحتاج:
- نسخة iOS من التطبيق، ودفع Apple (In-App Purchase).
- حساب Apple Developer بـ **99 دولار سنوياً**.
- جهاز ماك للبناء.

نقدر نضيف دفع أبل للخادم بعدين بنفس الطريقة. تسجيل الدخول نفسه (Firebase) يشتغل على الآيفون عادي.
