#!/bin/bash

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
LOG="$HOME/Library/Logs/icon-watcher.log"

apply_icon() {
    local APP_PATH="$1"
    local ICON_PATH="$2"

    if [[ ! -d "$APP_PATH" ]]; then
        echo "$(date): SKIP — $APP_PATH not found" >> "$LOG"
        return
    fi

    if [[ ! -f "$ICON_PATH" ]]; then
        echo "$(date): SKIP — icon $ICON_PATH not found" >> "$LOG"
        return
    fi

    fileicon set "$APP_PATH" "$ICON_PATH" && \
        echo "$(date): OK — applied icon to $APP_PATH" >> "$LOG" || \
        echo "$(date): FAIL — $APP_PATH" >> "$LOG"
}

apply_chatgpt_icon() {
    local APP_PATH="/Applications/ChatGPT.app"
    local ICON_PATH="$SCRIPT_DIR/../custom-icons-app/dark-chat-gpt.icns"
    local PNG_ICON_PATH="/tmp/dark-chat-gpt.png"
    local BUNDLE_ICON_PATHS=(
        "$APP_PATH/Contents/Resources/electron.icns"
        "$APP_PATH/Contents/Resources/app.icns"
        "$APP_PATH/Contents/Resources/icon-chatgpt.icns"
    )
    local PNG_ICON_PATHS=(
        "$APP_PATH/Contents/Resources/icon-chatgpt.png"
        "$APP_PATH/Contents/Resources/default_app/icon.png"
        "$APP_PATH/Contents/Resources/icon-codex-dark-color.png"
        "$APP_PATH/Contents/Resources/icon-codex-light.png"
    )
    local BUNDLE_ICON_PATH
    local PNG_TARGET_PATH

    apply_icon "$APP_PATH" "$ICON_PATH"

    if [[ ! -d "$APP_PATH" ]]; then
        return
    fi

    if [[ ! -f "$ICON_PATH" ]]; then
        return
    fi

    for BUNDLE_ICON_PATH in "${BUNDLE_ICON_PATHS[@]}"; do
        cp "$ICON_PATH" "$BUNDLE_ICON_PATH" && \
            echo "$(date): OK — updated ChatGPT bundle icon $BUNDLE_ICON_PATH" >> "$LOG" || \
            echo "$(date): FAIL — ChatGPT bundle icon $BUNDLE_ICON_PATH" >> "$LOG"
    done

    # NOTE: never rewrite Contents/Info.plist here. Its hash is part of the code
    # signature, and AMFI then refuses to spawn the process ("Launch failed").

    if sips -s format png "$ICON_PATH" --out "$PNG_ICON_PATH" >/dev/null 2>&1; then
        for PNG_TARGET_PATH in "${PNG_ICON_PATHS[@]}"; do
            cp "$PNG_ICON_PATH" "$PNG_TARGET_PATH" && \
                echo "$(date): OK — updated ChatGPT PNG icon $PNG_TARGET_PATH" >> "$LOG" || \
                echo "$(date): FAIL — ChatGPT PNG icon $PNG_TARGET_PATH" >> "$LOG"
        done
    else
        echo "$(date): FAIL — could not convert ChatGPT icon to PNG" >> "$LOG"
    fi

    touch "$APP_PATH"
}

apply_warp_icon() {
    local APP_PATH="/Applications/Warp.app"
    local ICON_PATH="$SCRIPT_DIR/../custom-icons-app/warp-2.icns"
    local BUNDLE_ICON_PATH="$APP_PATH/Contents/Resources/AppIcon.icns"
    # Warp ships an NSDockTilePlugIn that repaints the Dock icon from its own PNGs,
    # so the bundle icon alone is ignored while the app runs.
    local DOCK_TILE_RESOURCES="$APP_PATH/Contents/PlugIns/WarpDockTilePlugin.docktileplugin/Contents/Resources"
    local TEMP_DIR
    local PNG_ICON_PATH
    local PNG_TARGET_PATH

    apply_icon "$APP_PATH" "$ICON_PATH"

    if [[ ! -d "$APP_PATH" || ! -f "$ICON_PATH" ]]; then
        return
    fi

    if cp "$ICON_PATH" "$BUNDLE_ICON_PATH"; then
        echo "$(date): OK — updated Warp bundle icon $BUNDLE_ICON_PATH" >> "$LOG"
    else
        echo "$(date): FAIL — Warp bundle icon $BUNDLE_ICON_PATH" >> "$LOG"
        return 1
    fi

    # NOTE: never rewrite Contents/Info.plist here. Its hash is part of the code
    # signature, and AMFI refuses to spawn the process afterwards ("Launch failed").
    # Finder still shows the fileicon custom icon while CFBundleIconName stays intact.

    if [[ ! -d "$DOCK_TILE_RESOURCES" ]]; then
        echo "$(date): SKIP — Warp dock tile plugin not found: $DOCK_TILE_RESOURCES" >> "$LOG"
        touch "$APP_PATH"
        return
    fi

    TEMP_DIR="$(mktemp -d "${TMPDIR:-/tmp/}warp-icon.XXXXXX")" || return 1
    PNG_ICON_PATH="$TEMP_DIR/icon.png"
    if ! sips -s format png "$ICON_PATH" --out "$PNG_ICON_PATH" >/dev/null; then
        rm -rf "$TEMP_DIR"
        echo "$(date): FAIL — could not convert Warp icon to PNG" >> "$LOG"
        return 1
    fi

    # The plugin resolves the "appearance.icon.app_icon" setting to one of these PNGs
    # (aurora, original, warpone -> warp_2, ...); "default" falls back to the bundle
    # icon. Replace every one of them so the Dock shows this icon in all cases.
    for PNG_TARGET_PATH in "$DOCK_TILE_RESOURCES"/*.png; do
        if cp "$PNG_ICON_PATH" "$PNG_TARGET_PATH"; then
            echo "$(date): OK — updated Warp dock tile icon $PNG_TARGET_PATH" >> "$LOG"
        else
            echo "$(date): FAIL — Warp dock tile icon $PNG_TARGET_PATH" >> "$LOG"
        fi
    done
    rm -rf "$TEMP_DIR"

    touch "$APP_PATH"
}

apply_hermes_icon() {
    local ICON_PATH="$SCRIPT_DIR/../custom-icons-app/grok-bot.icns"
    local APP_PATHS=(
        "/Applications/Hermes.app"
        "$HOME/.hermes/hermes-agent/apps/desktop/release/mac-arm64/Hermes.app"
    )
    local APP_PATH
    local BUNDLE_ICON_PATH

    if [[ ! -f "$ICON_PATH" ]]; then
        echo "$(date): SKIP — icon $ICON_PATH not found" >> "$LOG"
        return
    fi

    for APP_PATH in "${APP_PATHS[@]}"; do
        if [[ ! -d "$APP_PATH" ]]; then
            echo "$(date): SKIP — $APP_PATH not found" >> "$LOG"
            continue
        fi

        apply_icon "$APP_PATH" "$ICON_PATH"

        # A plain Finder custom icon is ignored once the app starts: the Dock
        # paints CFBundleIconFile from the bundle. Overwrite that resource too.
        BUNDLE_ICON_PATH="$APP_PATH/Contents/Resources/icon.icns"
        cp "$ICON_PATH" "$BUNDLE_ICON_PATH" && \
            echo "$(date): OK — updated Hermes bundle icon $BUNDLE_ICON_PATH" >> "$LOG" || \
            echo "$(date): FAIL — Hermes bundle icon $BUNDLE_ICON_PATH" >> "$LOG"

        # NOTE: never rewrite Contents/Info.plist here. Its hash is part of the
        # code signature, and AMFI refuses to spawn the process ("Launch failed").

        touch "$APP_PATH"
    done
}

refresh_icon_caches() {
    local USER_CACHE_DIR

    USER_CACHE_DIR="$(dirname "$(dirname "$TMPDIR")")/C"

    if [[ -d "$USER_CACHE_DIR" ]]; then
        rm -rf "$USER_CACHE_DIR/com.apple.dock.iconcache" \
               "$USER_CACHE_DIR/com.apple.iconservices"
    fi

    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister \
        -kill -r -domain local -domain system -domain user

    killall iconservicesagent 2>/dev/null || true
    killall Finder 2>/dev/null || true
    killall Dock
}

run_icon() {
    case "$1" in
        zalo)     apply_icon "/Applications/Zalo.app"                       "$SCRIPT_DIR/../custom-icons-app/zalo.icns" ;;
        whatsapp) apply_icon "/Applications/wa.app"                         "$SCRIPT_DIR/../custom-icons-app/whatsapp.icns" ;;
        firefox)  apply_icon "/Applications/Firefox Developer Edition.app"  "$SCRIPT_DIR/../custom-icons-app/firefox.icns" ;;
        wallper)  apply_icon "/Applications/Wallper.app"                    "$SCRIPT_DIR/../custom-icons-app/wallper.icns" ;;
        sigmaos)  apply_icon "/Applications/SigmaOS.app"                    "$SCRIPT_DIR/../custom-icons-app/sigma-os.icns" ;;
        chatgpt)  apply_chatgpt_icon ;;
        zed)      apply_icon "/Applications/Zed.app"                        "$SCRIPT_DIR/../custom-icons-app/zed-ide.icns" ;;
        safari)   apply_icon "/Applications/Safari Technology Preview.app"  "$SCRIPT_DIR/../custom-icons-app/safari.icns" ;;
        webstorm)   apply_icon "/Applications/Webstorm.app"                 "$SCRIPT_DIR/../custom-icons-app/webstorm.icns" ;;
        cursor)   apply_icon "/Applications/Cursor.app"                   "$SCRIPT_DIR/../custom-icons-app/cursor.icns" ;;
        notion)   apply_icon "/Applications/Notion.app"                   "$SCRIPT_DIR/../custom-icons-app/cross-over.icns" ;;
        hermes)   apply_hermes_icon ;;
        steam)   apply_icon "/Applications/Steam.app"                   "$SCRIPT_DIR/../custom-icons-app/steam.icns" ;;
        tern)    apply_icon "/Applications/Tern.app"                      "$SCRIPT_DIR/../custom-icons-app/telegram-dark.icns" ;;
        rex)    apply_icon "/Applications/Rex.app"                      "$SCRIPT_DIR/../custom-icons-app/herdr-black.icns" ;;
        warp)    apply_warp_icon ;;
        *)        echo "Unknown app: $1. Available: zalo whatsapp firefox wallper sigmaos chatgpt zed safari webstorm cursor notion hermes steam tern warp" ;;
    esac
}

ALL_KEYS="zalo whatsapp firefox wallper sigmaos chatgpt zed safari webstorm cursor notion hermes steam tern warp"

if [[ $# -eq 0 ]]; then
    for key in $ALL_KEYS; do
        run_icon "$key"
    done
else
    for key in "$@"; do
        run_icon "$key"
    done
fi

# Refresh macOS icon caches to show updated icons
refresh_icon_caches
