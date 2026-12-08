package hello24.app

import android.os.Bundle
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

    override fun onCreate(savedInstanceState: Bundle?) {
        adventureId = intent.getStringExtra(EXTRA_ADVENTURE_ID) ?: ""
        Log.d(TAG, "Starting GodotAdventureActivity for: $adventureId")
        super.onCreate(savedInstanceState)
    }

    override fun getCommandLine(): List<String> {
        // Tell Godot 4.3 Android runtime to boot from bundled main.pck using OpenGL ES 3 (prevents Vulkan blank screen)
        return listOf("--main-pack", "assets://main.pck", "--rendering-driver", "opengl3")
    }

    override fun onGodotSetupCompleted() {
        super.onGodotSetupCompleted()
        Log.d(TAG, "Godot setup completed ✓ — launching adventure: $adventureId")
        if (adventureId.isNotEmpty()) {
            val actionJson = """{"type":"launch_adventure","adventure_id":"$adventureId"}"""
            GodotBridgePlugin.instance?.receiveFlutterAction(actionJson)
        }
    }

    override fun onGodotMainLoopStarted() {
        super.onGodotMainLoopStarted()
        Log.d(TAG, "Godot main loop started ✓")
    }


    @Deprecated("Deprecated in Java")
    override fun onBackPressed() {
        // Return back to Flutter
        finish()
    }
}
