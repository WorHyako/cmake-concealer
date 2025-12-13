#[[`collect_list(OutputList Path...)`
  Extracts an array from a JSON object at the specified path and appends all values to the output list.
  Expects external variable `ModuleConfig` with config JSON data.

  Arguments:
    OutputList - Name of the list variable to store the results.
    Path...    - One or more path segments (keys) used to navigate the JSON object.

  Example:
    collect_list(Sources "source files" "public")
]]#

function(collect_list OutputList)
    math(EXPR ArgLastIdx "${ARGC} - 1")
    foreach (ArgIdx RANGE 1 ${ArgLastIdx})
        list(APPEND JsonPath ${ARGV${ArgIdx}})
    endforeach ()

    string(JSON JsonObject ERROR_VARIABLE Error GET ${ModuleConfig} ${JsonPath})
    if (Error)
        return()
    endif ()

    string(JSON JsonLength LENGTH ${JsonObject})
    if (JsonLength LESS 1)
        return()
    endif ()

    math(EXPR JsonLength "${JsonLength} - 1")
    foreach (ListIdx RANGE ${JsonLength})
        string(JSON Value GET ${JsonObject} ${ListIdx})
        list(APPEND ${OutputList} ${Value})
    endforeach ()

    return(PROPAGATE ${OutputList})
endfunction()

#[[`operator_and(A B Out)`
  Performs the logical AND operation.

  Arguments:
    A   - Operand of the operation.
    B   - Operand of the operation.
    Out - Result of the operation.

  All arguments must be passed without expansion.
]]#
function(operator_and A B Out)
    if (${A} AND ${B})
        set(${Out} ON)
    else ()
        set(${Out} OFF)
    endif ()
    return(PROPAGATE ${Out})
endfunction()

#[[`add_foo_module(ModuleDir)`
  Adds a Foo module from the specified directory, configuring a target
  based on the `module_config.json` configuration file.

  Arguments:
    ModuleDir - Path to the module directory relative to CMAKE_CURRENT_SOURCE_DIR.
                The directory must contain a `module_config.json` file.

  Requirements for `module_config.json`:
    - Must contain a "name" field with the target library name.
    - Must contain an "include dirs" field with a list of include directories.
    - May contain additional fields (see the example in build_system.md).

  Behavior:
    - Marks the `module_config.json` file so that modifying it triggers a CMake reconfigure;
    - Creates a library target;
    - Configures include directories, dependencies, compile options, and definitions;
    - Creates a library alias in the form `Foo::{TargetName}`.

  Example:
    add_foo_module(core)
]]#
function(add_foo_module ModuleDir)
    if (NOT EXISTS "${ModuleDir}/module_config.json")
        message(WARNING "Wor:\n\tCan't find module config '${ModuleDir}/module_config.json'.")
        return()
    endif ()

    set_property(DIRECTORY
            APPEND
            PROPERTY CMAKE_CONFIGURE_DEPENDS "${ModuleDir}/module_config.json")

    file(READ "${ModuleDir}/module_config.json" ModuleConfig)

    # --------------- #
    #   Target name   #
    # --------------- #
    block(SCOPE_FOR VARIABLES PROPAGATE TargetName)
        string(JSON JsonTargetName ERROR_VARIABLE Error GET ${ModuleConfig} "name")
        if (Error)
            message(FATAL_ERROR "Wor:\n\tCan't find module name in '${ModuleDir}/module_config.json'.")
            return()
        endif ()
        set(TargetName ${JsonTargetName})
    endblock()

    # ---------------- #
    #   Source files   #
    # ---------------- #
    collect_list(Sources "source files")

    if (NOT Sources)
        set(InterfaceTarget ON)
    endif ()

    # ----------------------- #
    #   Include directories   #
    # ----------------------- #
    collect_list(PublicIncludeDirs "include dirs" "public")
    collect_list(PrivateIncludeDirs "include dirs" "private")

    # ---------------- #
    #   Dependencies   #
    # ---------------- #
    collect_list(PublicDeps "dependencies" "public")
    collect_list(PrivateDeps "dependencies" "private")

    # --------- #
    #   Flags   #
    # --------- #
    collect_list(PublicCompilerFlags "flags" "compiler" "public")
    collect_list(PrivateCompilerFlags "flags" "compiler" "private")
    collect_list(PublicLinkerFlags "flags" "linker" "public")
    collect_list(PrivateLinkerFlags "flags" "linker" "private")

    # --------------- #
    #   Definitions   #
    # --------------- #
    collect_list(PublicDefs "definitions" "public")
    collect_list(PrivateDefs "definitions" "private")

    # -------------- #
    #   Testsuites   #
    # -------------- #
    collect_list(TestsuiteSources "testsuites" "sources")
    collect_list(TestsuiteDeps "testsuites" "dependencies")

    # ------------------ #
    #   Target forming   #
    # ------------------ #
    if (InterfaceTarget)
        set(HasPrivateField OFF)
        operator_and(InterfaceTarget PrivateDeps HasPrivateField)
        operator_and(InterfaceTarget PrivateDefs HasPrivateField)
        operator_and(InterfaceTarget PrivateLinkerFlags HasPrivateField)
        operator_and(InterfaceTarget PrivateCompilerFlags HasPrivateField)
        operator_and(InterfaceTarget PrivateIncludeDirs HasPrivateField)
        if (HasPrivateField)
            message(WARNING "Wor:\t\nInterface module can't contain private fields")
        endif ()
    endif ()

    if (InterfaceTarget)
        add_library(${TargetName} INTERFACE)

        target_include_directories(${TargetName}
                INTERFACE
                $<LIST:TRANSFORM,${PublicIncludeDirs},PREPEND,${ModuleDir}/>)

        target_link_libraries(${TargetName}
                INTERFACE ${PublicDeps})

        target_link_options(${TargetName}
                INTERFACE ${PublicLinkerFlags})

        target_compile_options(${TargetName}
                INTERFACE ${PublicCompilerFlags})

        target_compile_definitions(${TargetName}
                INTERFACE ${PublicDefs})
    else ()
        add_library(${TargetName})

        target_include_directories(${TargetName}
                PUBLIC
                $<LIST:TRANSFORM,${PublicIncludeDirs},PREPEND,${ModuleDir}/>
                PRIVATE
                $<LIST:TRANSFORM,${PrivateIncludeDirs},PREPEND,${ModuleDir}/>)

        target_link_libraries(${TargetName}
                PUBLIC
                ${PublicDeps}
                PRIVATE
                ${PrivateDeps})

        target_link_options(${TargetName}
                PUBLIC
                ${PublicLinkerFlags}
                PRIVATE
                ${PrivateLinkerFlags})

        target_compile_options(${TargetName}
                PUBLIC
                ${PublicCompilerFlags}
                PRIVATE
                ${PrivateCompilerFlags})

        target_compile_definitions(${TargetName}
                PUBLIC
                ${PublicDefs}
                PRIVATE
                ${PrivateDefs})

        target_sources(${TargetName}
                PRIVATE
                $<LIST:TRANSFORM,${Sources},PREPEND,${ModuleDir}/>)
    endif ()

    add_library(Foo::${TargetName} ALIAS ${TargetName})

    # ----------------------- #
    #   Test target forming   #
    # ----------------------- #
    if (TestsuiteSources)
        set(TestTargetName "${TargetName}_test")

        add_executable(${TestTargetName})

        target_link_libraries(${TestTargetName}
                PRIVATE
                Catch2::Catch2
                Catch2::Catch2WithMain
                ${TestsuiteDeps}
                ${TargetName})

        target_sources(${TestTargetName}
                PRIVATE
                $<LIST:TRANSFORM,${TestsuiteSources},PREPEND,${ModuleDir}/testsuites/>)

        set_target_properties(${TestTargetName}
                PROPERTIES
                FOLDER "Tests")

        add_custom_command(TARGET ${TestTargetName}
                COMMENT "Run '${TestTargetName}'"
                POST_BUILD
                COMMAND ${TestTargetName})
    endif ()
endfunction()
