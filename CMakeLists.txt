cmake_minimum_required(VERSION 3.30)

list(APPEND CMAKE_MODULE_PATH "${CMAKE_CURRENT_SOURCE_DIR}/cmake")
include(CmakeFlags)

project(cmake-concealer
        VERSION 0.0.0
        LANGUAGES CXX)

add_subdirectory(libs)
