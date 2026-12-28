macro(ParaCL_configure_linker project_name)
  set(ParaCL_USER_LINKER_OPTION
    "DEFAULT"
      CACHE STRING "Linker to be used")
    set(ParaCL_USER_LINKER_OPTION_VALUES "DEFAULT" "SYSTEM" "LLD" "GOLD" "BFD" "MOLD" "SOLD" "APPLE_CLASSIC" "MSVC")
  set_property(CACHE ParaCL_USER_LINKER_OPTION PROPERTY STRINGS ${ParaCL_USER_LINKER_OPTION_VALUES})
  list(
    FIND
    ParaCL_USER_LINKER_OPTION_VALUES
    ${ParaCL_USER_LINKER_OPTION}
    ParaCL_USER_LINKER_OPTION_INDEX)

  if(${ParaCL_USER_LINKER_OPTION_INDEX} EQUAL -1)
    message(
      STATUS
        "Using custom linker: '${ParaCL_USER_LINKER_OPTION}', explicitly supported entries are ${ParaCL_USER_LINKER_OPTION_VALUES}")
  endif()

  set_target_properties(${project_name} PROPERTIES LINKER_TYPE "${ParaCL_USER_LINKER_OPTION}")
endmacro()
