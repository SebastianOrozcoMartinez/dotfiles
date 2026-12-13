pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root

    // ── Public state ───────────────────────────────────────────
    property bool active: false
    property bool scanning: false
    property bool applying: false
    property string error: ""

    property string currentFolder: ""
    property var items: []
    property int currentIndex: 0

    // Image path -> { ready: true, path: "..." }
    property var thumbState: ({})
    readonly property string cacheDir: Quickshell.env("HOME") + "/.cache/quickshell/wallthumbs"

    readonly property string rootPath: Quickshell.env("HOME") + "/Pictures/Wallpapers"
    readonly property string rootName: {
        var p = rootPath;
        while (p.length > 1 && p.endsWith("/"))
            p = p.substring(0, p.length - 1);
        return basename(p);
    }

    readonly property string displayPath: {
        if (!currentFolder || currentFolder === rootPath)
            return rootName;
        var rel = currentFolder.substring(rootPath.length + 1);
        return rootName + "  /  " + rel.split("/").join("  /  ");
    }

    readonly property string statusText: {
        if (applying) return "Applying…";
        if (scanning) return "Scanning…";
        if (error !== "") return error;
        return "";
    }

    // ── Private state ──────────────────────────────────────────
    property var folders: ({})
    property int scanEpoch: 0

    property var thumbQueue: []
    property var thumbRequested: ({})
    property string thumbCurrent: ""
    property string thumbCurrentOut: ""

    // ── Open / close ───────────────────────────────────────────
    function open() {
        if (root.active || root.applying)
            return;
        root.active = true;
        root.refresh();
    }

    function close() {
        if (!root.active)
            return;
        root.active = false;
    }

    function toggle() {
        if (root.active)
            root.close();
        else
            root.open();
    }

    function refresh() {
        root.error = "";
        root.applying = false;
        root.scanning = true;
        root.items = [];
        root.currentIndex = 0;
        root.thumbQueue = [];
        root.thumbRequested = {};
        root.scanEpoch++;

        if (scanProc.running)
            scanProc.running = false;
        scanProc.running = true;
    }

    // ── Navigation ─────────────────────────────────────────────
    function setIndex(i) {
        if (root.items.length === 0) {
            root.currentIndex = 0;
            return;
        }
        root.currentIndex = Math.max(0, Math.min(root.items.length - 1, i));
    }

    function step(delta) {
        if (root.applying)
            return;
        root.setIndex(root.currentIndex + delta);
    }

    function activateCurrent() {
        if (root.items.length > 0)
            root.activate(root.items[root.currentIndex]);
    }

    function activate(item) {
        if (!item || root.applying)
            return;
        if (item.type === "parent")
            root.goUp();
        else if (item.type === "folder")
            root.enter(item.path);
        else if (item.type === "image")
            root.applyImage(item.path);
    }

    function enter(path) {
        if (!root.folders[path])
            return;
        root.currentFolder = path;
        root.rebuildItems();
        root.currentIndex = 0;
    }

    function goUp() {
        if (root.currentFolder === root.rootPath)
            return;

        var previous = root.currentFolder;
        var parent = root.folders[previous] ? root.folders[previous].parent : dirname(previous);
        if (!root.folders[parent])
            return;

        root.currentFolder = parent;
        root.rebuildItems();

        var idx = 0;
        for (var i = 0; i < root.items.length; i++) {
            if (root.items[i].type === "folder" && root.items[i].path === previous) {
                idx = i;
                break;
            }
        }
        root.currentIndex = idx;
    }

    // ── Apply wallpaper ────────────────────────────────────────
    function applyImage(path) {
        if (!path || root.applying)
            return;
        root.error = "";
        root.applying = true;
        applyProc.command = [
            "bash", "-c",
            "wal -i \"$0\" && \"$HOME/.config/wal/hooks/postrun.sh\" \"$0\"",
            path
        ];
        applyProc.running = true;
    }

    Timer {
        id: applyCloseTimer
        interval: 180
        repeat: false
        onTriggered: root.close()
    }

    // ── Scan ───────────────────────────────────────────────────
    Process {
        id: scanProc
        command: ["find", root.rootPath, "-printf", "%y\t%p\n"]
        running: false

        stdout: StdioCollector {
            id: scanOut
            waitForEnd: true
            onStreamFinished: root.parseScan(scanOut.text)
        }

        onExited: root.scanning = false
    }

    function parseScan(text) {
        var found = {};
        var epoch = root.scanEpoch;

        function ensure(path) {
            if (found[path])
                return found[path];
            var f = {
                path: path,
                name: basename(path),
                parent: "",
                children: [],
                images: [],
                count: 0,
                cover: ""
            };
            found[path] = f;
            return f;
        }

        ensure(root.rootPath);

        var lines = text.split("\n");
        for (var i = 0; i < lines.length; i++) {
            var line = lines[i];
            if (line === "")
                continue;
            var tab = line.indexOf("\t");
            if (tab < 0)
                continue;

            var kind = line.substring(0, tab);
            var path = line.substring(tab + 1);
            if (path === "")
                continue;

            if (kind === "d") {
                ensure(path);
            } else if (kind === "f" && isImage(path)) {
                var dir = dirname(path);
                ensure(dir).images.push({ path: path, name: basename(path) });
            }
        }

        // Link directories to their parents
        for (var key in found) {
            var folder = found[key];
            if (key === root.rootPath)
                continue;
            var parent = ensure(folder.parent || dirname(key));
            folder.parent = parent.path;
            parent.children.push(folder);
        }

        // Sort everything by name
        for (var key2 in found) {
            var f2 = found[key2];
            f2.children.sort(byName);
            f2.images.sort(byName);
        }

        computeStats(found[root.rootPath]);

        // Ignore results from an older scan that finished late
        if (epoch !== root.scanEpoch)
            return;

        root.folders = found;
        root.currentFolder = root.rootPath;
        root.rebuildItems();
        root.currentIndex = 0;
        root.scanning = false;
    }

    function computeStats(folder) {
        var count = folder.images.length;
        var cover = folder.images.length > 0 ? folder.images[0].path : "";

        for (var i = 0; i < folder.children.length; i++) {
            var child = folder.children[i];
            computeStats(child);
            count += child.count;
            if (cover === "" && child.cover !== "")
                cover = child.cover;
        }

        folder.count = count;
        folder.cover = cover;
    }

    function rebuildItems() {
        var folder = root.folders[root.currentFolder];
        if (!folder)
            return;

        var out = [];

        if (root.currentFolder !== root.rootPath) {
            out.push({
                type: "parent",
                name: "..",
                path: folder.parent
            });
        }

        for (var i = 0; i < folder.children.length; i++) {
            var child = folder.children[i];
            out.push({
                type: "folder",
                name: child.name,
                path: child.path,
                cover: child.cover,
                count: child.count
            });
        }

        for (var j = 0; j < folder.images.length; j++) {
            var image = folder.images[j];
            out.push({
                type: "image",
                name: image.name,
                path: image.path
            });
        }

        root.items = out;

        if (root.currentIndex >= out.length)
            root.currentIndex = Math.max(0, out.length - 1);
    }

    // ── Thumbnails ─────────────────────────────────────────────
    function requestThumb(imagePath) {
        if (!imagePath)
            return;
        var state = root.thumbState[imagePath];
        if (state && state.ready)
            return;
        if (root.thumbRequested[imagePath])
            return;

        root.thumbRequested[imagePath] = true;
        root.thumbQueue.push(imagePath);
        pumpThumbs();
    }

    function pumpThumbs() {
        if (thumbProc.running || root.thumbQueue.length === 0)
            return;

        var image = root.thumbQueue.shift();
        var out = root.thumbPathFor(image);
        root.thumbCurrent = image;
        root.thumbCurrentOut = out;
        thumbProc.command = thumbCommand(image, out);
        thumbProc.running = true;
    }

    function thumbCommand(image, out) {
        var input = image;
        if (image.toLowerCase().endsWith(".gif"))
            input = image + "[0]";

        var script = 'out="$1"; mkdir -p "$(dirname "$out")"; '
            + '[ -f "$out" ] || magick "$0" -resize "320x224^" -gravity center '
            + '-extent 320x224 \\( +clone -fill black -colorize 100% -fill white '
            + '-draw "roundrectangle 0,0 319,223 18,18" -threshold 50% \\) '
            + '-alpha off -compose CopyOpacity -composite PNG32:"$out"';

        return ["bash", "-c", script, input, out];
    }

    Process {
        id: thumbProc
        running: false

        onExited: function (exitCode) {
            var image = root.thumbCurrent;

            if (exitCode === 0) {
                var next = {};
                for (var key in root.thumbState)
                    next[key] = root.thumbState[key];
                next[image] = { ready: true, path: root.thumbCurrentOut };
                root.thumbState = next;
            } else {
                // Allow a later retry if ImageMagick failed
                delete root.thumbRequested[image];
            }

            root.thumbCurrent = "";
            root.thumbCurrentOut = "";
            root.pumpThumbs();
        }
    }

    function thumbPathFor(imagePath) {
        var rel = imagePath;
        if (rel.indexOf(root.rootPath + "/") === 0)
            rel = rel.substring(root.rootPath.length + 1);

        var safe = rel.replace(/[^A-Za-z0-9._-]/g, "_");
        if (safe.length > 120)
            safe = safe.substring(safe.length - 120);

        return root.cacheDir + "/" + hashString(rel) + "_" + safe + ".png";
    }

    // ── Apply process ──────────────────────────────────────────
    Process {
        id: applyProc
        running: false

        onExited: function (exitCode) {
            root.applying = false;
            if (exitCode === 0) {
                applyCloseTimer.restart();
            } else {
                root.error = "Could not apply wallpaper";
            }
        }
    }

    // ── Helpers ────────────────────────────────────────────────
    function isImage(path) {
        var lower = path.toLowerCase();
        return lower.endsWith(".jpg")
            || lower.endsWith(".jpeg")
            || lower.endsWith(".png")
            || lower.endsWith(".webp")
            || lower.endsWith(".bmp")
            || lower.endsWith(".gif");
    }

    function basename(path) {
        var i = path.lastIndexOf("/");
        return i < 0 ? path : path.substring(i + 1);
    }

    function dirname(path) {
        var i = path.lastIndexOf("/");
        return i <= 0 ? "/" : path.substring(0, i);
    }

    function byName(a, b) {
        var x = a.name.toLowerCase();
        var y = b.name.toLowerCase();
        return x < y ? -1 : (x > y ? 1 : 0);
    }

    function hashString(s) {
        var h = 5381;
        for (var i = 0; i < s.length; i++)
            h = ((h * 33) ^ s.charCodeAt(i)) >>> 0;
        return h.toString(16);
    }

    // ── IPC ────────────────────────────────────────────────────
    IpcHandler {
        target: "wallpaper"

        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
    }
}
