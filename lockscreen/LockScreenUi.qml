/*
    Eidos lock screen, based on the Plasma lock screen. The authentication logic is Plasma's.
    SPDX-FileCopyrightText: 2014 Aleix Pol Gonzalez <aleixpol@blue-systems.com>
    SPDX-FileCopyrightText: 2026 Kristen McWilliam <kristen@kde.org>
    SPDX-License-Identifier: GPL-2.0-or-later
*/

import QtQml
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts

import org.kde.plasma.private.accessibility
import org.kde.plasma.workspace.keyboardlayout as Keyboards
import org.kde.plasma.private.keyboardindicator as KeyboardIndicator
import org.kde.plasma.workspace.components as PW
import org.kde.kscreenlocker as ScreenLocker
import org.kde.plasma.private.sessions

Item {
    id: lockScreenUi

    // If we're using software rendering, draw outlines instead of shadows
    // See https://bugs.kde.org/show_bug.cgi?id=398317
    readonly property bool softwareRendering: GraphicsInfo.api === GraphicsInfo.Software
    // Whether we expect a given authenticator to prompt for a credential at all.
    // This is a shortcut around the NoPasswordUnlock.qml screen when dealing with prompt-less authenticators.
    property bool expectingPrompt: false // this is set for real when an authenticator is selected
    // <!* Whether we are expected to visualize the prompt message for the authenticator *>
    property bool showPrompt: false // this is set for real when an authenticator is selected

    function handleMessage(msg) {
        // PAM reports an empty prompt at start; that must not wake the clock screen.
        if (!msg) {
            return;
        }
        if (!root.notification) {
            root.notification += msg;
        } else if (root.notification.includes(msg)) {
            root.notificationRepeated();
        } else {
            root.notification += "\n" + msg
        }
        lockScreenRoot.uiVisible = true
    }

    property string pendingPassword

    // The password was right. A panel with an opening animation gets a moment for
    // it; the timer unlocks whether or not the animation runs.
    function unlock() {
        if (typeof mainBlock.leave !== "function") {
            Qt.quit();
            return;
        }
        mainBlock.leave();
        unlockTimer.start();
    }
    Timer { id: unlockTimer; interval: 620; onTriggered: Qt.quit() }

    Connections {
        target: authenticator
        function onFailed(kind) {
            if (kind != 0) { // if this is coming from the noninteractive authenticators
                return;
            }
            const msg = i18ndc("plasma_shell_org.kde.plasma.desktop", "@info:status", "Unlocking failed");
            lockScreenUi.handleMessage(msg);
            root.clearPassword();
            authenticator.startAuthenticating();
            notificationRemoveTimer.restart();
            mainBlock.shake();
        }

        function onSucceeded() {
            // This is important. It stops the all pending authentication processes, preventing timeouts etc.
            authenticator.stopAuthenticating()

            if (!lockScreenUi.expectingPrompt) {
                lockScreenUi.unlock()
            }
            if (authenticator.hadPrompt) {
                lockScreenUi.unlock();
            } else {
                mainBlock.noPasswordUnlock = true;
                lockScreenRoot.uiVisible = true;
            }
        }

        function onInfoMessageChanged() {
            lockScreenUi.handleMessage(authenticator.infoMessage);
        }

        function onErrorMessageChanged() {
            lockScreenUi.handleMessage(authenticator.errorMessage);
        }

        function onPromptChanged() {
            lockScreenUi.handleMessage(authenticator.prompt);
        }
        function onPromptForSecretChanged() {
            mainBlock.showPassword = false;
            mainBlock.mainPasswordBox.forceActiveFocus();
            if (lockScreenUi.showPrompt) {
                lockScreenUi.handleMessage(authenticator.promptForSecret);
            }
        }
    }

    SessionManagement {
        id: sessionManagement
    }

    AccessibilityStatus {
        id: accessibilityStatus
    }

    KeyboardIndicator.KeyState {
        id: capsLockState
        key: Qt.Key_CapsLock
    }

    Connections {
        target: sessionManagement
        function onAboutToSuspend() {
            root.clearPassword();
        }
    }

    MouseArea {
        id: lockScreenRoot

        property bool uiVisible: false
        property bool seenPositionChange: false
        property bool blockUI: containsMouse && (mainBlock.mainPasswordBox.text.length > 0 || Keyboards.KWinVirtualKeyboard.visible)
        // Restart and shut down need a second click.
        property string armed: ""

        function dismiss() {
            if (root.preview && !uiVisible) {
                Qt.quit();
            }
            uiVisible = false;
            mainBlock.showPassword = false;
            root.clearPassword();
        }
        function power(name, action) {
            fadeoutTimer.restart();
            if (armed !== name) {
                armed = name;
                disarmTimer.restart();
                return;
            }
            armed = "";
            if (!root.preview) {
                action();
            }
        }

        anchors.fill: parent
        hoverEnabled: true
        cursorShape: uiVisible ? Qt.ArrowCursor : Qt.BlankCursor
        onPressed: uiVisible = true
        onPositionChanged: {
            uiVisible = seenPositionChange;
            seenPositionChange = true;
        }
        onUiVisibleChanged: {
            if (uiVisible) {
                Window.window.requestActivate();
                mainBlock.mainPasswordBox.forceActiveFocus();
            } else {
                armed = "";
            }
            if (blockUI) {
                fadeoutTimer.running = false;
            } else if (uiVisible) {
                fadeoutTimer.restart();
            }
            authenticator.startAuthenticating();
        }
        onBlockUIChanged: {
            if (blockUI) {
                fadeoutTimer.running = false;
                uiVisible = true;
            } else {
                fadeoutTimer.restart();
            }
        }
        Keys.onEscapePressed: dismiss()
        Keys.onPressed: event => {
            uiVisible = true;
            event.accepted = false;
        }

        Timer { // heart beat keeping the backend active for as long as we are in visible state
            interval: 1000
            running: !authenticator.unlocked && lockScreenRoot.uiVisible
            repeat: true
            onTriggered: authenticator.startAuthenticating()
        }
        Timer {
            id: fadeoutTimer
            interval: 15000
            onTriggered: {
                if (!lockScreenRoot.blockUI) {
                    mainBlock.showPassword = false;
                    lockScreenRoot.uiVisible = false;
                }
            }
        }
        Timer {
            id: notificationRemoveTimer
            interval: 3000
            onTriggered: root.notification = ""
        }
        Timer {
            id: disarmTimer
            interval: 3000
            onTriggered: lockScreenRoot.armed = ""
        }

        ScreenLocker.ActiveScreenMonitor {
            lockscreenState: ScreenLocker.LockscreenState
            window: lockScreenRoot.Window.window
            onActiveChanged: {
                if (!active) {
                    lockScreenRoot.uiVisible = false;
                }
            }
        }

        // Soft blurred wallpaper behind everything.
        ShaderEffectSource {
            id: wallpaperCopy
            anchors.fill: parent
            visible: false
        }
        MultiEffect {
            anchors.fill: parent
            visible: mainBlock.softBackdrop !== false
            source: wallpaperCopy
            blurEnabled: true
            blur: 1
            blurMax: 64
            blurMultiplier: 1.5
            autoPaddingEnabled: false
        }
        Component.onCompleted: wallpaperCopy.sourceItem = wallpaper

        ListModel {
            id: users
            Component.onCompleted: users.append({
                name: kscreenlocker_userName,
                icon: kscreenlocker_userImage !== ""
                      ? "file://" + kscreenlocker_userImage.split("/").map(encodeURIComponent).join("/")
                      : "",
            })
        }

        Connections {
            target: authenticator
            function onPamTimeoutChanged(): void {
                if (!authenticator.pamTimeout && lockScreenUi.pendingPassword.length > 0) {
                    authenticator.respond(lockScreenUi.pendingPassword);
                    lockScreenUi.pendingPassword = "";
                    mainBlock.enabled = true;
                }
            }
        }

        Panel {
            id: mainBlock
            anchors.fill: parent
            showClock: config.alwaysShowClock && !(config.hideClockWhenIdle && !lockScreenRoot.uiVisible)
            expanded: lockScreenRoot.uiVisible
            userImage: users.count ? users.get(0).icon : ""

            message: {
                const parts = [];
                if (lockScreenRoot.armed) {
                    parts.push("Click again to " + lockScreenRoot.armed.toLowerCase());
                }
                if (capsLockState.locked) {
                    parts.push("Caps Lock is on");
                }
                if (accessibilityStatus.slowKeysEnabled) {
                    parts.push("Slow Keys are enabled");
                }
                if (root.notification) {
                    parts.push(root.notification);
                }
                return parts.join(" • ");
            }

            onActivity: {
                lockScreenRoot.uiVisible = true;
                fadeoutTimer.restart();
            }
            onDismissed: lockScreenRoot.dismiss()

            onPasswordResult: password => {
                if (authenticator.pamTimeout) {
                    lockScreenUi.pendingPassword = password
                    mainBlock.enabled = false
                } else {
                    authenticator.respond(password)
                }
            }

            // Choice between password, fingerprint, smartcard. Also sets expectingPrompt.
            authenticationTypes: Row {
                readonly property bool wanted: types.count > 1
                spacing: 10

                Repeater {
                    id: types
                    model: ScreenLocker.AuthenticatorModel

                    delegate: CircleButton {
                        required property int type
                        required property bool passwordField
                        required property bool expectingPrompt
                        required property string tooltip
                        required property bool showPrompt
                        required property bool functional

                        function choose() {
                            authenticator.authenticator = type
                            root.notification = ""
                            mainBlock.passwordInputVisible = passwordField
                            lockScreenUi.expectingPrompt = expectingPrompt
                            lockScreenUi.showPrompt = showPrompt
                        }
                        onFunctionalChanged: {
                            if (functional) {
                                return
                            }
                            root.notification = ""
                            mainBlock.passwordInputVisible = false
                            lockScreenUi.handleMessage("This authentication method is not working. Please try another one.")
                        }

                        size: 32
                        enabled: functional
                        label: tooltip
                        code: passwordField ? "keyboard" : "fingerprint"
                        highlighted: authenticator.authenticator === type
                        onClicked: choose()
                        Component.onCompleted: if (authenticator.authenticator === type) choose()
                    }
                }
            }

            actions: Row {
                spacing: 24

                CircleButton {
                    size: 44
                    code: "keyboard"; label: "Switch keyboard layout"
                    visible: layoutSwitcher.hasMultipleKeyboardLayouts
                    onClicked: layoutSwitcher.keyboardLayout.switchToNextLayout()
                    PW.KeyboardLayoutSwitcher {
                        id: layoutSwitcher
                        anchors.fill: parent
                        acceptedButtons: Qt.NoButton
                    }
                }
                CircleButton {
                    size: 44
                    code: "switch_user"; label: "Switch user"
                    visible: sessionManagement.canSwitchUser
                    onClicked: if (!root.preview) sessionManagement.switchUser()
                }
                CircleButton {
                    size: 44
                    code: "bedtime"; label: "Sleep"
                    visible: sessionManagement.canSuspend
                    onClicked: if (!root.preview) sessionManagement.suspend()
                }
                CircleButton {
                    size: 44
                    code: "snowflake"; label: "Hibernate"
                    visible: sessionManagement.canHibernate
                    onClicked: if (!root.preview) sessionManagement.hibernate()
                }
                CircleButton {
                    size: 44
                    code: "restart_alt"; label: "Restart"
                    visible: sessionManagement.canReboot
                    highlighted: lockScreenRoot.armed === label
                    // Skip: Plasma's own prompt would be hidden behind the lock screen.
                    onClicked: lockScreenRoot.power(label, () => sessionManagement.requestReboot(SessionManagement.ConfirmationMode.Skip))
                }
                CircleButton {
                    size: 44
                    code: "power_settings_new"; label: "Shut down"
                    visible: sessionManagement.canShutdown
                    highlighted: lockScreenRoot.armed === label
                    onClicked: lockScreenRoot.power(label, () => sessionManagement.requestShutdown(SessionManagement.ConfirmationMode.Skip))
                }
            }
        }

        Loader {
            z: 2
            active: root.viewVisible
            source: "LockOsd.qml"
            anchors {
                horizontalCenter: parent.horizontalCenter
                bottom: parent.bottom
                bottomMargin: 110
            }
        }
    }
}
