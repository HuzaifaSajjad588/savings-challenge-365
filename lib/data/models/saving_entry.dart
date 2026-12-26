/// Where a saving was kept or sent. Old entries default to [PaymentPlace.cash].
enum PaymentPlace {
  cash('cash', 'Cash'),
  easypaisa('easypaisa', 'Easypaisa'),
  jazzCash('jazzcash', 'JazzCash'),
  bank('bank', 'Bank');

  const PaymentPlace(this.key, this.label);

  final String key;
  final String label;

  static PaymentPlace fromKey(Object? raw) {
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      for (final place in PaymentPlace.values) {
        if (place.key == normalized) return place;
      }
    }
    return PaymentPlace.cash;
  }
}

/// A single completed saving tile. [amount] is unique across the challenge.
class SavingEntry {
  SavingEntry({
    required this.amount,
    required this.savedAt,
    this.note,
    this.paymentPlace = PaymentPlace.cash,
    DateTime? updatedAt,
  }) : updatedAt = (updatedAt ?? savedAt).toUtc();

  final int amount;
  final DateTime savedAt;
  final String? note;
  final PaymentPlace paymentPlace;
  final DateTime updatedAt;

  SavingEntry copyWith({
    int? amount,
    DateTime? savedAt,
    String? note,
    bool clearNote = false,
    PaymentPlace? paymentPlace,
    DateTime? updatedAt,
  }) {
    return SavingEntry(
      amount: amount ?? this.amount,
      savedAt: savedAt ?? this.savedAt,
      note: clearNote ? null : (note ?? this.note),
      paymentPlace: paymentPlace ?? this.paymentPlace,
      updatedAt: updatedAt ?? DateTime.now().toUtc(),
    );
  }

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'savedAt': savedAt.toIso8601String(),
        if (note != null && note!.trim().isNotEmpty) 'note': note!.trim(),
        'paymentPlace': paymentPlace.key,
        'updatedAt': updatedAt.toUtc().toIso8601String(),
      };

  factory SavingEntry.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final rawSavedAt = json['savedAt'];
    if (rawAmount is! int || rawAmount < 1) {
      throw const FormatException('Entry amount must be a positive integer');
    }
    if (rawSavedAt is! String) {
      throw const FormatException('Entry savedAt must be an ISO string');
    }
    final parsedSavedAt = DateTime.parse(rawSavedAt);
    final rawNote = json['note'];
    if (rawNote != null && rawNote is! String) {
      throw const FormatException('Entry note must be a string');
    }
    final rawUpdatedAt = json['updatedAt'];
    final parsedUpdatedAt = rawUpdatedAt is String
        ? DateTime.tryParse(rawUpdatedAt)?.toUtc() ?? parsedSavedAt.toUtc()
        : parsedSavedAt.toUtc();

    return SavingEntry(
      amount: rawAmount,
      savedAt: parsedSavedAt,
      note: rawNote?.trim().isEmpty == true ? null : rawNote?.trim(),
      paymentPlace: PaymentPlace.fromKey(json['paymentPlace']),
      updatedAt: parsedUpdatedAt,
    );
  }
}

/// Tombstone for an undone/deleted tile so it stays deleted during cross-device sync.
class DeletedTile {
  DeletedTile({
    required this.amount,
    required DateTime deletedAt,
  }) : deletedAt = deletedAt.toUtc();

  final int amount;
  final DateTime deletedAt;

  Map<String, dynamic> toJson() => {
        'amount': amount,
        'deletedAt': deletedAt.toUtc().toIso8601String(),
      };

  factory DeletedTile.fromJson(Map<String, dynamic> json) {
    final rawAmount = json['amount'];
    final rawDeletedAt = json['deletedAt'];
    if (rawAmount is! int || rawAmount < 1) {
      throw const FormatException('DeletedTile amount must be a positive int');
    }
    if (rawDeletedAt is! String) {
      throw const FormatException('DeletedTile deletedAt must be an ISO string');
    }
    return DeletedTile(
      amount: rawAmount,
      deletedAt: DateTime.parse(rawDeletedAt).toUtc(),
    );
  }
}
