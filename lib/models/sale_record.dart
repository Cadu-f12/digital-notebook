class SaleRecord {
  const SaleRecord({
    required this.id,
    required this.employeeId,
    required this.paymentMethodId,
    required this.productName,
    required this.quantity,
    required this.grossAmount,
    required this.soldAt,
    required this.hasPendingWrites,
    this.createdAt,
    this.updatedAt,
    this.notes,
    this.soldAtSubMicrosecond = 0,
  });

  final String id;
  final String employeeId;
  final String paymentMethodId;
  final String productName;
  final int quantity;
  final int grossAmount;
  final DateTime soldAt;
  final int soldAtSubMicrosecond;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  final bool hasPendingWrites;
  final String? notes;
}
