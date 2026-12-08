package hello24.app

import android.content.Intent
import android.util.Log
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

private const val TAG = "GodotHostPlugin"
private const val METHOD_CHANNEL = "puruva/godot_bridge"
private const val EVENT_CHANNEL  = "puruva/godot_events"

/**
 * GodotHostPlugin — Flutter plugin bridge for Godot 4.3 Adventure World.
 *
 * Architecture (Activity-based, not PlatformView):
 *   Flutter PLAY button
 *     → MethodChannel 'launch_adventure'
 *       → GodotHostPlugin.launchAdventure()
 *         → startActivity(GodotAdventureActivity)   ← full-screen Godot
 *           → GodotAdventureActivity implements GodotHost
 *             → GodotFragment starts Godot engine
 *               → onGodotSetupCompleted → sends launch_adventure to GDScript
 *                 → AIBridge.gd loads scene → sends world_loaded
 *                   → GodotBridgePlugin.sendEventToFlutter()
 *                     → EventChannel → Flutter
 *   Back button → GodotAdventureActivity.finish() → Flutter resumes
 *
 * WHY not PlatformView:
 *   GodotFragment.view is always null unless the host Activity implements GodotHost.
 *   FlutterFragmentActivity cannot implement GodotHost. A dedicated Activity solves this.
 */
class GodotHostPlugin(
    private val activity: FlutterFragmentActivity
) {
    // EventChannel sink — used to push Godot events to Flutter
    private var godotEventSink: EventChannel.EventSink? = null

    fun register(flutterEngine: FlutterEngine) {
        // Store reference early — before Godot is ready — so GodotBridgePlugin
        // can wire hostPlugin the moment onGodotSetupCompleted fires.
        GodotBridgePlugin.pendingHostPlugin = this

        // Method channel: Flutter → Godot
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            METHOD_CHANNEL
        ).setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }

        // Event channel: Godot → Flutter
        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVENT_CHANNEL
        ).setStreamHandler(object : EventChannel.StreamHandler {
            override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                godotEventSink = events
                // Always update pendingHostPlugin so late-initialising Godot can wire up
                GodotBridgePlugin.pendingHostPlugin = this@GodotHostPlugin
                // If Godot already initialised (e.g. after hot-restart), wire immediately
                GodotBridgePlugin.instance?.hostPlugin = this@GodotHostPlugin
                val wired = GodotBridgePlugin.instance != null
                Log.d(TAG, "Godot event stream listening; immediately wired=$wired (pending stored ✓)")
            }
            override fun onCancel(arguments: Any?) {
                godotEventSink = null
                GodotBridgePlugin.instance?.hostPlugin = null
            }
        })

        Log.d(TAG, "GodotHostPlugin registered — using Activity-based Godot launch ✓")
    }

    /** Called by GodotBridgePlugin (Godot → Kotlin) to push an event to Flutter. */
    fun sendEventToFlutter(jsonStr: String) {
        activity.runOnUiThread {
            godotEventSink?.success(jsonStr)
        }
    }

    // ── MethodChannel handler ─────────────────────────────────────────────────

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "launch_adventure" -> {
                val adventureId = call.argument<String>("adventure_id") ?: "jungle_mystery_01"
                launchAdventure(adventureId, result)
            }
            "send_action" -> {
                val actionJson = call.argument<String>("action") ?: "{}"
                sendActionToGodot(actionJson)
                result.success(null)
            }
            "close_adventure" -> {
                sendActionToGodot("""{"type":"close_adventure"}""")
                result.success(null)
            }
            "get_world_state" -> {
                result.success(GodotBridgePlugin.instance?.getWorldState() ?: "{}")
            }
            "is_godot_running" -> {
                result.success(GodotBridgePlugin.instance != null)
            }
            else -> result.notImplemented()
        }
    }

    // ── Launch Godot as a full-screen Activity ────────────────────────────────

    /**
     * Launches GodotAdventureActivity full-screen with the given adventure ID.
     * GodotAdventureActivity implements GodotHost and properly embeds GodotFragment.
     */
    private fun launchAdventure(adventureId: String, result: MethodChannel.Result) {
        try {
            val intent = Intent(activity, GodotAdventureActivity::class.java).apply {
                putExtra(GodotAdventureActivity.EXTRA_ADVENTURE_ID, adventureId)
                // Keep Flutter task alive in the back-stack
                addFlags(Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            activity.startActivity(intent)
            Log.d(TAG, "GodotAdventureActivity launched for: $adventureId ✓")
            result.success(true)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to launch GodotAdventureActivity: ${e.message}")
            result.error("LAUNCH_FAILED", e.message, null)
        }
    }

    // ── Send action to running Godot instance ─────────────────────────────────

    private fun sendActionToGodot(actionJson: String) {
        try {
            GodotBridgePlugin.instance?.receiveFlutterAction(actionJson)
            Log.d(TAG, "Action sent to Godot: $actionJson")
        } catch (e: Exception) {
            Log.e(TAG, "Failed to send action to Godot: ${e.message}")
        }
    }
}
