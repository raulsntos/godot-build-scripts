#!/bin/bash

set -e

# Config

export TERM=xterm
export DISPLAY=:0
export PATH="${GODOT_SDK_LINUX_X86_64}/bin:${BASE_PATH}"

rm -rf godot-dotnet
mkdir godot-dotnet
cd godot-dotnet
tar xf ../godot-dotnet.tar.gz --strip-components=1

# TODO: Generating bindings from gdextension_interface.h requires clang to be installed.
dnf -y install --setopt=install_weak_deps=False clang

# .NET

if [ "${DOTNET}" == "1" ]; then
  echo "Building and generating .NET glue..."

  # TODO: Get rid of this when we fix all these trimming warnings in godot-dotnet.
  cat << EOF >> .editorconfig
# Disable trimming warnings because it spams the output too much.
dotnet_diagnostics.IL2111.severity = none
EOF

  prerelease_label="${GODOT_VERSION#*-}"
  version_prefix="${GODOT_VERSION%-*}"

  if [[ "$prerelease_label" == "$GODOT_VERSION" ]]; then
    prerelease_label=""
  fi

  # TODO: I'm too afraid of accidentally making stable releases, so this should prevent that. We can remove this when we're ready for a stable release.
  if [[ -z "$prerelease_label" ]]; then
    echo "YOU ARE NOT SUPPOSED TO MAKE A STABLE RELEASE WITH THIS"
    exit -1
  fi

  version_component_count=$(grep -o "\." <<< "$version_prefix" | wc -l)
  if [ "$version_component_count" -eq 0 ]; then
    version_prefix="${version_prefix}.0.0"
  elif [ "$version_component_count" -eq 1 ]; then
    version_prefix="${version_prefix}.0"
  fi

  if [[ -n "$prerelease_label" ]]; then
    if [[ "$prerelease_label" =~ ^dev ]]; then
      prerelease_label="${prerelease_label/dev/alpha}"
    fi

    prerelease_label=$(echo "$prerelease_label" | sed -E 's/([^0-9])([0-9])/\1.\2/g')
  fi

  echo "Building Godot .NET version ${version_prefix} (prerelease: '${prerelease_label}')"

  dotnet --info

  build_id="$(date +%Y%m%d).1"
  final_version_kind="release"
  if [[ -n "$prerelease_label" ]]; then
    final_version_kind="prerelease"
  fi

  rm -rf /root/dotnet-glue/*
  ./build.sh --productBuild --ci --warnAsError false \
    /p:GenerateGodotBindings=true \
    /p:VersionPrefix=${version_prefix} \
    /p:OfficialBuildId=${build_id} \
    /p:FinalVersionKind=${final_version_kind} \
    /p:PreReleaseVersionLabel=${prerelease_label}

  cp artifacts/packages/Release/Shipping/* /root/dotnet-glue
fi

echo ".NET glue generated successfully"
