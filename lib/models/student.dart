class Student {
  final String id, name, program, cohort, phone;
  final bool active;
  final int? age;
  final String sex, dateOfBirth, organization, photoPath;
  final List<String> sexChangeHistory;

  const Student({
    required this.id, required this.name, required this.program,
    required this.cohort, this.phone = '', this.active = true,
    this.age, this.sex = '', this.dateOfBirth = '',
    this.organization = '', this.photoPath = '',
    this.sexChangeHistory = const [],
  });

  Student copyWith({
    String? id, String? name, String? program, String? cohort,
    String? phone, bool? active, int? age, String? sex,
    String? dateOfBirth, String? organization, String? photoPath,
    List<String>? sexChangeHistory,
  }) => Student(
    id: id ?? this.id, name: name ?? this.name,
    program: program ?? this.program, cohort: cohort ?? this.cohort,
    phone: phone ?? this.phone, active: active ?? this.active,
    age: age ?? this.age, sex: sex ?? this.sex,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    organization: organization ?? this.organization,
    photoPath: photoPath ?? this.photoPath,
    sexChangeHistory: sexChangeHistory ?? this.sexChangeHistory,
  );

  Map<String, dynamic> toMap() => {
    'id': id, 'name': name, 'program': program, 'cohort': cohort,
    'phone': phone, 'active': active, 'age': age, 'sex': sex,
    'dateOfBirth': dateOfBirth, 'organization': organization,
    'photoPath': photoPath, 'sexChangeHistory': sexChangeHistory,
  };

  factory Student.fromMap(Map map) => Student(
    id: '${map['id'] ?? ''}'.trim(),
    name: '${map['name'] ?? ''}'.trim(),
    program: '${map['program'] ?? ''}'.trim(),
    cohort: '${map['cohort'] ?? ''}'.trim(),
    phone: '${map['phone'] ?? ''}'.trim(),
    active: map['active'] != false,
    age: map['age'] is num ? (map['age'] as num).toInt() : int.tryParse('${map['age'] ?? ''}'),
    sex: '${map['sex'] ?? ''}'.trim(),
    dateOfBirth: '${map['dateOfBirth'] ?? ''}'.trim(),
    organization: '${map['organization'] ?? ''}'.trim(),
    photoPath: '${map['photoPath'] ?? ''}'.trim(),
    sexChangeHistory: (map['sexChangeHistory'] is List)
      ? (map['sexChangeHistory'] as List).map((e) => '$e').toList() : const [],
  );
}
