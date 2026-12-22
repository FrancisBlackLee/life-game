@echo off
rem Builds the Proto-Life native GDExtension.
rem Usage: native\build_windows.bat [path-to-godot-cpp]
setlocal
set ROOT=%~dp0..
set GODOT_CPP=%~1
if "%GODOT_CPP%"=="" set GODOT_CPP=D:\\library\\godot-cpp-master\\godot-cpp-master
if not exist "%GODOT_CPP%\bin\libgodot-cpp.windows.template_release.x86_64.lib" (
  echo godot-cpp release library not found under %GODOT_CPP%\bin 1>&2
  echo Build godot-cpp first: python -m SCons platform=windows arch=x86_64 api_version=4.7 target=template_release
  exit /b 1
)
call "C:\Program Files\Microsoft Visual Studio\18\Community\VC\Auxiliary\Build\vcvars64.bat" >nul
if errorlevel 1 exit /b 1
if not exist "%ROOT%\native\bin" mkdir "%ROOT%\native\bin"
if not exist "%ROOT%\native\build" mkdir "%ROOT%\native\build"
if not exist "%ROOT%\native\build\.gdignore" echo.>"%ROOT%\native\build\.gdignore"
cl /nologo /LD /O2 /std:c++17 /Zc:__cplusplus /EHsc /MT /DNDEBUG /DNOMINMAX /DTYPED_METHOD_BIND ^
  /I"%GODOT_CPP%\include" /I"%GODOT_CPP%\gen\include" ^
  "%ROOT%\native\src\proto_native.cpp" ^
  /Fe:"%ROOT%\native\bin\proto_native.windows.release.x86_64.dll" ^
  /Fo:"%ROOT%\native\build\proto_native.obj" ^
  /link /IMPLIB:"%ROOT%\native\build\proto_native.lib" /LIBPATH:"%GODOT_CPP%\bin" libgodot-cpp.windows.template_release.x86_64.lib
if errorlevel 1 exit /b 1
echo Built %ROOT%\native\bin\proto_native.windows.release.x86_64.dll
