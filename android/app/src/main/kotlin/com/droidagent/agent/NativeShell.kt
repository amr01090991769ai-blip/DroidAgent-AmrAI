package com.droidagent.agent

import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader
import java.util.concurrent.TimeUnit

/**
 * Built-in shell engine — the beating heart of DroidAgent's terminal channel.
 * Built by the Omar AI team.
 *
 * Instead of depending on an EXTERNAL Termux app (which needs manual
 * `allow-external-apps=true` setup and returns NO output to the agent), this
 * runs real system commands INSIDE the app process via [ProcessBuilder] and
 * captures the ACTUAL stdout / stderr / exit-code. That makes the terminal
 * channel:
 *   - zero-setup (works the instant the APK is installed)
 *   - accurate (the agent reads the genuine command output)
 *   - fast & token-cheap (no screen reading needed)
 *
 * A rich set of toolbox commands (getprop, dumpsys, am, pm, settings, input,
 * date, cat, ls, echo, svc ...) is available to any unrooted app on Android,
 * which is enough for the agent to inspect and drive most of the device.
 */
object NativeShell {

    /** Result of a shell run. */
    data class ShellResult(
        val stdout: String,
        val stderr: String,
        val exitCode: Int,
        val timedOut: Boolean
    ) {
        /** Compact, agent-friendly text combining everything it needs. */
        fun toAgentText(): String {
            val sb = StringBuilder()
            sb.append("exit_code=").append(exitCode)
            if (timedOut) sb.append(" (انتهت المهلة)")
            sb.append('\n')
            if (stdout.isNotBlank()) {
                sb.append("stdout:\n").append(stdout.trim().take(4000))
            }
            if (stderr.isNotBlank()) {
                if (stdout.isNotBlank()) sb.append('\n')
                sb.append("stderr:\n").append(stderr.trim().take(2000))
            }
            if (stdout.isBlank() && stderr.isBlank()) {
                sb.append(if (exitCode == 0) "(نُفّذ بنجاح بدون مخرجات)" else "(فشل بدون مخرجات)")
            }
            return sb.toString()
        }
    }

    /**
     * Runs [command] through `sh -c`, capturing everything. [timeoutSec]
     * guards against hanging commands. [workdir] defaults to the app's files
     * dir which is always writable.
     */
    fun run(
        command: String,
        timeoutSec: Long = 20,
        workdir: File? = null
    ): ShellResult {
        return try {
            val pb = ProcessBuilder("sh", "-c", command)
            if (workdir != null && workdir.exists()) pb.directory(workdir)
            pb.redirectErrorStream(false)
            // Make common toolbox utilities resolvable.
            val env = pb.environment()
            val extraPath = "/system/bin:/system/xbin:/vendor/bin"
            env["PATH"] = (env["PATH"]?.let { "$it:$extraPath" } ?: extraPath)

            val process = pb.start()

            val outReader = Thread {
                // read handled below via joined streams
            }
            outReader.name = "shell-out"

            val stdout = StringBuilder()
            val stderr = StringBuilder()

            val tOut = Thread {
                BufferedReader(InputStreamReader(process.inputStream)).use { r ->
                    var line: String?
                    while (r.readLine().also { line = it } != null) {
                        stdout.append(line).append('\n')
                    }
                }
            }
            val tErr = Thread {
                BufferedReader(InputStreamReader(process.errorStream)).use { r ->
                    var line: String?
                    while (r.readLine().also { line = it } != null) {
                        stderr.append(line).append('\n')
                    }
                }
            }
            tOut.start(); tErr.start()

            val finished = process.waitFor(timeoutSec, TimeUnit.SECONDS)
            if (!finished) {
                process.destroyForcibly()
                tOut.join(500); tErr.join(500)
                return ShellResult(
                    stdout.toString(), stderr.toString(), -1, true
                )
            }
            tOut.join(1000); tErr.join(1000)
            ShellResult(
                stdout.toString(),
                stderr.toString(),
                process.exitValue(),
                false
            )
        } catch (e: Exception) {
            ShellResult("", "خطأ في تشغيل الأمر: ${e.message}", -1, false)
        }
    }
}
