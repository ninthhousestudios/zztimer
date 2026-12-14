package studio.ninthhouse.zztimer.engine

import androidx.annotation.RawRes
import studio.ninthhouse.zztimer.R

/**
 * The bundled chimes. Ids match `Chime` in lib/model/chime.dart; both test
 * suites check their ids against the files in assets/sounds/.
 *
 * R.raw is generated from assets/sounds/ at build time (app/build.gradle.kts).
 * Static R.raw references, not a lookup by name, so a missing file fails the
 * build and release resource shrinking keeps the files.
 */
enum class BundledChime(val id: String, @param:RawRes val resId: Int) {
    Bells("bells_2s", R.raw.bells_2s),
    Nit("nit_notify", R.raw.nit_notify),
    Notification7("notification7", R.raw.notification7),
    Notify1("notify1", R.raw.notify1),
    ThreeNote("three_notify", R.raw.three_notify);

    companion object {
        val DEFAULT = Bells

        /** Null or unknown ids resolve to [DEFAULT]: a wrong chime beats silence. */
        fun resolve(id: String?): BundledChime = entries.firstOrNull { it.id == id } ?: DEFAULT
    }
}
