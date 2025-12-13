include(AddFooModule)

if (NOT EXISTS "${CMAKE_CURRENT_SOURCE_DIR}/module_enum.json")
    message(WARNING "Wor:\n\tCan't find module enumeration file 'module_enum.json'.")
    return()
endif ()

file(READ "${CMAKE_CURRENT_SOURCE_DIR}/module_enum.json" ModuleEnum)
string(JSON Modules ERROR_VARIABLE Error GET ${ModuleEnum} "modules")

if (Error)
    message(WARNING "Wor:\n\tCan't find key 'modules' in module enumeration file 'module_enum.json'.")
    return()
endif ()

set_property(DIRECTORY
        APPEND
        PROPERTY CMAKE_CONFIGURE_DEPENDS "${CMAKE_CURRENT_SOURCE_DIR}/module_enum.json")

string(JSON ModulesCount LENGTH ${Modules})
math(EXPR ModulesCount "${ModulesCount} - 1")

foreach (ModuleIdx RANGE ${ModulesCount})
    string(JSON ModuleFolder GET ${Modules} ${ModuleIdx})
    add_foo_module("${CMAKE_CURRENT_SOURCE_DIR}/${ModuleFolder}")
endforeach ()
