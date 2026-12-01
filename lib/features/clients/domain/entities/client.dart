class Client {
  const Client({
    required this.id,
    required this.userId,
    required this.name,
    this.phone,
    this.email,
    this.document,
    this.address,
    this.notes,
    this.createdAt,
  });

  static const _unset = Object();

  final String id;
  final String userId;
  final String name;
  final String? phone;
  final String? email;
  final String? document;
  final String? address;
  final String? notes;
  final String? createdAt;

  Client copyWith({
    String? name,
    Object? phone = _unset,
    Object? email = _unset,
    Object? document = _unset,
    Object? address = _unset,
    Object? notes = _unset,
  }) {
    return Client(
      id: id,
      userId: userId,
      name: name ?? this.name,
      phone: identical(phone, _unset) ? this.phone : phone as String?,
      email: identical(email, _unset) ? this.email : email as String?,
      document:
          identical(document, _unset) ? this.document : document as String?,
      address: identical(address, _unset) ? this.address : address as String?,
      notes: identical(notes, _unset) ? this.notes : notes as String?,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toSyncPayload() {
    return {
      'id': id,
      'user_id': userId,
      'name': name,
      'phone': phone,
      'email': email,
      'document': document,
      'address': address,
      'notes': notes,
      if (createdAt != null) 'created_at': createdAt,
    };
  }
}
