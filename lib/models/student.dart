class Student {
  final String id;
  final String name;
  final String program;
  final String cohort;
  final String phone;
  final bool active;
  final int? age;
  final String dateOfBirth;
  final String sex;
  final String photoBase64;

  const Student({
    required this.id,
    required this.name,
    required this.program,
    required this.cohort,
    this.phone = '',
    this.active = true,
    this.age,
    this.dateOfBirth = '',
    this.sex = '',
    this.photoBase64 = '',
  });

  Student copyWith({
    String? id, String? name, String? program, String? cohort,
    String? phone, bool? active, int? age, String? dateOfBirth,
    String? sex, String? photoBase64,
  }) => Student(
    id: id ?? this.id,
    name: name ?? this.name,
    program: program ?? this.program,
    cohort: cohort ?? this.cohort,
    phone: phone ?? this.phone,
    active: active ?? this.active,
    age: age ?? this.age,
    dateOfBirth: dateOfBirth ?? this.dateOfBirth,
    sex: sex ?? this.sex,
    photoBase64: photoBase64 ?? this.photoBase64,
  );

  Map<String, dynamic> toMap() => {
    'id': id, 'name': name, 'program': program, 'cohort': cohort,
    'phone': phone, 'active': active, 'age': age,
    'dateOfBirth': dateOfBirth, 'sex': sex, 'photoBase64': photoBase64,
  };

  factory Student.fromMap(Map map) => Student(
    id: '${map['id'] ?? ''}'.trim(),
    name: '${map['name'] ?? ''}'.trim(),
    program: '${map['program'] ?? ''}'.trim(),
    cohort: '${map['cohort'] ?? ''}'.trim(),
    phone: '${map['phone'] ?? ''}'.trim(),
    active: map['active'] != false,
    age: map['age'] == null ? null : int.tryParse('${map['age']}'),
    dateOfBirth: '${map['dateOfBirth'] ?? ''}'.trim(),
    sex: '${map['sex'] ?? ''}'.trim(),
    photoBase64: '${map['photoBase64'] ?? ''}',
  );
}
