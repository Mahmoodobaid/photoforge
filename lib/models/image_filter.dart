enum ImageFilter {
  original,
  blackAndWhite,
  sepia,
  vintage,
  dramatic,
  moody,
  cool,
  warm;

  String get label => switch (this) {
    ImageFilter.original => 'أصلي',
    ImageFilter.blackAndWhite => 'أبيض وأسود',
    ImageFilter.sepia => 'سيبيا',
    ImageFilter.vintage => 'قديم',
    ImageFilter.dramatic => 'درامي',
    ImageFilter.moody => 'غامق',
    ImageFilter.cool => 'بارد',
    ImageFilter.warm => 'دافئ',
  };

  String get hint => switch (this) {
    ImageFilter.original => 'بدون فلتر',
    ImageFilter.blackAndWhite => 'تدرج رمادي كلاسيكي',
    ImageFilter.sepia => 'دفء بني قديم',
    ImageFilter.vintage => 'ألوان باهتة دافئة',
    ImageFilter.dramatic => 'تباين قوي',
    ImageFilter.moody => 'إضاءة هادئة',
    ImageFilter.cool => 'درجات زرقاء منعشة',
    ImageFilter.warm => 'درجات ذهبية دافئة',
  };
}
