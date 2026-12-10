abstract final class BedHourSlots {
  static const labels = <String>[
    'เที่ยงคืน-ตี3',
    'ตี3-6โมงเช้า',
    '6โมงเช้า-9โมง',
    '9โมง-เที่ยง',
    'เที่ยง-บ่าย3',
    'บ่าย3-6โมงเย็น',
    '6โมงเย็น-3ทุ่ม',
    '3ทุ่ม-เที่ยงคืน',
  ];

  static String? labelFor(int slot) {
    if (slot < 0 || slot >= labels.length) return null;
    return labels[slot];
  }
}
