pragma Singleton
import QtQuick
import Quickshell.Io

// Watches fprintd's system-bus verification signals so the overlay can react
// to PAM asking for a fingerprint (polkit, sudo, ...).
Item {
    id: root

    // hyprlock renders its own fingerprint glyph, so its requests must not
    // leak a tray popup once the lock screen goes away.
    readonly property bool active: root.state !== "idle" && !root.suppressed
    property string state: "idle" // idle | waiting | scanning | success | fail
    property bool suppressed: false

    property bool _inStatus: false
    property bool _checkingOwner: false

    Process {
        id: hyprlockCheck
        // pidof ignores zombie entries, unlike pgrep.
        command: ["pidof", "hyprlock"]
        stdout: StdioCollector {}
        onExited: function(exitCode) {
            if (root._checkingOwner)
                root._finishBegin(exitCode === 0);
        }
    }

    Process {
        id: dbusMonitor
        // stdbuf keeps dbus-monitor line-buffered when stdout is a pipe.
        command: [
            "stdbuf", "-oL",
            "dbus-monitor",
            "--system",
            "type='signal',interface='net.reactivated.Fprint.Device'",
        ]
        running: true

        stdout: SplitParser {
            onRead: function(line) {
                Fingerprint.consumeLine(line);
            }
        }
        stderr: StdioCollector {}

        onExited: restartTimer.start()
    }

    Timer {
        id: restartTimer
        interval: 2000
        onTriggered: dbusMonitor.running = true
    }

    // Safety net: fprintd's own timeout is 30s, don't leave the icon hanging.
    Timer {
        id: watchdog
        interval: 35000
        onTriggered: root.clear()
    }

    // Keep a short success/failure state visible before hiding.
    Timer {
        id: hideTimer
        interval: 1800
        onTriggered: root.clear()
    }

    function clear() {
        root.state = "idle";
        root.suppressed = false;
        root._checkingOwner = false;
        hyprlockCheck.running = false;
        watchdog.stop();
        hideTimer.stop();
    }

    function begin() {
        if (root.state !== "idle" || root._checkingOwner)
            return;

        root._checkingOwner = true;
        hyprlockCheck.running = true;
    }

    function _finishBegin(fromHyprlock) {
        root._checkingOwner = false;
        root.suppressed = fromHyprlock;

        if (root.state === "idle")
            root.state = "waiting";

        watchdog.restart();
        if (root.state !== "success" && root.state !== "fail")
            hideTimer.stop();
    }

    function status(value) {
        if (value === "verify-match") {
            root.state = "success";
            finish();
            return;
        }

        if (value === "verify-finger-present") {
            root.state = "scanning";
            return;
        }

        root.state = "fail";
    }

    function finish() {
        watchdog.stop();
        hideTimer.restart();
    }

    function consumeLine(line) {
        if (line.indexOf("signal ") === 0)
            root._inStatus = false;

        if (line.indexOf("member=VerifyFingerSelected") >= 0 || line.indexOf("member=VerifyStart") >= 0) {
            root.begin();
        } else if (line.indexOf("member=VerifyStatus") >= 0) {
            // Some PAM flows go straight to a status without a finger-selected cue.
            if (root.state === "idle")
                root.begin();
            root._inStatus = true;
        } else if (root._inStatus) {
            var match = line.match(/string \"(verify-[^\"]+)\"/);
            if (match)
                root.status(match[1]);
            else if (line.indexOf("boolean true") >= 0)
                root.finish(); // fprintd reports done=true for the final status
        }
    }
}
