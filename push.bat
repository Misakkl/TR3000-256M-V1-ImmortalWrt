@echo off
REM ============================================================
REM  推送本仓库到 GitHub（双击运行即可）
REM
REM  为什么需要这个脚本：这台机器的 schannel 有问题，
REM  git 默认的 http.sslBackend=schannel 会报
REM    SEC_E_NO_CREDENTIALS (0x8009030e)
REM  必须显式指定 -c http.sslBackend=openssl 才能联网。
REM  这个开关只对本次命令生效，不改全局配置。
REM ============================================================

setlocal
cd /d "%~dp0"

set GIT="C:\Program Files\Git\cmd\git.exe"

echo.
echo [1/3] 检查本地提交...
%GIT% -c http.sslBackend=openssl log --oneline -3
if errorlevel 1 goto :fail

echo.
echo [2/3] 检查是否有未提交改动...
%GIT% -c http.sslBackend=openssl status --short
echo   (以上为空表示干净)

echo.
echo [3/3] 开始推送...
echo   如果弹出登录窗口：
echo     Username = Misakkl
echo     Password = 粘贴你的 PAT（ghp_ 开头），不是账号密码
echo.
%GIT% -c http.sslBackend=openssl push origin main
if errorlevel 1 goto :fail

echo.
echo ============================================================
echo  推送成功
echo ============================================================
echo.
echo 接下来去 GitHub 手动触发编译：
echo   https://github.com/Misakkl/TR3000-256M-V1-ImmortalWrt/actions
echo.
pause
exit /b 0

:fail
echo.
echo ============================================================
echo  失败。常见原因：
echo   1. 没填 PAT，或 PAT 没勾 workflow 权限
echo      （改动涉及 .github/workflows/ 时必须勾 workflow，否则会被拒）
echo   2. 网络问题，重试一次
echo ============================================================
pause
exit /b 1
