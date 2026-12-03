@echo off
chcp 65001 >nul
set "JAVA_HOME=D:\dev\jdk\jdk-17.0.21+9"
set "ANDROID_HOME=D:\dev\android-sdk"
set "ANDROID_SDK_ROOT=D:\dev\android-sdk"
set "GRADLE_USER_HOME=D:\dev\gradle"
set "PUB_HOSTED_URL=https://pub.flutter-io.cn"
set "FLUTTER_STORAGE_BASE_URL=https://storage.flutter-io.cn"
set "PATH=D:\dev\flutter\bin;D:\dev\android-sdk\platform-tools;D:\dev\jdk\jdk-17.0.21+9\bin;%PATH%"
cd /d F:\Harness\APPs\Lenscript_Flutter
echo BUILD_START %DATE% %TIME% > apk_task.log
call flutter build apk --debug >> apk_task.log 2>&1
echo BUILD_END exit=%ERRORLEVEL% %DATE% %TIME% >> apk_task.log
