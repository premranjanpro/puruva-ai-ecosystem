package hello24.app

import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine

// IMPORTANT: Must extend FlutterFragmentActivity (not FlutterActivity) so that
// GodotAdventureActivity's back-stack works correctly within the same task.
class MainActivity : FlutterFragmentActivity() {

    private lateinit var godotHostPlugin: GodotHostPlugin

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        // Register Godot host plugin (MethodChannel + EventChannel bridge)
        godotHostPlugin = GodotHostPlugin(this)
        godotHostPlugin.register(flutterEngine)
    }
}
