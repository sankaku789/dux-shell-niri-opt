pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services

PanelWindow {
    id: win

    property var targetScreen: null
    property string backgroundKey: ""
    signal busyStateChanged(bool busy)
    signal sampleFailed(string key)
    signal sampled(var luminances, int sampleWidth, int sampleHeight)

    screen: targetScreen
    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    color: "transparent"
    WlrLayershell.namespace: "dms:lock-placement"
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.exclusionMode: ExclusionMode.Ignore
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}

    Item {
        anchors.fill: parent
        opacity: 0

        LockScreenBackground {
            id: background
            anchors.fill: parent
            screenName: win.targetScreen?.name ?? ""
            asynchronous: true
        }

        LockBackgroundSampler {
            id: sampler
            sourceItem: background
            ready: background.ready && !IdleService.isShellLocked
            renderKey: win.backgroundKey
            onBusyChanged: win.busyStateChanged(busy)
            onFailed: win.sampleFailed(win.backgroundKey)
            onSampled: (luminances, sampleWidth, sampleHeight) => win.sampled(luminances, sampleWidth, sampleHeight)
        }
    }
}
