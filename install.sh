#!/usr/bin/env bash
green='\033[0;32m'
red='\033[0;31m'
bred='\033[1;31m'
cyan='\033[0;36m'
grey='\033[2;37m'
reset="\033[0m"

SHPATH=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )

# Matches Ubuntu and its derivatives (Linux Mint, Pop!_OS, ...).
is_ubuntu () {
    grep -Eqs '^(ID|ID_LIKE)=.*ubuntu' /etc/os-release
}

install_dependencies_ubuntu () {
    echo -e "${grey}Installing dependencies with 'apt'...${reset}"
    sudo apt-get update

    # The theme needs an SDDM built with Qt6 and the QtQuick.Effects module.
    # Ubuntu 24.04 LTS and older provide neither.
    if ! LC_ALL=C apt-cache depends sddm 2>/dev/null | grep -q 'libqt6quick6' ||
        ! apt-cache show qml6-module-qtquick-effects &>/dev/null; then
        echo -e "\n${red}Your Ubuntu release does not provide SDDM with Qt6, which this theme requires.\nUbuntu 25.10 or newer with the 'universe' repository enabled is needed.${reset}\n"
        return 1
    fi

    sudo apt-get install sddm qt6-svg-plugins qt6-virtualkeyboard-plugin libqt6multimedia6 \
        qml6-module-qtquick-virtualkeyboard qml6-module-qtmultimedia qml6-module-qtquick-effects \
        qml6-module-qtquick-controls qml6-module-qtquick-layouts
}

install_dependencies () {
    if command -v pacman &>/dev/null; then
        echo -e "${grey}Installing dependencies with 'pacman'...${reset}"
        sudo pacman -S --needed sddm qt6-svg qt6-virtualkeyboard qt6-multimedia-ffmpeg
    elif command -v xbps-install &>/dev/null; then
        echo -e "${grey}Installing dependencies with 'xbps'...${reset}"
        sudo xbps-install sddm qt6-svg qt6-virtualkeyboard qt6-multimedia
    elif command -v dnf &>/dev/null; then
        echo -e "${grey}Installing dependencies with 'dnf'...${reset}"
        sudo dnf install sddm qt6-qtsvg qt6-qtvirtualkeyboard qt6-qtmultimedia
    elif command -v zypper &>/dev/null; then
        echo -e "${grey}Installing dependencies with 'zypper'...${reset}"
        sudo zypper install sddm-qt6 libQt6Svg6 qt6-virtualkeyboard qt6-virtualkeyboard-imports qt6-multimedia qt6-multimedia-imports
    else
        echo -e "\n${red}Could not install dependencies!\nDo it manually: ${cyan}https://github.com/uiriansan/SilentSDDM/wiki#dependencies${reset}\n"
        return 1
    fi
}

copy_files () {
    echo -e "${grey}Copying files from '${SHPATH}/' to '/usr/share/sddm/themes/silent/'...${reset}"
    sudo mkdir -p /usr/share/sddm/themes/silent
    sudo cp -rf "$SHPATH"/. /usr/share/sddm/themes/silent/
}

copy_fonts () {
    echo -e "${grey}Copying fonts to '/usr/share/fonts/'...${reset}"
    sudo cp -r /usr/share/sddm/themes/silent/fonts/{redhat,redhat-vf} /usr/share/fonts/
}

apply_theme () {
    echo -e "${grey}Editing '/etc/sddm.conf'...${reset}"
    if [[ -f /etc/sddm.conf ]]; then
        sudo cp -f /etc/sddm.conf /etc/sddm.conf.bkp
        echo -e "${green}Backup for SDDM config saved in '/etc/sddm.conf.bkp'${reset}"

        if grep -Pzq '\[Theme\]\nCurrent=' /etc/sddm.conf; then
            sudo sed -i '/^\[Theme\]$/{N;s/\(Current=\).*/\1silent/;}' /etc/sddm.conf
        else
            echo -e "\n[Theme]\nCurrent=silent" | sudo tee -a /etc/sddm.conf
        fi

        if ! grep -Pzq 'InputMethod=qtvirtualkeyboard' /etc/sddm.conf; then
            echo -e "\n[General]\nInputMethod=qtvirtualkeyboard" | sudo tee -a /etc/sddm.conf
        fi

        # "InputMethod" was supposed to automatically set "QT_IM_MODULE", but it doesn't, so we manually export it.
        if ! grep -Pzq 'GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard' /etc/sddm.conf; then
            echo -e "\n[General]\nGreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard" | sudo tee -a /etc/sddm.conf
        fi
    else
        echo -e "[Theme]\nCurrent=silent" | sudo tee -a /etc/sddm.conf
        echo -e "\n[General]\nInputMethod=qtvirtualkeyboard" | sudo tee -a /etc/sddm.conf
        echo -e "GreeterEnvironment=QML2_IMPORT_PATH=/usr/share/sddm/themes/silent/components/,QT_IM_MODULE=qtvirtualkeyboard" | sudo tee -a /etc/sddm.conf
    fi
}

# Checked first because Ubuntu also packages other tools named 'pacman', 'dnf' and 'zypper'.
if is_ubuntu; then
    # Applying the theme without its dependencies would break the login screen.
    if ! install_dependencies_ubuntu; then
        echo -e "${red}Theme was not installed.${reset}"
        exit 1
    fi
else
    install_dependencies
fi

copy_files &&
copy_fonts ;
apply_theme &&
echo -e "\n${green} Theme successfully installed!${reset}"

if is_ubuntu && [[ "$(cat /etc/X11/default-display-manager 2>/dev/null)" != "/usr/bin/sddm" ]]; then
    echo -e "\nSDDM is not your default display manager. Run ${cyan}'sudo dpkg-reconfigure sddm'${reset} to select it."
fi
