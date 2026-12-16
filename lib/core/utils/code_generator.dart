import 'dart:math';

/// Generates short, uppercase alphanumeric identifiers excluding visually
/// confusing characters (`0`, `1`, `I`, `O`).
class CodeGenerator {
  CodeGenerator._();

  static const String unambiguousAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';

  static String generateId({int length = 7, Random? random}) {
    final rng = random ?? Random.secure();
    return List.generate(
      length,
      (_) => unambiguousAlphabet[rng.nextInt(unambiguousAlphabet.length)],
    ).join();
  }
}
