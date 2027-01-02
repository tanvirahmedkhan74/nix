// macOS Sequoia Dark Glass Control Center & Visual Wallpaper Picker (Quickshell 0.3+)
// Zero background polling while hidden; toggled via `qs ipc call controlCenter toggle`
// or `qs ipc call wallpaperPicker toggle`.
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import QtQuick
import QtQuick.Layouts

ShellRoot {
    id: root

    // --- Sequoia Dark Glass theme tokens ---
    readonly property color colSurface: "#ea1c1c1e"
    readonly property color colCard: "#14ffffff"
    readonly property color colCardHover: "#24ffffff"
    readonly property color colBorder: "#26ffffff"
    readonly property color colText: "#f2f2f7"
    readonly property color colSubtext: "#98989d"
    readonly property color colBlue: "#0a84ff"
    readonly property color colCyan: "#64d2ff"
    readonly property color colGreen: "#30d158"
    readonly property color colOrange: "#ff9f0a"
    readonly property color colYellow: "#ffd60a"
    readonly property color colRed: "#ff453a"
    readonly property string fontUI: "Inter"
    readonly property string fontMono: "JetBrainsMono Nerd Font"

    // --- Panel visibility state ---
    property bool controlCenterOpen: false
    property bool wallpaperPickerOpen: false

    // --- Live telemetry & toggle state (updated ONLY while controlCenterOpen == true) ---
    property int volumePct: 50
    property bool volumeMuted: false
    property int brightPct: 60
    property bool btOn: false
    property bool dndOn: false
    property bool nightLightOn: false
    property string powerProfile: "balanced"
    property string cpuUsage: "--"
    property string memUsage: "--"
    property string cpuTemp: "--"
    property string nvmeTemp: "--"
    property string batteryInfo: "--"
    property string aiModel: "unloaded"
    property string uptimeText: ""
    property string currentWallpaper: ""
    property string selectedWallpaper: ""
    property string selectedWallpaperName: ""
    property string selectedWallpaperMeta: ""
    property bool desktopPreviewActive: false

    ListModel {
        id: wallpaperModel
    }

    function runCmd(cmd) {
        actionProc.command = ["sh", "-c", cmd];
        actionProc.running = false;
        actionProc.running = true;
    }

    function runArgs(args) {
        actionProc.command = args;
        actionProc.running = false;
        actionProc.running = true;
    }

    function closeWallpaperPicker() {
        root.wallpaperPickerOpen = false;
        if (root.desktopPreviewActive && root.currentWallpaper) {
            root.desktopPreviewActive = false;
            root.runArgs(["awww", "img", root.currentWallpaper, "--transition-type", "fade", "--transition-duration", "0.25"]);
        }
    }

    function refreshStatus() {
        statusProc.running = false;
        statusProc.running = true;
    }

    function refreshWallpapers() {
        wallpaperModel.clear();
        root.desktopPreviewActive = false;
        wpListProc.running = false;
        wpListProc.running = true;
    }

    // --- IPC endpoints for Niri keybinds & Waybar ---
    IpcHandler {
        target: "controlCenter"
        function toggle(): void {
            root.wallpaperPickerOpen = false;
            root.controlCenterOpen = !root.controlCenterOpen;
            if (root.controlCenterOpen) root.refreshStatus();
        }
        function close(): void {
            root.controlCenterOpen = false;
        }
    }

    IpcHandler {
        target: "wallpaperPicker"
        function toggle(): void {
            root.controlCenterOpen = false;
            if (root.wallpaperPickerOpen) {
                root.closeWallpaperPicker();
            } else {
                root.wallpaperPickerOpen = true;
                root.refreshWallpapers();
            }
        }
        function close(): void {
            root.closeWallpaperPicker();
        }
    }

    // One-shot shell executor for toggle buttons & quick actions
    Process {
        id: actionProc
        onExited: {
            if (root.controlCenterOpen) root.refreshStatus();
        }
    }

    // Batched low-overhead status probe (runs ONLY when Control Center is open)
    Process {
        id: statusProc
        command: [
            "sh", "-c",
            "vol=$(wpctl get-volume @DEFAULT_AUDIO_SINK@ 2>/dev/null || echo 'Volume: 0.50'); " +
            "vp=$(printf '%s' \"$vol\" | awk '{printf \"%d\", $2*100+0.5}'); " +
            "vm=0; printf '%s' \"$vol\" | grep -q MUTED && vm=1; " +
            "bp=$(brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d '%' || echo 50); " +
            "bt=0; bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && bt=1; " +
            "dnd=0; makoctl mode 2>/dev/null | grep -qx 'do-not-disturb' && dnd=1; " +
            "nl=0; pgrep -x wlsunset >/dev/null 2>&1 && nl=1; " +
            "pp=$(powerprofilesctl get 2>/dev/null || echo balanced); " +
            "cpu=$(awk '/^cpu /{u=$2+$4; t=$2+$4+$5; if(t>0) printf \"%d%%\", u*100/t}' /proc/stat); " +
            "mem=$(free -h | awk '/^Mem:/{print $3 \" / \" $2}'); " +
            "ct=$(awk '{printf \"%d°C\", $1/1000}' /sys/devices/pci0000:00/0000:00:18.3/hwmon/hwmon*/temp1_input 2>/dev/null | head -n1); " +
            "nt=$(awk '{printf \"%d°C\", $1/1000}' /sys/devices/pci0000:00/0000:00:02.3/0000:03:00.0/nvme/nvme0/hwmon*/temp2_input 2>/dev/null | head -n1); " +
            "bat_c=$(cat /sys/class/power_supply/BAT1/capacity 2>/dev/null || echo '--'); " +
            "bat_s=$(cat /sys/class/power_supply/BAT1/status 2>/dev/null || echo ''); " +
            "ai=$(curl -sf --max-time 1 http://127.0.0.1:8080/running 2>/dev/null | jq -r '(.running[0].model // \"unloaded\")' 2>/dev/null || echo 'offline'); " +
            "up=$(uptime -p 2>/dev/null | sed 's/^up //'); " +
            "printf 'VOL=%s\\nMUTE=%s\\nBRI=%s\\nBT=%s\\nDND=%s\\nNL=%s\\nPP=%s\\nCPU=%s\\nMEM=%s\\nCT=%s\\nNT=%s\\nBAT=%s%% %s\\nAI=%s\\nUP=%s\\n' " +
            "\"$vp\" \"$vm\" \"$bp\" \"$bt\" \"$dnd\" \"$nl\" \"$pp\" \"$cpu\" \"$mem\" \"${ct:---}\" \"${nt:---}\" \"$bat_c\" \"$bat_s\" \"$ai\" \"$up\""
        ]
        stdout: SplitParser {
            onRead: line => {
                var idx = line.indexOf("=");
                if (idx < 0) return;
                var k = line.slice(0, idx).trim();
                var v = line.slice(idx + 1).trim();
                if (k === "VOL") root.volumePct = parseInt(v) || 0;
                else if (k === "MUTE") root.volumeMuted = (v === "1");
                else if (k === "BRI") root.brightPct = parseInt(v) || 0;
                else if (k === "BT") root.btOn = (v === "1");
                else if (k === "DND") root.dndOn = (v === "1");
                else if (k === "NL") root.nightLightOn = (v === "1");
                else if (k === "PP") root.powerProfile = v;
                else if (k === "CPU") root.cpuUsage = v;
                else if (k === "MEM") root.memUsage = v;
                else if (k === "CT") root.cpuTemp = v;
                else if (k === "NT") root.nvmeTemp = v;
                else if (k === "BAT") root.batteryInfo = v;
                else if (k === "AI") root.aiModel = v;
                else if (k === "UP") root.uptimeText = v;
            }
        }
    }

    // Wallpaper scanner (ONLY image files directly inside ~/Pictures/Wallpapers)
    Process {
        id: wpListProc
        command: [
            "sh", "-c",
            "cur=$(cat \"$HOME/.local/state/wallpaper\" 2>/dev/null || echo ''); " +
            "printf 'CUR=%s\\n' \"$cur\"; " +
            "find \"$HOME/Pictures/Wallpapers\" -maxdepth 1 -type f " +
            "\\( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' \\) 2>/dev/null " +
            "| sort | while IFS= read -r f; do " +
            "  sz=$(du -h \"$f\" 2>/dev/null | cut -f1); " +
            "  printf 'ITEM=%s\\t%s\\n' \"$sz\" \"$f\"; " +
            "done"
        ]
        stdout: SplitParser {
            onRead: line => {
                var s = line.trim();
                if (!s) return;
                if (s.indexOf("CUR=") === 0) {
                    root.currentWallpaper = s.slice(4);
                    return;
                }
                if (s.indexOf("ITEM=") !== 0) return;
                var rest = s.slice(5);
                var tabIdx = rest.indexOf("\t");
                if (tabIdx < 0) return;
                var size = rest.slice(0, tabIdx);
                var path = rest.slice(tabIdx + 1);
                var parts = path.split("/");
                var fname = parts[parts.length - 1];
                var dotIdx = fname.lastIndexOf(".");
                var name = dotIdx > 0 ? fname.slice(0, dotIdx) : fname;
                var ext = dotIdx > 0 ? fname.slice(dotIdx + 1).toUpperCase() : "IMG";
                var meta = ext + "  •  " + size;
                wallpaperModel.append({ path: path, name: name, meta: meta });
                if (path === root.currentWallpaper || wallpaperModel.count === 1) {
                    root.selectedWallpaper = path;
                    root.selectedWallpaperName = name;
                    root.selectedWallpaperMeta = meta;
                }
            }
        }
    }

    // Poll every 2.5 s ONLY while Control Center is open
    Timer {
        interval: 2500
        running: root.controlCenterOpen
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshStatus()
    }

    // =========================================================================
    // REUSABLE TILE & SLIDER COMPONENTS
    // =========================================================================
    component QuickTile: Rectangle {
        id: tile
        property string icon: ""
        property string title: ""
        property string subtitle: ""
        property bool active: false
        property color activeColor: root.colBlue
        signal clicked()

        radius: 12
        color: tileMouse.containsMouse
            ? (tile.active ? Qt.lighter(tile.activeColor, 1.15) : root.colCardHover)
            : (tile.active ? tile.activeColor : root.colCard)
        border.width: 1
        border.color: tile.active ? "transparent" : "#18ffffff"
        implicitHeight: 58

        Behavior on color { ColorAnimation { duration: 120 } }

        RowLayout {
            anchors.fill: parent
            anchors.margins: 11
            spacing: 10

            Rectangle {
                width: 34; height: 34; radius: 17
                color: tile.active ? "#33ffffff" : "#1cffffff"
                Text {
                    anchors.centerIn: parent
                    text: tile.icon
                    font.family: root.fontMono
                    font.pixelSize: 16
                    color: tile.active ? "#ffffff" : root.colText
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                Text {
                    text: tile.title
                    font.family: root.fontUI
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: tile.active ? "#ffffff" : root.colText
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
                Text {
                    text: tile.subtitle
                    font.family: root.fontUI
                    font.pixelSize: 11
                    color: tile.active ? "#e0ffffff" : root.colSubtext
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }
        }

        MouseArea {
            id: tileMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: tile.clicked()
        }
    }

    component GlassSlider: ColumnLayout {
        id: sl
        property string label: ""
        property string icon: ""
        property int value: 50
        property string suffix: "%"
        property color accent: root.colBlue
        signal moved(int newVal)
        signal iconClicked()

        spacing: 6
        Layout.fillWidth: true

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: sl.label
                font.family: root.fontUI
                font.pixelSize: 12
                font.weight: Font.DemiBold
                color: root.colSubtext
            }
            Item { Layout.fillWidth: true }
            Text {
                text: sl.value + sl.suffix
                font.family: root.fontMono
                font.pixelSize: 11
                color: root.colText
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10

            Rectangle {
                width: 28; height: 28; radius: 14
                color: icMouse.containsMouse ? root.colCardHover : root.colCard
                Text {
                    anchors.centerIn: parent
                    text: sl.icon
                    font.family: root.fontMono
                    font.pixelSize: 14
                    color: root.colText
                }
                MouseArea {
                    id: icMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: sl.iconClicked()
                }
            }

            Rectangle {
                id: track
                Layout.fillWidth: true
                height: 22
                radius: 11
                color: "#24ffffff"
                border.width: 1
                border.color: "#18ffffff"

                Rectangle {
                    id: fill
                    anchors.left: parent.left
                    anchors.top: parent.top
                    anchors.bottom: parent.bottom
                    width: Math.max(22, Math.min(parent.width, parent.width * sl.value / 100))
                    radius: 11
                    color: sl.accent
                }

                Rectangle {
                    width: 18; height: 18; radius: 9
                    anchors.verticalCenter: parent.verticalCenter
                    x: Math.max(2, Math.min(track.width - 20, fill.width - 20))
                    color: "#f2f2f7"
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    function updateFromX(mx) {
                        var p = Math.round(Math.max(0, Math.min(100, mx * 100 / track.width)));
                        sl.moved(p);
                    }
                    onPressed: mouse => updateFromX(mouse.x)
                    onPositionChanged: mouse => { if (pressed) updateFromX(mouse.x); }
                }
            }
        }
    }

    component ActionChip: Rectangle {
        id: chip
        property string icon: ""
        property string label: ""
        property color tint: root.colText
        signal clicked()

        Layout.fillWidth: true
        implicitHeight: 40
        radius: 10
        color: chipMouse.containsMouse ? root.colCardHover : root.colCard
        border.width: 1
        border.color: "#16ffffff"

        RowLayout {
            anchors.centerIn: parent
            spacing: 6
            Text {
                text: chip.icon
                font.family: root.fontMono
                font.pixelSize: 13
                color: chip.tint
            }
            Text {
                text: chip.label
                font.family: root.fontUI
                font.pixelSize: 12
                font.weight: Font.Medium
                color: root.colText
            }
        }

        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
    }

    // =========================================================================
    // PANEL 1: SEQUOIA DARK GLASS CONTROL CENTER (Super + C)
    // =========================================================================
    PanelWindow {
        id: ccWindow
        visible: root.controlCenterOpen
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        WlrLayershell.namespace: "quickshell-control-center"

        // Click outside closes
        MouseArea {
            anchors.fill: parent
            onClicked: root.controlCenterOpen = false
        }

        Item {
            anchors.fill: parent
            focus: root.controlCenterOpen
            Keys.onEscapePressed: root.controlCenterOpen = false

            Rectangle {
                id: ccCard
                anchors.top: parent.top
                anchors.right: parent.right
                anchors.topMargin: 46
                anchors.rightMargin: 10
                width: 396
                implicitHeight: ccLayout.implicitHeight + 32
                radius: 18
                color: root.colSurface
                border.width: 1
                border.color: root.colBorder

                // Absorb clicks inside the card
                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    id: ccLayout
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12

                    // --- Header ---
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ColumnLayout {
                            spacing: 1
                            Text {
                                text: "Control Center"
                                font.family: root.fontUI
                                font.pixelSize: 16
                                font.weight: Font.Bold
                                color: root.colText
                            }
                            Text {
                                text: "hp255g9  •  up " + (root.uptimeText || "...")
                                font.family: root.fontUI
                                font.pixelSize: 11
                                color: root.colSubtext
                            }
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            width: 32; height: 32; radius: 9
                            color: gearM.containsMouse ? root.colCardHover : root.colCard
                            Text {
                                anchors.centerIn: parent
                                text: "󰒓"
                                font.family: root.fontMono
                                font.pixelSize: 15
                                color: root.colText
                            }
                            MouseArea {
                                id: gearM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.controlCenterOpen = false; root.runCmd("system-settings &"); }
                            }
                        }
                        Rectangle {
                            width: 32; height: 32; radius: 9
                            color: pwrM.containsMouse ? "#45ff453a" : root.colCard
                            Text {
                                anchors.centerIn: parent
                                text: "⏻"
                                font.family: root.fontMono
                                font.pixelSize: 14
                                color: root.colRed
                            }
                            MouseArea {
                                id: pwrM; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                                onClicked: { root.controlCenterOpen = false; root.runCmd("wlogout &"); }
                            }
                        }
                    }

                    // --- 2x3 Quick Toggles ---
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 8

                        QuickTile {
                            Layout.fillWidth: true
                            icon: "󰤨"
                            title: "Network"
                            subtitle: "Wi-Fi & VPN"
                            active: true
                            activeColor: root.colBlue
                            onClicked: { root.controlCenterOpen = false; root.runCmd("nm-connection-editor &"); }
                        }
                        QuickTile {
                            Layout.fillWidth: true
                            icon: root.btOn ? "󰂯" : "󰂲"
                            title: "Bluetooth"
                            subtitle: root.btOn ? "On" : "Off"
                            active: root.btOn
                            activeColor: root.colBlue
                            onClicked: root.runCmd(root.btOn ? "bluetoothctl power off" : "bluetoothctl power on")
                        }
                        QuickTile {
                            Layout.fillWidth: true
                            icon: root.dndOn ? "󰂛" : "󰂚"
                            title: "Do Not Disturb"
                            subtitle: root.dndOn ? "Silenced" : "Normal"
                            active: root.dndOn
                            activeColor: root.colOrange
                            onClicked: root.runCmd("makoctl mode -t do-not-disturb")
                        }
                        QuickTile {
                            Layout.fillWidth: true
                            icon: "󰖔"
                            title: "Night Light"
                            subtitle: root.nightLightOn ? "Warm (3800K)" : "Daylight"
                            active: root.nightLightOn
                            activeColor: root.colOrange
                            onClicked: root.runCmd("nightlight-toggle")
                        }
                        QuickTile {
                            Layout.fillWidth: true
                            icon: root.powerProfile === "performance" ? "" : (root.powerProfile === "power-saver" ? "" : "")
                            title: "Power Mode"
                            subtitle: root.powerProfile
                            active: root.powerProfile !== "balanced"
                            activeColor: root.powerProfile === "performance" ? root.colOrange : root.colGreen
                            onClicked: {
                                var next = root.powerProfile === "power-saver" ? "balanced"
                                         : root.powerProfile === "balanced" ? "performance"
                                         : "power-saver";
                                root.runCmd("powerprofilesctl set " + next);
                            }
                        }
                        QuickTile {
                            Layout.fillWidth: true
                            icon: "󰸉"
                            title: "Wallpapers"
                            subtitle: "Gallery & fade"
                            active: false
                            onClicked: {
                                root.controlCenterOpen = false;
                                root.wallpaperPickerOpen = true;
                                root.refreshWallpapers();
                            }
                        }
                    }

                    // --- Volume & Brightness Sliders ---
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: slidersCol.implicitHeight + 24
                        radius: 14
                        color: root.colCard
                        border.width: 1
                        border.color: "#16ffffff"

                        ColumnLayout {
                            id: slidersCol
                            anchors.fill: parent
                            anchors.margins: 12
                            spacing: 12

                            GlassSlider {
                                label: "Sound"
                                icon: root.volumeMuted ? "󰝟" : "󰕾"
                                value: root.volumeMuted ? 0 : root.volumePct
                                accent: root.volumeMuted ? root.colSubtext : root.colBlue
                                onMoved: p => {
                                    root.volumeMuted = false;
                                    root.volumePct = p;
                                    root.runCmd("wpctl set-volume -l 1.5 @DEFAULT_AUDIO_SINK@ " + p + "%");
                                }
                                onIconClicked: root.runCmd("wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle")
                            }

                            GlassSlider {
                                label: "Display"
                                icon: "󰃠"
                                value: root.brightPct
                                accent: root.colCyan
                                onMoved: p => {
                                    var clamped = Math.max(5, p);
                                    root.brightPct = clamped;
                                    root.runCmd("brightnessctl -q set " + clamped + "%");
                                }
                                onIconClicked: root.runCmd("nightlight-toggle")
                            }
                        }
                    }

                    // --- Hardware & Local AI Telemetry Card ---
                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: statsCol.implicitHeight + 20
                        radius: 14
                        color: root.colCard
                        border.width: 1
                        border.color: "#16ffffff"

                        ColumnLayout {
                            id: statsCol
                            anchors.fill: parent
                            anchors.margins: 11
                            spacing: 8

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "󰻠 " + root.cpuUsage + "  •  " + root.cpuTemp
                                    font.family: root.fontMono; font.pixelSize: 11; color: root.colText
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "󰋊 " + root.nvmeTemp + "  •  󰁹 " + root.batteryInfo
                                    font.family: root.fontMono; font.pixelSize: 11; color: root.colSubtext
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                Text {
                                    text: "󰍛 " + root.memUsage
                                    font.family: root.fontMono; font.pixelSize: 11; color: root.colSubtext
                                }
                                Item { Layout.fillWidth: true }
                                Text {
                                    text: "󰚩 " + root.aiModel
                                    font.family: root.fontMono
                                    font.pixelSize: 11
                                    color: root.aiModel === "unloaded" ? root.colSubtext : root.colGreen
                                }
                            }

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 8
                                ActionChip {
                                    icon: "󰚩"; label: "Local AI"; tint: root.colCyan
                                    onClicked: { root.controlCenterOpen = false; root.runCmd("kitty local-ai &"); }
                                }
                                ActionChip {
                                    icon: "󰅖"; label: "Unload"; tint: root.aiModel === "unloaded" ? root.colSubtext : root.colOrange
                                    onClicked: root.runCmd("local-ai --unload && notify-send 'Local AI' 'Unloaded active model'")
                                }
                                ActionChip {
                                    icon: "󰻠"; label: "btop"; tint: root.colText
                                    onClicked: { root.controlCenterOpen = false; root.runCmd("kitty btop &"); }
                                }
                            }
                        }
                    }

                    // --- Bottom Quick Actions ---
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        ActionChip {
                            icon: "󰹑"; label: "Annotate"
                            onClicked: { root.controlCenterOpen = false; root.runCmd("screenshot-annotate &"); }
                        }
                        ActionChip {
                            icon: "󰋊"; label: "Disks"
                            onClicked: { root.controlCenterOpen = false; root.runCmd("baobab &"); }
                        }
                        ActionChip {
                            icon: "󰂚"; label: "History"
                            onClicked: { root.controlCenterOpen = false; root.runCmd("notification-center &"); }
                        }
                    }
                }
            }
        }
    }

    // =========================================================================
    // PANEL 2: VISUAL WALLPAPER PICKER (Super + Shift + W)
    // =========================================================================
    PanelWindow {
        id: wpWindow
        visible: root.wallpaperPickerOpen
        anchors { top: true; bottom: true; left: true; right: true }
        color: "#66000000"
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        WlrLayershell.namespace: "quickshell-wallpaper-picker"

        MouseArea {
            anchors.fill: parent
            onClicked: root.closeWallpaperPicker()
        }

        Item {
            anchors.fill: parent
            focus: root.wallpaperPickerOpen
            Keys.onEscapePressed: root.closeWallpaperPicker()

            Rectangle {
                anchors.centerIn: parent
                width: Math.min(parent.width - 96, 980)
                height: Math.min(parent.height - 120, 580)
                radius: 20
                color: root.colSurface
                border.width: 1
                border.color: root.colBorder

                MouseArea { anchors.fill: parent }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 20
                    spacing: 14

                    RowLayout {
                        Layout.fillWidth: true
                        ColumnLayout {
                            spacing: 2
                            Text {
                                text: "Wallpapers"
                                font.family: root.fontUI
                                font.pixelSize: 18
                                font.weight: Font.Bold
                                color: root.colText
                            }
                            Text {
                                text: "~/Pictures/Wallpapers  •  Click to preview, double-click or Apply to save"
                                font.family: root.fontUI
                                font.pixelSize: 12
                                color: root.colSubtext
                            }
                        }
                        Item { Layout.fillWidth: true }
                        ActionChip {
                            Layout.fillWidth: false
                            implicitWidth: 108
                            icon: ""; label: "Random"
                            tint: root.colCyan
                            onClicked: {
                                if (wallpaperModel.count > 0) {
                                    var i = Math.floor(Math.random() * wallpaperModel.count);
                                    var item = wallpaperModel.get(i);
                                    root.selectedWallpaper = item.path;
                                    root.selectedWallpaperName = item.name;
                                    root.selectedWallpaperMeta = item.meta;
                                    root.currentWallpaper = item.path;
                                    root.desktopPreviewActive = false;
                                    root.runArgs(["wallpaper-apply", item.path]);
                                }
                            }
                        }
                        ActionChip {
                            Layout.fillWidth: false
                            implicitWidth: 104
                            icon: "󰉋"; label: "Folder"
                            onClicked: {
                                root.closeWallpaperPicker();
                                root.runCmd("thunar \"$HOME/Pictures/Wallpapers\" &");
                            }
                        }
                        ActionChip {
                            Layout.fillWidth: false
                            implicitWidth: 82
                            icon: "󰅖"; label: "Close"
                            onClicked: root.closeWallpaperPicker()
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        spacing: 16

                        // --- Left Pane: Scrollable Thumbnail Grid (only ~/Pictures/Wallpapers files) ---
                        GridView {
                            id: wpGrid
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            clip: true
                            model: wallpaperModel
                            cellWidth: Math.floor(width / 2)
                            cellHeight: Math.floor((cellWidth - 14) * 9 / 16) + 34

                            delegate: Item {
                                width: wpGrid.cellWidth
                                height: wpGrid.cellHeight
                                property bool isCurrent: model.path === root.currentWallpaper
                                property bool isSelected: model.path === root.selectedWallpaper

                                Rectangle {
                                    id: wpCard
                                    anchors.fill: parent
                                    anchors.margins: 6
                                    radius: 12
                                    color: wpMouse.containsMouse ? root.colCardHover : root.colCard
                                    border.width: (isCurrent || isSelected) ? 2 : 1
                                    border.color: isCurrent ? root.colBlue : (isSelected ? root.colCyan : (wpMouse.containsMouse ? "#55ffffff" : "#18ffffff"))

                                    ColumnLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 6

                                        Rectangle {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            radius: 8
                                            clip: true
                                            color: "#141418"

                                            Image {
                                                anchors.fill: parent
                                                source: "file://" + model.path
                                                fillMode: Image.PreserveAspectCrop
                                                asynchronous: true
                                                cache: true
                                                sourceSize.width: 480
                                                sourceSize.height: 270
                                            }
                                        }

                                        Text {
                                            text: (isCurrent ? "󰄬 " : "") + model.name
                                            font.family: root.fontUI
                                            font.pixelSize: 12
                                            font.weight: (isCurrent || isSelected) ? Font.DemiBold : Font.Normal
                                            color: isCurrent ? root.colCyan : root.colText
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                            horizontalAlignment: Text.AlignHCenter
                                        }
                                    }

                                    MouseArea {
                                        id: wpMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            root.selectedWallpaper = model.path;
                                            root.selectedWallpaperName = model.name;
                                            root.selectedWallpaperMeta = model.meta;
                                        }
                                        onDoubleClicked: {
                                            root.selectedWallpaper = model.path;
                                            root.selectedWallpaperName = model.name;
                                            root.selectedWallpaperMeta = model.meta;
                                            root.currentWallpaper = model.path;
                                            root.desktopPreviewActive = false;
                                            root.runArgs(["wallpaper-apply", model.path]);
                                        }
                                    }
                                }
                            }
                        }

                        // --- Right Pane: Live Preview Panel ---
                        Rectangle {
                            Layout.preferredWidth: 340
                            Layout.fillHeight: true
                            radius: 16
                            color: root.colCard
                            border.width: 1
                            border.color: "#18ffffff"

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 12

                                RowLayout {
                                    Layout.fillWidth: true
                                    Text {
                                        text: "Preview"
                                        font.family: root.fontUI
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                        color: root.colText
                                    }
                                    Item { Layout.fillWidth: true }
                                    Text {
                                        text: root.selectedWallpaper === root.currentWallpaper && root.selectedWallpaper !== ""
                                            ? "Active"
                                            : (root.desktopPreviewActive ? "Previewing" : "")
                                        font.family: root.fontUI
                                        font.pixelSize: 11
                                        font.weight: Font.DemiBold
                                        color: root.desktopPreviewActive ? root.colOrange : root.colGreen
                                    }
                                }

                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: Math.round((width) * 9 / 16)
                                    radius: 10
                                    clip: true
                                    color: "#141418"
                                    border.width: 1
                                    border.color: "#22ffffff"

                                    Image {
                                        anchors.fill: parent
                                        source: root.selectedWallpaper !== "" ? ("file://" + root.selectedWallpaper) : ""
                                        fillMode: Image.PreserveAspectCrop
                                        asynchronous: true
                                        cache: true
                                        sourceSize.width: 960
                                        sourceSize.height: 540
                                    }

                                    Text {
                                        anchors.centerIn: parent
                                        visible: root.selectedWallpaper === ""
                                        text: "No wallpapers found"
                                        font.family: root.fontUI
                                        font.pixelSize: 12
                                        color: root.colSubtext
                                    }
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 3
                                    Text {
                                        text: root.selectedWallpaperName || "Select a wallpaper"
                                        font.family: root.fontUI
                                        font.pixelSize: 14
                                        font.weight: Font.DemiBold
                                        color: root.colText
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                    Text {
                                        text: root.selectedWallpaperMeta || "PNG / JPG / WebP"
                                        font.family: root.fontMono
                                        font.pixelSize: 11
                                        color: root.colSubtext
                                        elide: Text.ElideRight
                                        Layout.fillWidth: true
                                    }
                                }

                                Item { Layout.fillHeight: true }

                                // Temporary desktop preview (reverts on close unless Applied)
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    ActionChip {
                                        icon: "󰈈"; label: "Preview"
                                        tint: root.colCyan
                                        onClicked: {
                                            if (root.selectedWallpaper !== "") {
                                                root.desktopPreviewActive = (root.selectedWallpaper !== root.currentWallpaper);
                                                root.runArgs(["awww", "img", root.selectedWallpaper, "--transition-type", "fade", "--transition-duration", "0.35"]);
                                            }
                                        }
                                    }
                                    ActionChip {
                                        icon: "󰊓"; label: "Full View"
                                        tint: root.colText
                                        onClicked: {
                                            if (root.selectedWallpaper !== "") {
                                                root.runArgs(["imv", root.selectedWallpaper]);
                                            }
                                        }
                                    }
                                }

                                // Primary Apply button
                                Rectangle {
                                    Layout.fillWidth: true
                                    implicitHeight: 42
                                    radius: 11
                                    color: applyMouse.containsMouse ? Qt.lighter(root.colBlue, 1.15) : root.colBlue
                                    opacity: root.selectedWallpaper !== "" ? 1.0 : 0.45

                                    RowLayout {
                                        anchors.centerIn: parent
                                        spacing: 6
                                        Text {
                                            text: "󰄬"
                                            font.family: root.fontMono
                                            font.pixelSize: 14
                                            color: "#ffffff"
                                        }
                                        Text {
                                            text: root.selectedWallpaper === root.currentWallpaper && root.selectedWallpaper !== ""
                                                ? "Applied"
                                                : "Apply Wallpaper"
                                            font.family: root.fontUI
                                            font.pixelSize: 13
                                            font.weight: Font.DemiBold
                                            color: "#ffffff"
                                        }
                                    }

                                    MouseArea {
                                        id: applyMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (root.selectedWallpaper !== "") {
                                                root.currentWallpaper = root.selectedWallpaper;
                                                root.desktopPreviewActive = false;
                                                root.runArgs(["wallpaper-apply", root.selectedWallpaper]);
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
