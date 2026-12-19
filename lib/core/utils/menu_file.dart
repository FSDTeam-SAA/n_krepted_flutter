/// Rules for a restaurant menu file. The backend enforces the same rules;
/// checking first spares a failed upload.
const _maxPdfBytes = 10 * 1024 * 1024;
const _maxImageBytes = 20 * 1024 * 1024;

const menuImageExtensions = ['jpg', 'jpeg', 'png', 'webp', 'avif'];

/// The MIME type sent for a menu file name, or null when it is not allowed.
String? menuMimeType(String fileName) {
  final extension = fileName.split('.').last.toLowerCase();
  if (extension == 'pdf') return 'application/pdf';
  if (!menuImageExtensions.contains(extension)) return null;
  return extension == 'jpg' ? 'image/jpeg' : 'image/$extension';
}

/// Why the file cannot be uploaded as a menu, or null when it can.
String? menuFileError(String fileName, int bytes) {
  final mimeType = menuMimeType(fileName);
  if (mimeType == null) {
    return 'Bitte die Speisekarte als PDF oder Bild (JPG, PNG, WebP, AVIF) hochladen.';
  }
  if (mimeType == 'application/pdf') {
    return bytes > _maxPdfBytes
        ? 'Die PDF-Datei darf höchstens 10 MB groß sein.'
        : null;
  }
  return bytes > _maxImageBytes
      ? 'Das Bild darf höchstens 20 MB groß sein.'
      : null;
}
