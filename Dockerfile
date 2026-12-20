FROM mcr.microsoft.com/dotnet/sdk:10.0-alpine AS build
ARG RID=win-x64
ARG MODES=standard
WORKDIR /src
COPY bypass-clm.sln .
COPY bypass-clm/bypass-clm.csproj bypass-clm/
RUN dotnet restore bypass-clm/bypass-clm.csproj -r $RID
COPY bypass-clm/ bypass-clm/

RUN <<EOF
#!/bin/sh
set -e
mkdir -p /out
[ "$MODES" = "all" ] && MODES="standard,slim,lite,dll"
for mode in $(echo "$MODES" | tr ',' ' '); do
  case $mode in
    standard)
      case "$RID" in *x64*) ;; *)
        echo "error: standard requires x64 (patches are x86-64 machine code)" >&2; exit 1 ;; esac
      dotnet publish bypass-clm/bypass-clm.csproj \
        -c Release -r "$RID" --no-restore -o /tmp/standard
      cp /tmp/standard/ConfigHost.exe /out/ 2>/dev/null \
        || cp /tmp/standard/ConfigHost /out/
      ;;
    slim)
      dotnet publish bypass-clm/bypass-clm.csproj \
        -c Release -r "$RID" --no-restore -o /tmp/slim \
        -p:DefineConstants=SLIM -p:AssemblyName=ConfigHost-slim
      cp /tmp/slim/ConfigHost-slim.exe /out/ 2>/dev/null \
        || cp /tmp/slim/ConfigHost-slim /out/
      ;;
    lite)
      case "$RID" in *x64*) ;; *)
        echo "error: lite requires x64 (patches are x86-64 machine code)" >&2; exit 1 ;; esac
      dotnet publish bypass-clm/bypass-clm.csproj \
        -c Release -r "$RID" --no-restore --self-contained false -o /tmp/lite \
        -p:PublishSingleFile=false -p:AssemblyName=ConfigHost-lite
      cp /tmp/lite/ConfigHost-lite.exe /tmp/lite/ConfigHost-lite.dll \
         /tmp/lite/ConfigHost-lite.deps.json \
         /tmp/lite/ConfigHost-lite.runtimeconfig.json /out/
      ;;
    dll)
      dotnet build bypass-clm/bypass-clm.csproj \
        -c Release --no-restore -o /tmp/dll \
        -p:DefineConstants=DLL -p:OutputType=Library
      cp /tmp/dll/ConfigHost.dll /out/
      ;;
  esac
done
EOF

FROM scratch
COPY --from=build /out/ /
