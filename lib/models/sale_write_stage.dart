enum SaleWriteStage { local, confirmed }

final class SaleWriteException implements Exception {
  const SaleWriteException({this.accessDenied = false});

  final bool accessDenied;
}
