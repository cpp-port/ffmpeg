include("${CMAKE_CURRENT_LIST_DIR}/../../base/cmake/ExternalPort.cmake")
external_port_source(ffmpeg "${FFMPEG_SOURCE_DIR}" "${FFMPEG_URL}" "${archive_hash}" upstream_source)
find_program(ffmpeg_make make REQUIRED)

set(program_args --disable-programs --disable-avdevice --disable-avfilter)
set(components avutil swresample avcodec avformat swscale)
if(FFMPEG_BUILD_PROGRAMS)
    set(program_args --disable-ffplay)
    list(APPEND components avdevice avfilter)
endif()
if(NOT FFMPEG_NETWORK)
    set(network_arg --disable-network)
endif()
if(CMAKE_BUILD_TYPE STREQUAL "Debug")
    set(debug_args --enable-debug --disable-stripping)
else()
    set(debug_args --disable-debug)
endif()

set(architectures ${CMAKE_OSX_ARCHITECTURES})
list(SORT architectures)
foreach(architecture IN LISTS architectures)
    if(architecture STREQUAL "arm64")
        set(cpu aarch64)
    elseif(architecture STREQUAL "x86_64")
        set(cpu x86_64)
    else()
        message(FATAL_ERROR "Unsupported FFmpeg macOS architecture: ${architecture}")
    endif()
    set(sdk "${CMAKE_CURRENT_BINARY_DIR}/sdk-${architecture}")
    set(flags "-arch ${architecture}")
    if(CMAKE_OSX_DEPLOYMENT_TARGET)
        string(APPEND flags " -mmacosx-version-min=${CMAKE_OSX_DEPLOYMENT_TARGET}")
    endif()
    ExternalProject_Add(ffmpeg_${architecture}
        SOURCE_DIR "${upstream_source}"
        DOWNLOAD_COMMAND ""
        CONFIGURE_COMMAND /bin/sh "<SOURCE_DIR>/configure"
            "--prefix=${sdk}" "--sysroot=${CMAKE_OSX_SYSROOT}" "--cc=${CMAKE_C_COMPILER}" "--arch=${cpu}" --target-os=darwin --enable-cross-compile
            "--extra-cflags=${flags}" "--extra-ldflags=${flags} -Wl,-headerpad_max_install_names"
            --enable-shared --disable-static --disable-doc --disable-autodetect --disable-x86asm
            ${program_args} ${network_arg} ${debug_args} ${FFMPEG_EXTRA_CONFIGURE_ARGS}
        BUILD_COMMAND "${ffmpeg_make}" "-j${FFMPEG_JOBS}"
        INSTALL_COMMAND "${ffmpeg_make}" install
        LOG_CONFIGURE ON LOG_BUILD ON LOG_INSTALL ON LOG_OUTPUT_ON_FAILURE ON)
    list(APPEND slice_targets ffmpeg_${architecture})
    list(APPEND sdk_roots "${sdk}")
endforeach()

set(payload "${CMAKE_CURRENT_BINARY_DIR}/payload")
add_custom_target(ffmpeg_build ALL
    COMMAND "${CMAKE_COMMAND}" "-DPAYLOAD=${payload}" "-DSDK_ROOTS=${sdk_roots}"
        "-DCOMPONENTS=${components}" -P "${CMAKE_CURRENT_LIST_DIR}/../../base/cmake/StageMacOSSDK.cmake"
    DEPENDS ${slice_targets}
    VERBATIM)
foreach(component IN LISTS components)
    install(FILES "${payload}/lib${component}.dylib" DESTINATION binary)
    install(FILES "${payload}/lib${component}.dylib" DESTINATION library)
endforeach()
install(DIRECTORY "${payload}/include/" DESTINATION include)
