class Counter {
  int? id;
  String name;
  String? value;
  String? imagePath;
  String? city;
  String? neighborhood;
  bool isComplete;

  Counter({
    this.id,
    required this.name,
    this.value,
    this.imagePath,
    this.city,
    this.neighborhood,
    this.isComplete = false,
  });

  factory Counter.fromMap(Map<String, dynamic> map) {
    return Counter(
      id: map['id'],
      name: map['name'],
      value: map['value'],
      imagePath: map['imagePath'],
      city: map['city'],
      neighborhood: map['neighborhood'],
      isComplete: map['isComplete'] == 1,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'value': value,
      'imagePath': imagePath,
      'city': city,
      'neighborhood': neighborhood,
      'isComplete': isComplete ? 1 : 0,
    };
  }
}
