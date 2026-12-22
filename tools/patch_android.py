"""Chay sau 'flutter create': them quyen, bat man hinh khi khoa may, nang minSdk. Chay lai nhieu lan van an toan."""
import os, re, sys
root = sys.argv[1] if len(sys.argv) > 1 else '.'
man = os.path.join(root, 'android/app/src/main/AndroidManifest.xml')
s = open(man, encoding='utf-8').read()

perms = [
 'INTERNET', 'POST_NOTIFICATIONS', 'SCHEDULE_EXACT_ALARM', 'USE_EXACT_ALARM', 'USE_FULL_SCREEN_INTENT',
 'WAKE_LOCK', 'VIBRATE', 'FOREGROUND_SERVICE', 'FOREGROUND_SERVICE_MEDIA_PLAYBACK',
 'RECEIVE_BOOT_COMPLETED', 'REQUEST_IGNORE_BATTERY_OPTIMIZATIONS', 'READ_MEDIA_AUDIO',
]
add = ''
for p in perms:
    line = '<uses-permission android:name="android.permission.%s"/>' % p
    if line not in s and ('android.permission.%s"' % p) not in s:
        add += '    ' + line + '\n'
s = re.sub(r'(<manifest[^>]*>\s*\n)', lambda m: m.group(1) + add, s, count=1)

# Tat Impeller (do hoa moi) vi mot so may Realme/Oppo bi mang hinh den hoac cham khi mo qua man hinh khoa.
if 'EnableImpeller' not in s:
    s = re.sub(r'(<application[^>]*>)', lambda m: m.group(1) + '\n        <meta-data android:name="io.flutter.embedding.android.EnableImpeller" android:value="false" />', s, count=1)

if 'android:showWhenLocked' not in s:
    s = s.replace('<activity', '<activity\n            android:showWhenLocked="true"\n            android:turnScreenOn="true"', 1)
s = re.sub(r'android:label="[^"]*"', 'android:label="Nhắc việc"', s, count=1)
open(man, 'w', encoding='utf-8').write(s)

for name in ('android/app/build.gradle.kts', 'android/app/build.gradle'):
    g = os.path.join(root, name)
    if os.path.exists(g):
        t = open(g, encoding='utf-8').read()
        t = t.replace('minSdk = flutter.minSdkVersion', 'minSdk = 24').replace('minSdkVersion flutter.minSdkVersion', 'minSdkVersion 24')
        open(g, 'w', encoding='utf-8').write(t)
print('patch ok')
