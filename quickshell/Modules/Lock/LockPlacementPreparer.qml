pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Common
import qs.Services

Variants {
    model: ShellLayout.realScreens

    Scope {
        id: scope

        required property var modelData
        readonly property string backgroundKey: LockPlacementService.backgroundKey(modelData.name, modelData.width, modelData.height)
        property string failedKey: ""
        property bool sampling: false
        onBackgroundKeyChanged: failedKey = ""

        Loader {
            id: preparation
            active: scope.sampling || (!IdleService.isShellLocked && !LockPlacementService.usesScrollAtlas(scope.modelData.name) && LockPlacementService.neededFor(scope.modelData) && scope.failedKey !== scope.backgroundKey && !LockPlacementService.hasSample(scope.modelData.name, scope.backgroundKey))
            asynchronous: true
            source: Qt.resolvedUrl("LockPlacementWindow.qml")
            onLoaded: {
                if (!item)
                    return;
                item.targetScreen = scope.modelData;
                item.backgroundKey = Qt.binding(() => scope.backgroundKey);
                item.busyStateChanged.connect(busy => scope.sampling = busy);
                item.sampleFailed.connect(key => scope.failedKey = key);
                item.sampled.connect((luminances, sampleWidth, sampleHeight) => LockPlacementService.storeSample(scope.modelData.name, scope.backgroundKey, luminances, sampleWidth, sampleHeight));
            }
        }
    }
}
