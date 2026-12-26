/*
    Eidos minimize animation: a KWin effect, installed by scripts/minimize.sh.

    Based on KDE's Squash effect (Rivo Laks, Vlad Zahorodnii, GPL-2.0-or-later).
    Squash shrinks a window into its taskbar icon. The Eidos dock does not give
    KWin icon positions, so this shrinks it into the bottom or top centre of
    the window's screen instead. minimize.sh fills in the edge below.
*/

"use strict";

var eidosMinimize = {
    edge: "bottom" /*EDGE*/,
    duration: animationTime(250),
    loadConfig: function () {
        eidosMinimize.duration = animationTime(250);
    },
    // A point at the centre of the chosen screen edge.
    targetRect: function (window) {
        var screen = window.screen ? window.screen.geometry : effects.virtualScreenGeometry;
        return {
            x: screen.x + screen.width / 2,
            y: eidosMinimize.edge === "top" ? screen.y : screen.y + screen.height,
            width: 0,
            height: 0
        };
    },
    animations: function (window, shrinking) {
        var iconRect = eidosMinimize.targetRect(window);
        var windowRect = window.geometry;
        var small = { value1: iconRect.width, value2: iconRect.height };
        var full = { value1: windowRect.width, value2: windowRect.height };
        var away = {
            value1: iconRect.x - windowRect.x - (windowRect.width - iconRect.width) / 2,
            value2: iconRect.y - windowRect.y - (windowRect.height - iconRect.height) / 2
        };
        var home = { value1: 0.0, value2: 0.0 };
        return [
            { type: Effect.Size, from: shrinking ? full : small, to: shrinking ? small : full },
            { type: Effect.Translation, from: shrinking ? home : away, to: shrinking ? away : home },
            { type: Effect.Opacity, from: shrinking ? 1.0 : 0.0, to: shrinking ? 0.0 : 1.0 }
        ];
    },
    slotWindowMinimized: function (window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (window.unminimizeAnimation) {
            if (redirect(window.unminimizeAnimation, Effect.Backward)) {
                return;
            }
            cancel(window.unminimizeAnimation);
            delete window.unminimizeAnimation;
        }
        if (window.minimizeAnimation) {
            if (redirect(window.minimizeAnimation, Effect.Forward)) {
                return;
            }
            cancel(window.minimizeAnimation);
        }
        window.setData(Effect.WindowForceBlurRole, true);
        window.minimizeAnimation = animate({
            window: window,
            curve: QEasingCurve.InCubic,
            duration: eidosMinimize.duration,
            keepAlive: false,
            animations: eidosMinimize.animations(window, true)
        });
    },
    slotWindowUnminimized: function (window) {
        if (effects.hasActiveFullScreenEffect) {
            return;
        }
        if (window.minimizeAnimation) {
            if (redirect(window.minimizeAnimation, Effect.Backward)) {
                return;
            }
            cancel(window.minimizeAnimation);
            delete window.minimizeAnimation;
        }
        if (window.unminimizeAnimation) {
            if (redirect(window.unminimizeAnimation, Effect.Forward)) {
                return;
            }
            cancel(window.unminimizeAnimation);
        }
        window.setData(Effect.WindowForceBlurRole, true);
        window.unminimizeAnimation = animate({
            window: window,
            curve: QEasingCurve.OutCubic,
            duration: eidosMinimize.duration,
            keepAlive: false,
            animations: eidosMinimize.animations(window, false)
        });
    },
    slotWindowAdded: function (window) {
        window.minimizedChanged.connect(() => {
            if (window.minimized) {
                eidosMinimize.slotWindowMinimized(window);
            } else {
                eidosMinimize.slotWindowUnminimized(window);
            }
        });
    },
    restoreForceBlurState: function (window) {
        window.setData(Effect.WindowForceBlurRole, null);
    },
    init: function () {
        effect.configChanged.connect(eidosMinimize.loadConfig);
        effect.animationEnded.connect(this.restoreForceBlurState.bind(this));
        effects.windowAdded.connect(eidosMinimize.slotWindowAdded);
        for (const window of effects.stackingOrder) {
            eidosMinimize.slotWindowAdded(window);
        }
    }
};

eidosMinimize.init();
