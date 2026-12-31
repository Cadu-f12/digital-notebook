class RecordsSnapshot<T> {
  const RecordsSnapshot(
    this.records, {
    required this.isFromCache,
    this.invalidDocumentCount = 0,
  });

  final List<T> records;
  final bool isFromCache;
  final int invalidDocumentCount;
}
