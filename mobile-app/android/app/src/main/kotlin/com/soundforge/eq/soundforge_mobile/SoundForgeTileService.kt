// SoundForge EQ — Copyright (c) 2026 Tausifonly001 — All Rights Reserved.
package com.soundforge.eq.soundforge_mobile

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import androidx.annotation.RequiresApi

@RequiresApi(Build.VERSION_CODES.N)
class SoundForgeTileService : TileService() {

    companion object {
        fun requestUpdate(context: Context) {
            try {
                requestListeningState(
                    context.applicationContext,
                    ComponentName(context.applicationContext, SoundForgeTileService::class.java)
                )
            } catch (_: Throwable) {
            }
        }
    }

    override fun onStartListening() {
        super.onStartListening()
        DspEngineState.restoreFromPrefsIfCold(applicationContext)
        updateTileState()
    }

    override fun onClick() {
        super.onClick()
        DspEngineState.restoreFromPrefsIfCold(applicationContext)

        if (!DspEngineState.serviceRunning) {
            DspEngineState.bypassed = false
            val intent = Intent(applicationContext, SoundForgeService::class.java)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        } else {
            val intent = Intent(applicationContext, SoundForgeService::class.java).apply {
                action = SoundForgeService.ACTION_TOGGLE_BYPASS
            }
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                startForegroundService(intent)
            } else {
                startService(intent)
            }
        }
        updateTileState()
    }

    private fun updateTileState() {
        val tile = qsTile ?: return
        val running = DspEngineState.serviceRunning
        val bypassed = DspEngineState.bypassed
        tile.label = "SoundForge EQ"
        tile.state = when {
            running && !bypassed -> Tile.STATE_ACTIVE
            else -> Tile.STATE_INACTIVE
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = when {
                running && DspEngineState.dspDetachedForGaming -> "Gaming • Direct"
                running && DspEngineState.gamingModeActive -> "Gaming • Low-Lat"
                running && !bypassed -> DspEngineState.activePresetName
                running && bypassed -> "Bypassed"
                else -> "Tap to Start"
            }
        }
        tile.updateTile()
    }
}
