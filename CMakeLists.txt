cmake_minimum_required(VERSION 3.21)
project(tamashi VERSION 0.1.15 LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.8 REQUIRED COMPONENTS Gui Quick Network ShaderTools)
qt_standard_project_setup(REQUIRES 6.8)

qt_add_executable(tamashi WIN32
    tamashi.rc
    src/main.cpp
    src/taskbar.cpp src/taskbar.h
    src/watchdog.cpp src/watchdog.h
    src/diag.cpp src/diag.h
    src/borders.cpp src/borders.h
    src/appwindows.cpp src/appwindows.h
    src/appiconprovider.cpp src/appiconprovider.h
    src/filesearch.cpp src/filesearch.h
    src/autostart.cpp src/autostart.h
    src/hardware.cpp src/hardware.h
    src/media.cpp src/media.h
    src/jumplist.cpp src/jumplist.h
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
    SOURCES
        src/config.cpp src/config.h
        src/shell.cpp src/shell.h
        src/windowlist.cpp src/windowlist.h
        src/appsearch.cpp src/appsearch.h
        src/trayhost.cpp src/trayhost.h
        src/controls.cpp src/controls.h
        src/mediaservice.cpp src/mediaservice.h
        src/audiolevel.cpp src/audiolevel.h
        src/notifications.cpp src/notifications.h
        src/power.cpp src/power.h
        src/updater.cpp src/updater.h
        src/feedback.cpp src/feedback.h
        src/keyboardlang.cpp src/keyboardlang.h
        src/supabase.h
        src/soul/soulitem.cpp src/soul/soulitem.h
)

qt_add_shaders(tamashi "shaders"
    PREFIX "/"
    FILES shaders/frame.frag shaders/soul.vert shaders/soul.frag shaders/orb.frag shaders/wave.frag
)

target_include_directories(tamashi PRIVATE src src/soul) # src/soul: o registro QML inclui <soulitem.h>
target_compile_definitions(tamashi PRIVATE NOMINMAX WIN32_LEAN_AND_MEAN UNICODE _UNICODE
    # Versão vem só do project() acima: o exe, o .rc e o instalador leem daqui.
    TAMASHI_VERSION="${PROJECT_VERSION}"
    TAMASHI_VERSION_MAJOR=${PROJECT_VERSION_MAJOR}
    TAMASHI_VERSION_MINOR=${PROJECT_VERSION_MINOR}
    TAMASHI_VERSION_PATCH=${PROJECT_VERSION_PATCH})
target_link_libraries(tamashi PRIVATE Qt6::Gui Qt6::GuiPrivate Qt6::Quick Qt6::Network user32 shell32 dwmapi ole32 propsys version dxva2 windowsapp powrprof setupapi cfgmgr32 iphlpapi shlwapi winmm wtsapi32 winsqlite3)

# config/*.json ficam ao lado do exe e recarregam sem reiniciar
add_custom_command(TARGET tamashi POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different
        ${CMAKE_SOURCE_DIR}/config $<TARGET_FILE_DIR:tamashi>/config
    # Ícone do app (assets/icon) ao lado do exe
    COMMAND ${CMAKE_COMMAND} -E copy_directory_if_different
        ${CMAKE_SOURCE_DIR}/assets $<TARGET_FILE_DIR:tamashi>/assets
)
