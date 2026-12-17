Du an Flutter "Nhac viec" - Giai doan B + C.
- lib/                 ma nguon app
- assets/ringtones/    6 nhac chuong tu tong hop (tools/make_ringtones.py)
- tools/patch_android.py  chay sau 'flutter create' de them quyen + man hinh khoa may
- firebase/firestore.rules
Thu muc android/ va web/ se duoc tao tu dong luc build:
  flutter create --org com.nhacviec --project-name nhacviec .
  python3 tools/patch_android.py .
