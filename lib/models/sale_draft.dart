class SaleDraft {
  const SaleDraft({
    required this.productName,
    required this.quantity,
    required this.grossAmount,
    required this.paymentMethodId,
    this.notes,
    this.day,
  });

  final String productName;
  final int quantity;
  final int grossAmount;
  final String paymentMethodId;
  final String? notes;
  final DateTime? day;
}

class NewSaleIdentity {
  const NewSaleIdentity(this.id, this.soldAt);

  final String id;
  final DateTime soldAt;
}
