/// The bundled chimes (`assets/sounds/`).
///
/// [id] is persisted and sent to Kotlin, so never change one. Ids are valid
/// Android resource names.
enum Chime {
  bells('bells_2s'),
  nit('nit_notify'),
  notification7('notification7'),
  notify1('notify1'),
  threeNote('three_notify');

  const Chime(this.id);

  final String id;

  /// Null for an unknown id, e.g. a chime dropped in a later version.
  static Chime? byId(String id) {
    for (final chime in values) {
      if (chime.id == id) return chime;
    }
    return null;
  }
}
