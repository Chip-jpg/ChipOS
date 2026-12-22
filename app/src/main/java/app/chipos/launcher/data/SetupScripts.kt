package app.chipos.launcher.data

import android.os.Build

/** The PC scripts named in the setup hints. They differ between Fire TV and Android TV. */
object SetupScripts {
    val isFireTv: Boolean = Build.MANUFACTURER.equals("Amazon", ignoreCase = true)

    /** Grants the permission needed to change the animation speed. */
    val animationSpeed: String = if (isFireTv) "grant-permissions.bat" else "android-tv-permissions.bat"

    /** Enables the listener behind the now playing card. */
    val nowPlaying: String = if (isFireTv) "enable-now-playing.bat" else "android-tv-permissions.bat"
}
