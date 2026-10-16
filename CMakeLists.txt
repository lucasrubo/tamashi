cmake_minimum_required(VERSION 3.21)
project(tamashi VERSION 0.1.18 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Gui Quick Network ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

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
    src/system/hardware.cpp src/system/hardware.h
    src/media/media.cpp src/media/media.h
    src/windows/jumplist.cpp src/windows/jumplist.h
    src/soul/soul_swarm.cpp src/soul/soul_swarm.h
    src/soul/soul_tint.cpp src/soul/soul_tint.h
    src/soul/soul_touch.cpp src/soul/soul_touch.h
    src/soul/soul_constants.h
)

qt_add_qml_module(tamashi
    URI Tamashi
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/IslandWindow.qml
        qml/Island.qml
        qml/AppsTab.qml
        qml/SearchTab.qml
        qml/ConfigTab.qml
        qml/CalendarTab.qml
        qml/TrayTab.qml
        qml/ControlsTab.qml
        qml/MediaCard.qml
        qml/PowerTab.qml
        qml/UpdateBar.qml
        qml/NotificationsTab.qml
        qml/IconTip.qml
        qml/AudioOrb.qml
        qml/AudioWave.qml
        qml/IslandBubble.qml
        qml/PinBubble.qml
        qml/ClaudeTab.qml
        qml/EdgeWidget.qml
        qml/SendMenu.qml
    SOURCES
        src/config/config.cpp src/config/config.h
        src/shell/shell.cpp src/shell/shell.h
        src/shell/pins.cpp src/shell/pins.h
        src/system/stats.cpp src/system/stats.h
        src/claude/claudeusage.cpp src/claude/claudeusage.h
        src/windows/windowlist.cpp src/windows/windowlist.h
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
        src/updater/supabase.h
        src/soul/soulitem.cpp src/soul/soulitem.h
)

qt_add_shaders(tamashi "shaders"
    PREFIX "/"
    FILES shaders/frame.frag shaders/soul.vert shaders/soul.frag shaders/orb.frag shaders/wave.frag shaders/rim.frag
)

target_include_directories(tamashi PRIVATE src src/claude src/config src/diag src/media src/notifications src/search src/shell src/soul src/system src/updater src/windows) # fatias: o registro QML inclui os headers pelo nome (<soulitem.h>)
target_compile_definitions(tamashi PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE
    # Versão vem só do project() acima: o exe, o .rc e o instalador leem daqui.
    TAMASHI_VERSION="${PROJECT_VERSION}"
    TAMASHI_VERSION_MAJOR=${PROJECT_VERSION_MAJOR}
    TAMASHI_VERSION_MINOR=${PROJECT_VERSION_MINOR}
    TAMASHI_VERSION_PATCH=${PROJECT_VERSION_PATCH})
target_link_libraries(tamashi PRIVATE Qt6::Gui Qt6::GuiPrivate Qt6::Quick Qt6::Network user32 shell32 advapi32 dwmapi ole32 propsys version dxva2 windowsapp powrprof setupapi cfgmgr32 iphlpapi shlwapi winmm wtsapi32 winsqlite3)

# config/*.json ficam ao lado do exe e recarregam sem reiniciar
add_custom_command(TARGET tamashi POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different
        ${CMAKE_SOURCE_DIR}/config $<TARGET_FILE_DIR:tamashi>/config
    # Ícone do app (assets/icon) ao lado do exe
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different
        ${CMAKE_SOURCE_DIR}/assets $<TARGET_FILE_DIR:tamashi>/assets
)
