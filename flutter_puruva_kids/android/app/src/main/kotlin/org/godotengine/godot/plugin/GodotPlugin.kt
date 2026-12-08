package org.godotengine.godot.plugin

import android.app.Activity
import org.godotengine.godot.Godot

open class GodotPlugin(val godot: Godot) {
    open val activity: Activity? = null
    open fun getPluginName(): String = ""
    open fun getPluginGDScriptClasses(): Set<String> = emptySet()
    open fun getPluginSignals(): Set<SignalInfo> = emptySet()
    open fun emitSignal(signalName: String, vararg params: Any?) {}
    open fun onGodotSetupCompleted() {}
    open fun onGodotMainLoopStarted() {}
    open fun onGodotForceQuit() {}
}

data class SignalInfo(val name: String, val paramType: Class<*>)

@Target(AnnotationTarget.FUNCTION)
@Retention(AnnotationRetention.RUNTIME)
annotation class UsedByGodot

object GodotPluginRegistry {
    private val registry = mutableMapOf<String, GodotPlugin>()
    fun getPluginRegistry(): GodotPluginRegistry = this
    fun getPlugin(name: String): GodotPlugin? = registry[name]
    fun registerPlugin(plugin: GodotPlugin) {
        registry[plugin.getPluginName()] = plugin
    }
}
