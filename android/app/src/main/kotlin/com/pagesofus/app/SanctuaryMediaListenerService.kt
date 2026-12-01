package com.pagesofus.app

import android.app.Notification
import android.content.ComponentName
import android.content.Context
import android.media.MediaMetadata
import android.media.session.MediaController
import android.media.session.MediaSessionManager
import android.media.session.PlaybackState
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/**
 * Optional NotificationListenerService to read genuine currently playing
 * external music (Spotify, YouTube Music, Apple Music, etc.) when the user
 * grants Notification Access in Android Settings.
 */
class SanctuaryMediaListenerService : NotificationListenerService() {

    companion object {
        fun isEnabled(context: Context): Boolean {
            return try {
                val flat = android.provider.Settings.Secure.getString(
                    context.contentResolver,
                    "enabled_notification_listeners"
                ) ?: return false
                val cn = ComponentName(context, SanctuaryMediaListenerService::class.java)
                flat.contains(cn.flattenToString()) || flat.contains(cn.flattenToShortString())
            } catch (_: Exception) {
                false
            }
        }

        fun refreshActiveMedia(context: Context) {
            if (!isEnabled(context)) return
            try {
                val msm = context.getSystemService(Context.MEDIA_SESSION_SERVICE) as? MediaSessionManager ?: return
                val cn = ComponentName(context, SanctuaryMediaListenerService::class.java)
                val controllers = msm.getActiveSessions(cn)
                val playing = controllers.firstOrNull {
                    it.playbackState?.state == PlaybackState.STATE_PLAYING
                } ?: controllers.firstOrNull()

                if (playing != null) {
                    val meta = playing.metadata
                    val title = meta?.getString(MediaMetadata.METADATA_KEY_TITLE)?.trim() ?: ""
                    val artist = meta?.getString(MediaMetadata.METADATA_KEY_ARTIST)?.trim() ?: ""
                    val isPlaying = playing.playbackState?.state == PlaybackState.STATE_PLAYING
                    val pkg = playing.packageName ?: ""
                    if (isPlaying && title.isNotEmpty() && pkg != context.packageName) {
                        SanctuaryTelemetryStore.recordExternalMedia(context, title, artist, appLabelForPackage(context, pkg))
                        return
                    }
                }
                SanctuaryTelemetryStore.clearExternalMediaIfStale(context)
            } catch (_: Exception) {}
        }

        private fun appLabelForPackage(context: Context, pkg: String): String {
            return when {
                pkg.contains("spotify") -> "Spotify"
                pkg.contains("youtube.music") -> "YouTube Music"
                pkg.contains("youtube") -> "YouTube"
                pkg.contains("apple.android.music") -> "Apple Music"
                pkg.contains("jio.media") || pkg.contains("jiosaavn") -> "JioSaavn"
                pkg.contains("gaana") -> "Gaana"
                pkg.contains("wynk") -> "Wynk Music"
                else -> try {
                    val ai = context.packageManager.getApplicationInfo(pkg, 0)
                    context.packageManager.getApplicationLabel(ai).toString()
                } catch (_: Exception) {
                    "Music"
                }
            }
        }
    }

    override fun onListenerConnected() {
        super.onListenerConnected()
        refreshActiveMedia(this)
    }

    override fun onNotificationPosted(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName == packageName) return
        val cat = sbn.notification?.category
        val hasMedia = sbn.notification?.extras?.containsKey(Notification.EXTRA_MEDIA_SESSION) == true
        if (cat == Notification.CATEGORY_TRANSPORT || hasMedia) {
            refreshActiveMedia(this)
        }
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification?) {
        if (sbn == null || sbn.packageName == packageName) return
        refreshActiveMedia(this)
    }
}
