package com.evolith.vpn

import android.content.Context
import android.os.Build
import java.io.File
import java.io.PrintWriter
import java.io.StringWriter
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/**
 * Records why a process died: an uncaught exception, and one line before each
 * startup step so even a native crash says where it stopped. Files go to the
 * app's private `crashes` folder, which "Share logs" in the Logs page can
 * reach, so a crash can be reported without a computer.
 *
 * The native Engine and Flutter drawing crash inside their own threads, which
 * Java cannot catch; the breadcrumbs are what remains of those.
 */
object CrashLogger {
  private const val DIRECTORY = "crashes"
  private const val MAXIMUM_BYTES = 256 * 1024

  @Volatile private var directory: File? = null
  private val clock = SimpleDateFormat("yyyy-MM-dd'T'HH:mm:ss.SSS", Locale.US)

  fun install(context: Context, process: String) {
    val folder = File(context.filesDir, DIRECTORY)
    directory = folder
    note(
      "$process: start abi=${Build.SUPPORTED_ABIS.firstOrNull()} " +
        "sdk=${Build.VERSION.SDK_INT} device=${Build.MANUFACTURER} " +
        "${Build.MODEL}",
    )
    val previous = Thread.getDefaultUncaughtExceptionHandler()
    Thread.setDefaultUncaughtExceptionHandler { thread, error ->
      writeCrash(process, thread, error)
      previous?.uncaughtException(thread, error)
    }
  }

  /** Adds [line] to the startup trail; a crash report ends it. */
  fun note(line: String) {
    append("startup.log", "${clock.format(Date())}  $line")
  }

  private fun writeCrash(process: String, thread: Thread, error: Throwable) {
    val trace = StringWriter().also { writer ->
      PrintWriter(writer).use { error.printStackTrace(it) }
    }.toString()
    append(
      "crash.log",
      buildString {
        append(clock.format(Date()))
        append("  ")
        append(process)
        append("  thread=")
        append(thread.name)
        append('\n')
        append(trace)
        append('\n')
      },
    )
  }

  private fun append(name: String, text: String) {
    val folder = directory ?: return
    try {
      if (!folder.exists() && !folder.mkdirs()) return
      val file = File(folder, name)
      if (file.exists() && file.length() > MAXIMUM_BYTES) file.delete()
      file.appendText(text + "\n")
    } catch (_: Exception) {
      // The log is a diagnostic; never let it fail the app it explains.
    }
  }
}
