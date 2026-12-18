#!/usr/bin/env bash

# SPDX-License-Identifier: MIT
# SPDX-FileCopyrightText: 2026 ENDChill

# These lines are used by chemability for checking commands/builtins availability https://github.com/endchill/chemability
#CHEMA_OPT mandb;For updating man database
#CHEMA_OPT_BLT chmod;Builtin replacement for system chmod, rm;Builtin replacement for system rm, mkdir;Builtin replacement for system mkdir
#CHEMA_CMD_apt_install awk, inotify-tools, lsp-plugins-lv2, pipewire, socat, sox, wireplumber
#CHEMA_CMD_dnf_install awk, inotify-tools, lsp-plugins-lv2, pipewire, socat, sox, wireplumber
#CHEMA_CMD_paru_-S_--needed_--noconfirm awk, inotify-tools, lsp-plugins-lv2, pipewire, socat, sox, wireplumber
#CHEMA_END

# make debug mode 'bash -x|set -x' message pretty
# shellcheck disable=SC2154
PS4=""
# function_name > nested_function_name >
PS4+=$'$(if [[ -n "${FUNCNAME:-}" ]]; then for ((i = ${#FUNCNAME[@]} - 2; i >= 0; --i)); do echo -en "\\033[35m${FUNCNAME[$i]}\\033[0m"; if [[ "$i" -ne 0 ]]; then echo -n " > "; fi; done; echo ": "; fi)'
# previous command exit code
PS4+='\033[31m$?\033[0m: '
# command line number
PS4+='\033[33m$LINENO\033[0m: '

set -eu -o pipefail
shopt -s dotglob


if [ "${CLICOLOR_FORCE:-}" = 1 ] || { [ "${CLICOLOR:-}" = 1 ] && [ -t 1 ]; }; then
    RESET="$(printf '\033[0m')"
    BOLD="$(printf '\033[1m')"
    RED="$(printf '\033[31m')"
    GREEN="$(printf '\033[32m')"
    YELLOW="$(printf '\033[33m')"
    BLUE="$(printf '\033[34m')"
    MAGENTA="$(printf '\033[35m')"
    CYAN="$(printf '\033[36m')"
    GRAY="$(printf '\033[37m')"
else
    RESET=""
    BOLD=""
    RED=""
    GREEN=""
    YELLOW=""
    BLUE=""
    MAGENTA=""
    CYAN=""
    GRAY=""
fi


[[ "$EUID" -eq 0 ]] && { printf 'Do %bNOT%b run this script as root\n' "$RED" "$RESET" >&2; exit 1; }


# realpath in pure bash for only files
_realpath() {
    local dir base
    local target="$1"

    if [[ "$target" == */* ]]; then
        dir=${target%/*}
        base=${target##*/}
    else
        dir=.
        base=$target
    fi

    (cd -P -- "${dir:-/}" && printf '%s/%s\n' "$(pwd -P)" "$base")
}

# only work on files
# _copy_from_root <relative_source> <destination_filepath>
_copy_from_root() {
    local relative_source="$1" destination="$2" is_return_code="${3:-}"
    local source="$installer_root_dirpath/$relative_source"

    if [[ ! -e "$destination" ]]; then
        cp "$source" "$destination"
        printf '%bCopied%b %b%s%b to %b%s%b\n' "$GREEN" "$RESET" "$GRAY" "$destination" "$RESET" "$BOLD" "$relative_source" "$RESET"
        [[ "$is_return_code" == true ]] && return 0
    else
        printf '%b%s%b file already exists\n' "$BOLD" "$destination" "$RESET"
        printf 'Do you want to overwrite it? [%by%b/%bN%b] ' "$GREEN" "$RESET" "$RED" "$RESET"
        read -r answer
        if [[ "$answer" =~ ^[Yy]$ ]] ; then
            rm -r "$destination"
            cp "$source" "$destination"
            printf '%bOverwrote%b %b%s%b with %b%s%b\n' "$YELLOW" "$RESET" "$GRAY" "$destination" "$RESET" "$BOLD" "$relative_source" "$RESET"
            [[ "$is_return_code" == true ]] && return 0
        fi
    fi

    [[ "$is_return_code" == true ]] && return 1
    return 0
}

# _delete <target>
_delete() {
    local target="$1"

    if [[ -e "$target" ]]; then
        rm -r "$target"
        printf '%bRemoved%b %b%s%b\n' "$RED" "$RESET" "$BOLD" "$target" "$RESET"
    fi
}


_main() {
    installer_filepath="${BASH_SOURCE[0]}"
    name="$(_realpath "$installer_filepath")"
    installer_root_dirpath="${name%/*}"
    name="${installer_root_dirpath##*/}"
    builtins=("mkdir" "rm")

    for builtin in "${builtins[@]}";do
        if ! enable -f "$builtin" "$builtin" 2>/dev/null && command -v "$builtin" &>/dev/null; then
            printf $'Warning failed to load \'%b%s%b\' builtin, falling back to \'%b%s%b\' binary\n' "$GRAY" "$builtin" "$RESET" "$MAGENTA" "$builtin" "$RESET" >&2
        fi
    done


    default_shell="${SHELL##*/}"
    [[ -z "${HOME:-}" ]] && HOME=~

    user_config_dirpath="${XDG_CONFIG_HOME:-"$HOME/.config"}"
    user_data_dirpath="${XDG_DATA_HOME:-"$HOME/.local/share"}"
    user_bin_dirpath="$HOME/.local/bin"

    config_dirpath="$user_config_dirpath/$name"
    data_dirpath="$user_data_dirpath/$name"

    systemd_units_dirpath="$user_config_dirpath/systemd/user"
    man_page_dirpath="$user_data_dirpath/man"

    bash_completion_dirpath="$user_data_dirpath/bash-completion/completions"
    zsh_completion_dirpath="$user_data_dirpath/zsh/completions"
    omz_plugin_dirpath="${ZSH_CUSTOM:-"$HOME/.oh-my-zsh/custom"}/plugins/pw-loudcomp"
    fish_completion_dirpath="$user_config_dirpath/fish/completions"


    trap "printf '\nOperation cancelled\n'; exit 130" INT
    trap "printf '\nOperation terminated\n'; exit 143" TERM

    while :; do
        printf \
'(%bI%b)nstall pw-loudcomp
(%bu%b)ninstall pw-loudcomp
(%bq%b)uit installer
Option: ' \
"$GREEN" "$RESET" "$RED" "$RESET" "$YELLOW" "$RESET"
        read -r answer

        if [[ -e "/run/systemd/system" ]]; then
            init_system="systemd"
        # elif [[ -e "/run/openrc" ]]; then
        #     init_system="openrc"
        # elif [[ -e "/run/runit" ]]; then
        #     init_system="runit"
        # elif [[ -e "/etc/dinit.d" ]]; then
        #     init_system="dinit"
        # elif [[ -e "/run/s6" ]]; then
        #     init_system="s6"
        # elif [[ -e "/etc/rc.d" ]]; then
        #     init_system="freebsd_rc"
        else
            init_system="unsupported"
            printf 'Warning unsupported init system, there is no support for your init system sorry :(\n' 2>/dev/null
        fi

        case "$default_shell" in
            "bash")
                shell_filepath="$HOME/.bashrc"
            ;;
            "zsh")
                shell_filepath="$HOME/.zshrc"
            ;;
            "fish")
                shell_filepath="$user_config_dirpath/fish/config.fish"
            ;;
            *)
                shell_filepath="$HOME/.profile"
                printf 'Warning unsupported shell, fallback to %b%s%b\n' "$BOLD" "$shell_filepath" "$RESET" 2>/dev/null
            ;;
        esac

        case "${answer,,}" in
            ""|"i")
                # printf '[%binfo%b] running chemability' "$BLUE" "$RESET"
                # "${BASH_SOURCE[0]%/*}/chemability" "${BASH_SOURCE[0]%/*}/pw-loudcomp" "${BASH_SOURCE[0]%/*}/installer.sh"

                [[ ! -d "$user_bin_dirpath"      ]] && mkdir -p "$user_bin_dirpath"
                [[ ! -d "$man_page_dirpath/man1" ]] && mkdir -p "$man_page_dirpath/man1"
                [[ ! -d "$man_page_dirpath/man5" ]] && mkdir -p "$man_page_dirpath/man5"


                if [[ -n "${shell_filepath:-}" ]] && [[ "$PATH" != *"$user_bin_dirpath"* ]]; then
                    printf '%b%s%b not found in %bPATH%b. Do you want to add it to %b%s%b (%b%s%b)? [%bY%b/%bn%b] ' "$BLUE" "$user_bin_dirpath" "$RESET" "$CYAN" "$RESET" "$MAGENTA" "$default_shell" "$RESET" "$BOLD" "$shell_filepath" "$RESET" "$GREEN" "$RESET" "$RED" "$RESET"
                    read -r answer

                    if [[ "$answer" =~ ^[Nn]$ ]]; then
                        printf 'OK\n'
                    else
                        [[ "${is_added_to_shell:-}" != true ]] && printf '\n# These lines have been added by pw-loudcomp installer\n' >> "$shell_filepath"

                        if [[ "$default_shell" == "fish" ]]; then
                            printf 'fish_add_path -g ~/.local/bin\n' >> "$shell_filepath"
                        else
                            # shellcheck disable=SC2016
                            printf 'export PATH=~/.local/bin:"$PATH"\n' >> "$shell_filepath"
                        fi

                        is_added_to_shell=true

                        printf '%bAdded%b %b%s%b to %bPATH%b\n' "$GREEN" "$RESET" "$BLUE" "$user_bin_dirpath" "$RESET" "$CYAN" "$RESET"
                    fi
                fi

                if [[ -n "${shell_filepath:-}" ]] && [[ "${MANPATH:-}" != *"$man_page_dirpath"* ]]; then
                    printf '%b%s%b not found in %bMANPATH%b. Do you want to add it to %b%s%b (%b%s%b)? [%bY%b/%bn%b] ' "$BLUE" "$man_page_dirpath" "$RESET" "$CYAN" "$RESET" "$MAGENTA" "$default_shell" "$RESET" "$BOLD" "$shell_filepath" "$RESET" "$GREEN" "$RESET" "$RED" "$RESET"
                    read -r answer

                    if [[ "$answer" =~ ^[Nn]$ ]]; then
                        printf 'OK\n'
                    else
                        [[ "${is_added_to_shell:-}" != true ]] && printf '\n# These lines have been added by pw-loudcomp installer\n' >> "$shell_filepath"

                        if [[ "$default_shell" == "fish" ]]; then
                            # shellcheck disable=SC2016
                            printf '%s\n' \
                                'set -q XDG_DATA_HOME; or set -l XDG_DATA_HOME ~/.local/share' \
                                'set -gx MANPATH $XDG_DATA_HOME/man "$MANPATH"' \
                            >> "$shell_filepath"
                        else
                            # shellcheck disable=SC2016
                            printf 'export MANPATH="${XDG_DATA_HOME:-"$HOME/.local/share"}/man:$MANPATH"\n' >> "$shell_filepath"
                        fi

                        is_added_to_shell=true

                        printf '%bAdded%b %b%s%b to %bPATH%b\n' "$GREEN" "$RESET" "$BLUE" "$man_page_dirpath" "$RESET" "$CYAN" "$RESET"
                    fi
                fi


                if [[ "${is_added_to_shell:-}" == true ]]; then
                    if [[ "$shell_filepath" == "$HOME/.profile" ]]; then
                        printf 'A shell restart may be needed\n'
                    else
                        printf 'You may need to reopen your terminal\n'
                    fi
                fi

                _copy_from_root "pw-loudcomp" "$user_bin_dirpath/pw-loudcomp"
                chmod +x "$user_bin_dirpath/pw-loudcomp" # not needed, but just in case

                if command -v mandb &>/dev/null; then
                    _copy_from_root "man_pages/pw-loudcomp.1" "$man_page_dirpath/man1/pw-loudcomp.1" true && update_man_database=true || :
                    _copy_from_root "man_pages/pw-loudcomp.5" "$man_page_dirpath/man5/pw-loudcomp.5" true && update_man_database=true || :

                    if [[ -n "${update_man_database:-}" ]]; then
                        mandb --quiet --user-db
                        printf '[%bUpdated%b] mandb user-space database\n' "$BLUE" "$RESET"
                    fi
                fi

                if [[ "$init_system" == "systemd" ]]; then
                    [[ ! -d "$systemd_units_dirpath" ]] && mkdir -p "$systemd_units_dirpath"
                    _copy_from_root "systemd/pw-loudcompd.service"        "$systemd_units_dirpath/pw-loudcompd.service"
                    _copy_from_root "systemd/pw-loudcomp-socket@.service" "$systemd_units_dirpath/pw-loudcomp-socket@.service"
                    _copy_from_root "systemd/pw-loudcomp-socket.socket"   "$systemd_units_dirpath/pw-loudcomp-socket.socket"
                fi


                if [[ "$init_system" == "systemd" ]]; then
                    printf 'Do you want to %benable%b systemd pw-loudcomp service and socket? [%bY%b/%bn%b] ' "$BOLD" "$RESET" "$GREEN" "$RESET" "$RED" "$RESET"
                    read -r answer

                    if [[ "$answer" =~ ^[Nn]$ ]]; then
                        printf 'OK\n'
                    else
                        systemctl --user daemon-reload

                        [[ -e "$systemd_units_dirpath/pw-loudcompd.service"      ]] && systemctl --user enable pw-loudcompd.service      &>/dev/null
                        [[ -e "$systemd_units_dirpath/pw-loudcomp-socket.socket" ]] && systemctl --user enable pw-loudcomp-socket.socket &>/dev/null

                        printf $'Run \'%bsystemctl --user start pw-loudcompd.service%b\' to start pw-loudcomp\n' "$MAGENTA" "$RESET"
                    fi
                fi


                if [[ -n "${shell_filepath:-}" ]] && [[ "$shell_filepath" != "sh" ]]; then
                    if [[ "$default_shell" == "bash" ]]; then
                        if [[ -e "/usr/share/bash-completion/completions-core" ]]; then
                            completion_method="bash-completion"
                        else
                            completion_method="bash"
                        fi
                    elif [[ "$default_shell" == "zsh" ]]; then
                        if [[ -e "$HOME/.oh-my-zsh/oh-my-zsh.sh" ]]; then
                            completion_method="oh-my-zsh"
                        else
                            completion_method="zsh"
                        fi
                    elif [[ "$default_shell" == "fish" ]]; then
                        completion_method="fish"
                    fi


                    if [[ -e "$data_dirpath/.skip_${completion_method}_completion" ]]; then
                        printf '[%bSkipped%b] shell completion for %b%s%b, already enabled\n' "$BLUE" "$RESET" "$YELLOW" "$completion_method" "$RESET"
                    else
                        printf 'Do you want to enable completions for %b%s%b? [%bY%b/%bn%b] ' "$YELLOW" "$completion_method" "$RESET" "$GREEN" "$RESET" "$RED" "$RESET"
                        read -r answer

                        if [[ "$answer" =~ ^[Nn]$ ]]; then
                            printf 'OK\n'
                        else
                            case "$completion_method" in
                                "bash-completion")
                                    [[ ! -d "$bash_completion_dirpath" ]] && mkdir -p "$bash_completion_dirpath"
                                    printf 'source <(pw-loudcomp _bash_completion)\n' > "$bash_completion_dirpath/pw-loudcomp.bash"
                                ;;
                                "bash")
                                    [[ "${is_added_to_shell:-}" != true ]] && printf '\n# These lines have been added by pw-loudcomp installer\n' >> "$shell_filepath"
                                    printf 'source <(pw-loudcomp _bash_completion)\n' >> "$shell_filepath"
                                ;;
                                "oh-my-zsh")
                                    [[ ! -d "$omz_plugin_dirpath" ]] && mkdir -p "$omz_plugin_dirpath"
                                    printf 'source <(pw-loudcomp _zsh_completion)\n' > "$omz_plugin_dirpath/pw-loudcomp.plugin.zsh"
                                    zsh -c 'source "$HOME/.zshrc"; omz plugin enable pw-loudcomp'
                                    rm -f ~/.zcompdump*
                                ;;
                                "zsh")
                                    [[ ! -d "$zsh_completion_dirpath" ]] && mkdir -p "$zsh_completion_dirpath"
                                    [[ "${is_added_to_shell:-}" != true ]] && printf '\n# These lines have been added by pw-loudcomp installer\n' >> "$shell_filepath"
                                    # shellcheck disable=SC2016
                                    printf '%s\n' \
                                        'fpath=("${XDG_DATA_HOME:-"$HOME/.local/share"}/zsh/completions" "${fpath[@]}")' \
                                        'autoload -Uz compinit' \
                                        'compinit' \
                                    >> "$shell_filepath"
                                    printf '%s\n' \
                                        '#compdef pw-loudcomp' \
                                        'source <(pw-loudcomp _zsh_completion)' \
                                        '_pw-loudcomp "$@"' \
                                    > "$zsh_completion_dirpath/_pw-loudcomp"
                                ;;
                                "fish")
                                    [[ ! -d "$fish_completion_dirpath" ]] && mkdir -p "$fish_completion_dirpath"
                                    printf 'source (pw-loudcomp _fish_completion | psub)\n' > "$fish_completion_dirpath/pw-loudcomp.fish"
                                ;;
                            esac

                            printf '' > "$data_dirpath/.skip_${completion_method}_completion"
                            is_added_to_shell=true
                        fi
                    fi
                fi

                return 0
            ;;
            "u")
                printf 'Are your sure you want to %buninstall%b %bpw-loudcomp%b? [%by%b/%bN%b] ' "$RED" "$RESET" "$BOLD" "$RESET" "$GREEN" "$RESET" "$RED" "$RESET"
                read -r answer

                if [[ "$answer" =~ ^[Yy]$ ]]; then
                    systemctl --user is-active pw-loudcompd.service      --quiet && systemctl --user stop pw-loudcompd.service
                    systemctl --user is-active pw-loudcomp-socket.socket --quiet && systemctl --user stop pw-loudcomp-socket.socket

                    systemctl --user is-enabled pw-loudcompd.service      --quiet && systemctl --user disable pw-loudcompd.service      &>/dev/null
                    systemctl --user is-enabled pw-loudcomp-socket.socket --quiet && systemctl --user disable pw-loudcomp-socket.socket &>/dev/null

                    _delete "$user_bin_dirpath/pw-loudcomp"
                    _delete "$man_page_dirpath/man1/pw-loudcomp.1"
                    _delete "$man_page_dirpath/man5/pw-loudcomp.5"

                    if [[ "$init_system" == "systemd" ]]; then
                        _delete "$systemd_units_dirpath/pw-loudcompd.service"
                        _delete "$systemd_units_dirpath/pw-loudcomp-socket@.service"
                        _delete "$systemd_units_dirpath/pw-loudcomp-socket.socket"
                    fi

                    for file in "$data_dirpath"/.*; do
                        for completion_method in bash-completion bash oh-my-zsh zsh fish; do
                            if [[ "$file" == "$data_dirpath/.skip_${completion_method}_completion" ]]; then
                                rm "$file"

                                case "$completion_method" in
                                    "bash-completion")
                                        _delete "$bash_completion_dirpath/pw-loudcomp.bash"
                                    ;;
                                    "bash")
                                        shell_filepath_tmp=""
                                        while IFS= read -r line || [[ -n "$line" ]]; do
                                            if [[ "$line" != "source <(pw-loudcomp _bash_completion)" ]]; then
                                                shell_filepath_tmp+="$line"$'\n'
                                            fi
                                        done < "$shell_filepath"
                                        printf '%s' "$shell_filepath_tmp" > "$shell_filepath"
                                    ;;
                                    "oh-my-zsh")
                                        zsh -c 'source "$HOME/.zshrc"; omz plugin disable pw-loudcomp'
                                        _delete "$omz_plugin_dirpath/pw-loudcomp.plugin.zsh"
                                        rm -f ~/.zcompdump*
                                    ;;
                                    "zsh")
                                        _delete "$zsh_completion_dirpath/_pw-loudcomp"
                                    ;;
                                    "fish")
                                        _delete "$fish_completion_dirpath/pw-loudcomp.fish"
                                    ;;
                                esac
                            fi
                        done
                    done

                    printf 'Do you want also to delete configuration files? [%by%b/%bN%b] ' "$GREEN" "$RESET" "$RED" "$RESET"
                    read -r answer
                    if [[ "$answer" =~ ^[Yy]$ ]] ; then
                        _delete "$config_dirpath/settings.env"
                        _delete "$data_dirpath"
                    fi
                else
                    printf 'OK\n'
                fi

                return 0
            ;;
            "q")
                printf 'Bye!\n'
                return 0
            ;;
            *)
                printf '%b%s%b not found\n' "$RED" "$answer" "$RESET"
                continue
            ;;
        esac
    done
}

_main "$@"
exit "$?"
