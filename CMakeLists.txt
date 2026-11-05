cmake_minimum_required(VERSION 3.21)
project(tamashi VERSION 0.7.3 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Core Gui Quick Network ShaderTools LinguistTools)
# Texto do código em português; o inglês fica em i18n/tamashi_en.ts.
qt_standard_project_setup(REQUIRES 6.8 I18N_SOURCE_LANGUAGE pt_BR I18N_TRANSLATED_LANGUAGES en)

qt_add_executable(tamashi WIN32
    tamashi.rc
    src/main.cpp
    src/shell/taskbar.cpp src/shell/taskbar.h
    src/shell/watchdog.cpp src/shell/watchdog.h
    src/diag/diag.cpp src/diag/diag.h
    src/shell/borders.cpp src/shell/borders.h
    src/windows/appwindows.cpp src/windows/appwindows.h
    src/windows/appiconprovider.cpp src/windows/appiconprovider.h
    src/search/filesearch.cpp src/search/filesearch.h
    src/shell/autostart.cpp src/shell/autostart.h
    src/shell/launch.cpp src/shell/launch.h
    src/system/hardware.cpp src/system/hardware.h
    src/media/media.cpp src/media/media.h
    src/windows/jumplist.cpp src/windows/jumplist.h
    src/soul/soul_swarm.cpp src/soul/soul_swarm.h
    src/soul/soul_tint.cpp src/soul/soul_tint.h
    src/soul/soul_touch.cpp src/soul/soul_touch.h
    src/soul/soul_constants.h
)

# QML em subpastas (island/, tabs/, config/, common/, dock/): cada uma ganha um
# qmldir próprio, e os tipos de uma pasta enxergam os das outras pelo
# import Tamashi.
if(QT_KNOWN_POLICY_QTP0004)
    qt_policy(SET QTP0004 NEW)
endif()

# Nomes e glifos dos painéis (ilha, borda e docks): um objeto só.
set_source_files_properties(qml/common/Panels.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)
# Registro dos widgets: singleton em QML (Organizar widgets, ilha, menu).
set_source_files_properties(qml/common/WidgetRegistry.qml PROPERTIES QT_QML_SINGLETON_TYPE TRUE)

# NO_IMPORT_SCAN: o qmlimportscanner varre a pasta do projeto inteira (inclusive
# .claude/worktrees) e travava o configure; com o Qt compartilhado o scan não
# serve para nada (o windeployqt acha os imports pelo --qmldir).
qt_add_qml_module(tamashi
    URI Tamashi
    VERSION 1.0
    NO_IMPORT_SCAN
    QML_FILES
        qml/Main.qml
        qml/island/AlertBubble.qml
        qml/island/AudioOrb.qml
        qml/island/AudioWave.qml
        qml/island/ClaudeBubble.qml
        qml/island/ClaudeCard.qml
        qml/island/ClaudeGlyph.qml
        qml/island/ConfigWindow.qml
        qml/island/EdgeWidget.qml
        qml/island/Island.qml
        qml/island/IslandBubble.qml
        qml/island/IslandWindow.qml
        qml/island/LoginPanel.qml
        qml/island/NotesWindow.qml
        qml/island/PanelButton.qml
        qml/island/PinBubble.qml
        qml/island/RimEffect.qml
        qml/island/SendMenu.qml
        qml/tabs/AppsTab.qml
        qml/tabs/CalendarTab.qml
        qml/tabs/ClaudeTab.qml
        qml/tabs/ClaudeSessionList.qml
        qml/tabs/ControlsTab.qml
        qml/tabs/DesktopsTab.qml
        qml/tabs/MediaCard.qml
        qml/tabs/NotesTab.qml
        qml/tabs/NotificationsTab.qml
        qml/tabs/PowerTab.qml
        qml/tabs/PresetsTab.qml
        qml/tabs/SearchTab.qml
        qml/tabs/TrayTab.qml
        qml/tabs/UsageRings.qml
        qml/config/AboutSettings.qml
        qml/config/AppearanceSettings.qml
        qml/config/BubbleSettings.qml
        qml/config/Choice.qml
        qml/config/ClaudeSettings.qml
        qml/config/ConfigSection.qml
        qml/config/ConfigTab.qml
        qml/config/DesktopsSettings.qml
        qml/config/DocksSettings.qml
        qml/config/InfoDot.qml
        qml/config/IslandSettings.qml
        qml/config/KeyboardSettings.qml
        qml/config/NotesSettings.qml
        qml/config/OrganizeView.qml
        qml/config/NotificationSettings.qml
        qml/config/PillButton.qml
        qml/config/PresetsSettings.qml
        qml/config/RemovableChip.qml
        qml/config/ScreensSettings.qml
        qml/config/SettingNote.qml
        qml/config/SettingRow.qml
        qml/config/StepButton.qml
        qml/config/Stepper.qml
        qml/config/SystemSettings.qml
        qml/config/Toggle.qml
        qml/common/AppIcon.qml
        qml/common/IconTip.qml
        qml/common/WindowFrame.qml
        qml/common/PanelContent.qml
        qml/common/Panels.qml
        qml/common/UpdateBar.qml
        qml/dock/DockItemMenu.qml
        qml/dock/DockMenu.qml
        qml/dock/DockPopover.qml
        qml/dock/DockTaskView.qml
        qml/dock/DockTile.qml
        qml/dock/DockWidgetButton.qml
        qml/dock/DockWindow.qml
        qml/common/WidgetRegistry.qml
        qml/island/OrganizeMap.qml
    SOURCES
        src/config/config.cpp src/config/config.h
        src/config/language.cpp src/config/language.h
        src/config/presetcore.cpp src/config/presetcore.h
        src/config/presets.cpp src/config/presets.h
        src/shell/shell.cpp src/shell/shell.h
        src/shell/pins.cpp src/shell/pins.h
        src/account/account.cpp src/account/account.h
        src/notes/notes.cpp src/notes/notes.h
        src/notes/notesstore.cpp src/notes/notesstore.h
        src/notes/mcpserver.cpp src/notes/mcpserver.h
        src/system/stats.cpp src/system/stats.h
        src/claude/claudeusage.cpp src/claude/claudeusage.h
        src/claude/hookevent.cpp src/claude/hookevent.h
        src/claude/sessiontracker.cpp src/claude/sessiontracker.h
        src/claude/hookinstaller.cpp src/claude/hookinstaller.h
        src/claude/contextusage.cpp src/claude/contextusage.h
        src/claude/holdpolicy.cpp src/claude/holdpolicy.h
        src/claude/oauthrefresh.cpp src/claude/oauthrefresh.h
        src/claude/claudesessions.cpp src/claude/claudesessions.h
        src/claude/ancestors.cpp src/claude/ancestors.h
        src/windows/windowlist.cpp src/windows/windowlist.h
        src/windows/dockcore.cpp src/windows/dockcore.h
        src/windows/docks.cpp src/windows/docks.h
        src/search/appsearch.cpp src/search/appsearch.h
        src/system/trayhost.cpp src/system/trayhost.h
        src/system/controls.cpp src/system/controls.h
        src/media/mediaservice.cpp src/media/mediaservice.h
        src/media/audiolevel.cpp src/media/audiolevel.h
        src/notifications/notifications.cpp src/notifications/notifications.h
        src/system/power.cpp src/system/power.h
        src/updater/updater.cpp src/updater/updater.h
        src/updater/feedback.cpp src/updater/feedback.h
        src/system/keyboardlang.cpp src/system/keyboardlang.h
        src/system/desktops.cpp src/system/desktops.h
        src/updater/supabase.h
        src/soul/soulitem.cpp src/soul/soulitem.h
)

# Compila o .qm dentro do exe (:/i18n/tamashi_en.qm). Texto novo entra no .ts com
#   cmake --build build --target update_translations
qt_add_translations(tamashi
    TS_FILE_BASE tamashi
    TS_FILE_DIR i18n
    RESOURCE_PREFIX /i18n
    LUPDATE_OPTIONS -no-obsolete -locations none)

qt_add_shaders(tamashi "shaders"
    PREFIX "/"
    FILES shaders/frame.frag shaders/soul.vert shaders/soul.frag shaders/orb.frag shaders/wave.frag shaders/rim.frag
)

target_include_directories(tamashi PRIVATE src src/account src/claude src/notes src/config src/diag src/media src/notifications src/search src/shell src/soul src/system src/updater src/windows) # fatias: o registro QML inclui os headers pelo nome (<soulitem.h>)
target_compile_definitions(tamashi PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE
    # Versão vem só do project() acima: o exe, o .rc e o instalador leem daqui.
    TAMASHI_VERSION="${PROJECT_VERSION}"
    TAMASHI_VERSION_MAJOR=${PROJECT_VERSION_MAJOR}
    TAMASHI_VERSION_MINOR=${PROJECT_VERSION_MINOR}
    TAMASHI_VERSION_PATCH=${PROJECT_VERSION_PATCH})
target_link_libraries(tamashi PRIVATE Qt6::Gui Qt6::GuiPrivate Qt6::Quick Qt6::Network user32 shell32 advapi32 crypt32 dwmapi ole32 oleaut32 propsys version dxva2 windowsapp powrprof setupapi cfgmgr32 iphlpapi shlwapi winmm wtsapi32 winsqlite3)

# config/*.json ficam ao lado do exe e recarregam sem reiniciar
add_custom_command(TARGET tamashi POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different
        ${CMAKE_SOURCE_DIR}/config $<TARGET_FILE_DIR:tamashi>/config
    # Ícone do app (assets/icon) ao lado do exe
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different
        ${CMAKE_SOURCE_DIR}/assets $<TARGET_FILE_DIR:tamashi>/assets
)

# Testes do núcleo dos hooks do Claude (console, só QtCore): build\claude_tests.exe
qt_add_executable(claude_tests tests/claude/claude_test.cpp src/claude/hookevent.cpp src/claude/hookevent.h
    src/claude/contextusage.cpp src/claude/contextusage.h
    src/claude/sessiontracker.cpp src/claude/sessiontracker.h
    src/claude/hookinstaller.cpp src/claude/hookinstaller.h
    src/claude/holdpolicy.cpp src/claude/holdpolicy.h
    src/claude/oauthrefresh.cpp src/claude/oauthrefresh.h)
target_include_directories(claude_tests PRIVATE src)
target_link_libraries(claude_tests PRIVATE Qt6::Core)

# Testes do núcleo das docks (console, só QtCore): build\docks_tests.exe
qt_add_executable(docks_tests tests/docks/docks_test.cpp src/windows/dockcore.cpp src/windows/dockcore.h)
target_include_directories(docks_tests PRIVATE src)
target_link_libraries(docks_tests PRIVATE Qt6::Core)

# Testes do núcleo dos presets (console, só QtCore): build\presets_tests.exe
qt_add_executable(presets_tests tests/presets/presets_test.cpp src/config/presetcore.cpp src/config/presetcore.h)
target_include_directories(presets_tests PRIVATE src)
target_link_libraries(presets_tests PRIVATE Qt6::Core)

# Ponte dos hooks do Claude Code (console, sem Gui): build\tamashi-hook.exe
qt_add_executable(tamashi-hook src/claude/hookclient.cpp src/claude/ancestors.cpp src/claude/ancestors.h)
target_include_directories(tamashi-hook PRIVATE src/claude)
target_compile_definitions(tamashi-hook PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN)
target_link_libraries(tamashi-hook PRIVATE Qt6::Core Qt6::Network)
