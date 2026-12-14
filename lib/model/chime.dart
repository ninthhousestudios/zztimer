/// The bundled chimes (`assets/sounds/`).
///
/// [id] is persisted and sent to Kotlin, so never change one. Ids are valid
/// Android resource names.
enum Chime {
  bells('bells_2s', 'Church bell'),
  nit('nit_notify', 'Nit'),
  notification7('notification7', 'Notification 7'),
  notify1('notify1', 'Phone'),
  threeNote('three_notify', 'Three notes');

  const Chime(this.id, this.label);

  final String id;

  /// Shown in the UI; free to change.
  final String label;

  /// Null for an unknown id, e.g. a chime dropped in a later version.
  static Chime? byId(String id) {
    for (final chime in values) {
      if (chime.id == id) return chime;
    }
    return null;
  }
}
