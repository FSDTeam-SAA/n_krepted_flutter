/// Rules for the display position of signature dishes. The backend enforces
/// the same rules; these show the message before the request is sent.
const signaturePositions = [1, 2, 3];

const signaturePositionRequiredMessage =
    'Bitte eine Position (1 bis 3) für das Signature-Gericht angeben.';

String signaturePositionTakenMessage(int position, String name) =>
    'Position $position ist bereits durch „$name“ belegt. '
    'Bitte zuerst die Position von „$name“ ändern.';

/// A signature dish (other than the one being edited) and its position.
typedef PositionedDish = ({String name, int? position});

/// The name of the dish already holding [position], if any.
String? signaturePositionOccupant(
  Iterable<PositionedDish> others,
  int position,
) {
  for (final dish in others) {
    if (dish.position == position) return dish.name;
  }
  return null;
}

/// Validator message for the selected [position], or null when it is valid.
String? validateSignaturePosition(
  int? position,
  Iterable<PositionedDish> others,
) {
  if (position == null || !signaturePositions.contains(position)) {
    return signaturePositionRequiredMessage;
  }
  final occupant = signaturePositionOccupant(others, position);
  return occupant == null
      ? null
      : signaturePositionTakenMessage(position, occupant);
}
