package hello24.app

import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.util.Log
import org.godotengine.godot.GodotActivity

/**
 * GodotAdventureActivity — extends official GodotActivity from godot-lib.
 *
 * GodotActivity provides:
 * - Proper initialization of R.layout.godot_app_layout
 * - Automatic GodotFragment lifecycle and container binding
 * - Fullscreen, window focus, touch input and sensor handling
 * - OpenGL/Vulkan rendering setup
 */
class GodotAdventureActivity : GodotActivity() {

    companion object {
        private const val TAG = "GodotAdventureActivity"
        const val EXTRA_ADVENTURE_ID = "adventure_id"
    }

    private var adventureId: String = ""
    private lateinit var mainPckPath: String

    override fun onCreate(savedInstanceState: Bundle?) {
        adventureId = intent.getStringExtra(EXTRA_ADVENTURE_ID) ?: ""
        mainPckPath = ensureMainPackExtracted()
        Log.d(TAG, "Starting GodotAdventureActivity for: $adventureId (pck=$mainPckPath)")
        super.onCreate(savedInstanceState)
    }

    private fun ensureMainPackExtracted(): String {
        val outFile = java.io.File(filesDir, "main.pck")
        try {
            val assetSize = assets.openFd("main.pck").use { it.length }
            if (!outFile.exists() || outFile.length() != assetSize) {
                assets.open("main.pck").use { input ->
                    java.io.FileOutputStream(outFile).use { output ->
                        input.copyTo(output)
                    }
                }
                Log.d(TAG, "Extracted main.pck to ${outFile.absolutePath} (${outFile.length()} bytes)")
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed extracting main.pck from assets: ${e.message}")
            // Fallback copy without openFd check (in case compressed in APK)
            if (!outFile.exists()) {
                try {
                    assets.open("main.pck").use { input ->
                        java.io.FileOutputStream(outFile).use { output ->
                            input.copyTo(output)
                        }
                    }
                } catch (ex: Exception) {
                    Log.e(TAG, "Fallback copy failed: ${ex.message}")
                }
            }
        }
        return outFile.absolutePath
    }

    override fun getCommandLine(): List<String> {
        // Use extracted filesystem path for main.pck + OpenGL ES 3 driver
        return listOf("--main-pack", mainPckPath, "--rendering-driver", "opengl3")
    }

    override fun onGodotSetupCompleted() {
        super.onGodotSetupCompleted()
        Log.d(TAG, "Godot setup completed ✓ (waiting for main loop before launching $adventureId)")
    }

    override fun onGodotMainLoopStarted() {
        super.onGodotMainLoopStarted()
        Log.d(TAG, "Godot main loop started ✓ — scheduling launch_adventure: $adventureId")
        if (adventureId.isNotEmpty()) {
            // Delay slightly so AIBridge._ready() finishes connecting to GodotBridgePlugin signal
            Handler(Looper.getMainLooper()).postDelayed({
                val actionJson = """{"type":"launch_adventure","adventure_id":"$adventureId"}"""
                Log.d(TAG, "Dispatching delayed launch_adventure → Godot: $actionJson")
                GodotBridgePlugin.instance?.receiveFlutterAction(actionJson)
            }, 300L)
        }
    }


    override fun onNewIntent(intent: android.content.Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val newAdvId = intent.getStringExtra(EXTRA_ADVENTURE_ID) ?: ""
        if (newAdvId.isNotEmpty()) {
            adventureId = newAdvId
            val actionJson = """{"type":"launch_adventure","adventure_id":"$adventureId"}"""
            Log.d(TAG, "onNewIntent → dispatching launch_adventure: $actionJson")
            GodotBridgePlugin.instance?.receiveFlutterAction(actionJson)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // Return back to Flutter
        finish()
    }
}
