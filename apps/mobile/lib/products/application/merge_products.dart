import '../domain/product.dart';

/// [local] in its order, with the values of the fresher product of the same key from [remote], then the
/// products of [remote] that are not in it. The user's own product is the exception: the device holds its
/// newest version, an edit may not be on the server yet, so the server never replaces it (R3).
List<Product> mergeProducts(List<Product> local, List<Product> remote) {
  final fresh = {for (final p in remote) p.key: p};
  final listed = [for (final p in local) p.isMine ? p : fresh[p.key] ?? p];
  final seen = {for (final p in listed) p.key};
  return [
    ...listed,
    for (final p in remote)
      if (seen.add(p.key)) p,
  ];
}
