class PaymentMethodRecord {
  const PaymentMethodRecord({
    required this.id,
    required this.name,
    required this.active,
    this.commissionRate,
    this.operationFeeRate,
    this.invalidOperationFeeRate = false,
  });

  final String id;
  final String name;
  final bool active;
  final int? commissionRate;
  final int? operationFeeRate;
  final bool invalidOperationFeeRate;
}
