import Quickshell.Services.UPower
import QtQuick

// The power-profiles-daemon profile. Click cycles power-saver, balanced,
// performance (when the hardware offers it). Laptops only.
Block {
    id: power

    readonly property int profile: PowerProfiles.profile

    blockColor: Theme.powerProfile
    icon: profile === PowerProfile.PowerSaver ? Icons.powerSaver : profile === PowerProfile.Performance ? Icons.performance : Icons.balanced
    label: profile === PowerProfile.PowerSaver ? "saver" : profile === PowerProfile.Performance ? "perf" : "balanced"

    onClicked: {
        if (profile === PowerProfile.PowerSaver)
            PowerProfiles.profile = PowerProfile.Balanced;
        else if (profile === PowerProfile.Balanced && PowerProfiles.hasPerformanceProfile)
            PowerProfiles.profile = PowerProfile.Performance;
        else
            PowerProfiles.profile = PowerProfile.PowerSaver;
    }
}
