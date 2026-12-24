package zip.iambaney.bigblackclock

import android.app.Notification
import android.app.NotificationManager
import android.content.ComponentName
import android.content.Context
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.drawable.Icon
import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification
import java.io.ByteArrayOutputStream

/**
 * Mirrors the status bar's notification icons for the clock. Android binds it
 * only after the user gives notification access, and even then it stays bound
 * only while the clock is on screen with the icons turned on: ClockBridge asks
 * for it with [requestRebind] and lets it go with [requestUnbind]. Of each
 * notification it reads only the app and the small icon.
 */
class NotificationListener : NotificationListenerService() {
    override fun onListenerConnected() {
        // Android binds every listener with access at boot, clock or not.
        if (onChange == null) return requestUnbind()
        connected = this
        onChange?.invoke()
    }

    override fun onListenerDisconnected() {
        if (connected === this) connected = null
        // Let go just as the clock came back: bind again.
        if (onChange != null) requestRebind(component(this))
    }

    override fun onNotificationPosted(sbn: StatusBarNotification, rankingMap: RankingMap) {
        onChange?.invoke()
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification, rankingMap: RankingMap) {
        onChange?.invoke()
    }

    override fun onNotificationRankingUpdate(rankingMap: RankingMap) {
        onChange?.invoke()
    }

    /**
     * The icons of the notifications that alerted (made a sound or popped up),
     * one per app, newest first, at most [MAX_ICONS], as [size]-pixel PNGs.
     * Silent and minimized notifications stay off the status bar, so they are
     * left out here too, and so are media players, which show as the player in
     * quick settings instead.
     */
    fun icons(size: Int): List<ByteArray> {
        val active = try {
            activeNotifications.orEmpty()
        } catch (e: SecurityException) {
            // Access was taken away, or the listener is being unbound.
            return emptyList()
        }
        val rankings = currentRanking
        val ranking = Ranking()
        val apps = HashSet<String>()
        return active.sortedByDescending { it.postTime }
            .filter {
                it.packageName != packageName &&
                    !it.notification.extras.containsKey(Notification.EXTRA_MEDIA_SESSION) &&
                    rankings.getRanking(it.key, ranking) &&
                    ranking.importance >= NotificationManager.IMPORTANCE_DEFAULT &&
                    apps.add(it.packageName)
            }
            .take(MAX_ICONS)
            .mapNotNull { render(it.notification.smallIcon, size) }
    }

    private fun render(icon: Icon?, size: Int): ByteArray? {
        // Another app's icon loads from its resources, which needs the
        // <queries> entry in AndroidManifest.xml to see that app.
        val drawable = try {
            icon?.loadDrawable(this)
        } catch (e: Exception) {
            null
        } ?: return null
        val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
        drawable.setBounds(0, 0, size, size)
        drawable.draw(Canvas(bitmap))
        return ByteArrayOutputStream().also { bitmap.compress(Bitmap.CompressFormat.PNG, 100, it) }.toByteArray()
    }

    companion object {
        const val MAX_ICONS = 5

        /** The bound listener, if any. Set and read on the main thread. */
        var connected: NotificationListener? = null
            private set

        /** Set by the clock while it shows the icons; null otherwise. */
        var onChange: (() -> Unit)? = null

        fun component(context: Context) = ComponentName(context, NotificationListener::class.java)
    }
}
