package hello24.app

import android.util.Log
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot

/**
 * GodotBridgePlugin — Godot 4 Android Plugin that bridges GDScript ↔ Kotlin.
 *
 * Registered automatically by Godot's plugin discovery when placed in
 * android/plugins/ and declared in the Godot export template.
 *
 * GDScript (AIBridge.gd) calls:
 *   AndroidJNISingleton.get("GodotBridgePlugin").receiveFlutterAction(json)
 *   AndroidJNISingleton.get("GodotBridgePlugin").sendEventToFlutter(json)
 *
 * Kotlin (GodotHostPlugin) calls:
 *   plugin.call("receiveFlutterAction", actionJson)
 *   → routes to Godot's AIBridge.gd via signal
 */
class GodotBridgePlugin(godot: Godot) : GodotPlugin(godot) {

    companion object {
        private const val TAG = "GodotBridgePlugin"
        private const val MAX_PENDING_EVENTS = 64
        private const val MAX_PENDING_ACTIONS = 32
        // Singleton reference so GodotHostPlugin can call us
        @Volatile var instance: GodotBridgePlugin? = null
            private set
        // Stored early by GodotHostPlugin (before Godot is ready) so we can
        // wire hostPlugin the moment onGodotSetupCompleted fires.
        @Volatile var pendingHostPlugin: GodotHostPlugin? = null
    }

    // Reference back to GodotHostPlugin to push events → Flutter EventChannel
    var hostPlugin: GodotHostPlugin? = null
    @Volatile private var isMainLoopStarted = false
    private val pendingEvents = ArrayDeque<String>()
    private val pendingActions = ArrayDeque<String>()

    override fun getPluginName(): String = "GodotBridgePlugin"

    override fun getPluginSignals(): Set<org.godotengine.godot.plugin.SignalInfo> = setOf(
        // Signal emitted toward GDScript when Flutter sends an action
        org.godotengine.godot.plugin.SignalInfo("flutter_action_received", String::class.java)
    )

    override fun onGodotSetupCompleted() {
        super.onGodotSetupCompleted()
        instance = this
        // Wire the pending host immediately — fixes the race condition where
        // EventChannel onListen fires before Godot finishes initialising.
        if (pendingHostPlugin != null) {
            attachHostPlugin(pendingHostPlugin!!)
            Log.d(TAG, "GodotBridgePlugin ready — hostPlugin wired from pending ✓")
        } else {
            Log.d(TAG, "GodotBridgePlugin ready — no pending hostPlugin yet")
        }
    }

    fun attachHostPlugin(host: GodotHostPlugin) {
        hostPlugin = host
        flushPendingEvents()
    }

    override fun onGodotMainLoopStarted() {
        super.onGodotMainLoopStarted()
        isMainLoopStarted = true
        flushPendingActions()
        Log.d(TAG, "Godot main loop started")
    }

    override fun onMainDestroy() {
        isMainLoopStarted = false
        instance = null
        super.onMainDestroy()
    }

    // ── Called by Kotlin (GodotHostPlugin) → forwards action to GDScript ──────

    /**
     * Receives a JSON action string from Flutter and emits it toward AIBridge.gd.
     * GDScript connects to the "flutter_action_received" signal.
     *
     *   # In AIBridge.gd _ready():
     *   AndroidJNISingleton.get("GodotBridgePlugin")\
     *     .connect("flutter_action_received", _on_flutter_action)
     */
    fun receiveFlutterAction(actionJson: String) {
        if (!isMainLoopStarted) {
            synchronized(pendingActions) {
                if (pendingActions.size >= MAX_PENDING_ACTIONS) pendingActions.removeFirst()
                pendingActions.addLast(actionJson)
            }
            Log.d(TAG, "⏳ Queued action until Godot main loop starts")
            return
        }
        Log.d(TAG, "→ Godot: $actionJson")
        emitSignal("flutter_action_received", actionJson)
    }

    private fun flushPendingActions() {
        val toFlush: List<String>
        synchronized(pendingActions) {
            if (pendingActions.isEmpty()) return
            toFlush = pendingActions.toList()
            pendingActions.clear()
        }
        toFlush.forEach { emitSignal("flutter_action_received", it) }
    }

    @Volatile
    private var lastWorldStateJson: String = "{\"status\":\"idle\",\"world\":\"none\"}"

    /**
     * Gets the latest world state JSON string pushed by Godot's GameState / AIBridge.gd.
     * Called by GodotHostPlugin.getWorldStateFromGodot().
     */
    fun getWorldState(): String = lastWorldStateJson

    /**
     * Called from GDScript to keep Android's world-state snapshot up to date.
     */
    @UsedByGodot
    fun updateWorldState(stateJson: String) {
        lastWorldStateJson = stateJson
    }

    // ── Called by GDScript (AIBridge.gd) → pushes event to Flutter ───────────

    /**
     * GDScript calls this to push a game event JSON string to Flutter.
     *
     *   # In AIBridge.gd:
     *   func send_event_to_flutter(data: Dictionary) -> void:
     *       var json_str := JSON.stringify(data)
     *       AndroidJNISingleton.get("GodotBridgePlugin").sendEventToFlutter(json_str)
     *
     * @UsedByGodot marks it as callable from GDScript via AndroidJNISingleton.
     */
    @UsedByGodot
    fun sendEventToFlutter(jsonStr: String) {
        Log.d(TAG, "← Flutter: $jsonStr")
        val host = hostPlugin
        if (host == null) {
            synchronized(pendingEvents) {
                if (pendingEvents.size >= MAX_PENDING_EVENTS) pendingEvents.removeFirst()
                pendingEvents.addLast(jsonStr)
            }
            Log.d(TAG, "⏳ Queued Godot event until hostPlugin attaches")
            return
        }
        // Route to GodotHostPlugin → Flutter EventChannel
        activity?.runOnUiThread {
            host.sendEventToFlutter(jsonStr)
        }
    }

    @UsedByGodot
    fun sendAckToFlutter(correlationId: String, status: String = "ok") {
        val ackJson = """{"type":"action_ack","correlation_id":"$correlationId","status":"$status"}"""
        sendEventToFlutter(ackJson)
    }

    private fun flushPendingEvents() {
        val host = hostPlugin ?: return
        val toFlush: List<String>
        synchronized(pendingEvents) {
            if (pendingEvents.isEmpty()) return
            toFlush = pendingEvents.toList()
            pendingEvents.clear()
        }
        activity?.runOnUiThread {
            toFlush.forEach { host.sendEventToFlutter(it) }
        }
    }
}
