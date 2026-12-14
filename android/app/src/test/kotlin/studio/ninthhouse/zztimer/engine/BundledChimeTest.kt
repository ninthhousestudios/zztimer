package studio.ninthhouse.zztimer.engine

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Test
import studio.ninthhouse.zztimer.R

class BundledChimeTest {
    /** model_test.dart checks the Dart ids against the same directory. */
    @Test
    fun `ids are the bundled files, as resource names`() {
        // Gradle runs unit tests with the module dir (android/app) as cwd.
        val files = File("../../assets/sounds").listFiles() ?: error("assets/sounds is a directory")
        val bundled = files.filter { it.extension == "ogg" }
            .map { it.nameWithoutExtension.replace('-', '_') }
            .toSet()
        assertEquals(bundled, BundledChime.entries.map { it.id }.toSet())
    }

    @Test
    fun `each id plays its own file`() {
        for (chime in BundledChime.entries) {
            assertEquals(chime.id, R.raw::class.java.getField(chime.id).getInt(null), chime.resId)
        }
    }

    @Test
    fun `null and unknown ids resolve to the default`() {
        for (chime in BundledChime.entries) assertEquals(chime, BundledChime.resolve(chime.id))
        assertEquals(BundledChime.Bells, BundledChime.resolve(null))
        assertEquals(BundledChime.Bells, BundledChime.resolve("gone"))
    }
}
