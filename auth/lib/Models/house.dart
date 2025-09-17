class House {
  final int? id;
  final String houseName;
  final String counterId;
  final String? scannedValue;

  House({
    this.id,
    required this.houseName,
    required this.counterId,
    this.scannedValue,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'houseName': houseName,
      'counterId': counterId,
      'scannedValue': scannedValue,
    };
  }

  factory House.fromMap(Map<String, dynamic> map) {
    return House(
      id: map['id'],
      houseName: map['houseName'],
      counterId: map['counterId'],
      scannedValue: map['scannedValue'],
    );
  }
}
