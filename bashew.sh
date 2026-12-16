#!/usr/bin/env bash
### ==============================================================================
### bashew: create new bash scripts and projects, based on template/script.sh
### bashew.sh is itself built on that template: everything below the "DO NOT MODIFY" marker line
### is identical to template/script.sh - change it there first, then copy it here.
### See template/script.sh for the quick reference of the library functions (IO:, Str:, Os:, Tool:)
### ==============================================================================

script_version="0.0.1" # if there is a VERSION.md in this script's folder, that will have priority over this version number
readonly script_author="peter@forret.com"
readonly script_created="2020-08-05"
readonly run_as_root=-1 # run_as_root: 0 = don't check anything / 1 = script MUST run as root / -1 = script MAY NOT run as root
readonly script_description="create new bash scripts and projects, with option parsing, .env loading and a function library"

function Option:config() {
  ### NAMING: lowercase name (help, force, name) = command line only, ignored in .env files
  ###         UPPERCASE name (QUIET, LOG_DIR) = can also be set in a .env file
  grep <<<"
#commented lines will be filtered
flag|h|help|show usage
flag|Q|QUIET|no output
flag|V|VERBOSE|also show debug messages
flag|f|force|do not ask for confirmation (always yes)
option|L|LOG_DIR|folder for log files |$HOME/log/$script_prefix
option|T|TMP_DIR|folder for temp files|/tmp/$script_prefix
option|n|name|name of new script or project
choice|1|action|action to perform|script,new,project,init,update,check,env,install
" -v -e '^#' -e '^\s*$'
}

#####################################################################
## Put your Script:main script here
#####################################################################

function Script:main() {
  IO:log "[$script_basename] $script_version started"
  execution_year=$(date "+%Y") # for the meta_year placeholder, Script:meta only sets execution_day

  Os:require "tput"
  Os:require "uname"
  Os:require "git"
  Os:require "awk"
  local model="script"

  case "${action,,}" in
  script | new)
    #TIP: use «$script_prefix script» to create a new stand-alone script (interactive)
    #TIP:> $script_prefix script
    #TIP: use «$script_prefix -f -n <name> script» to create a new script without questions
    #TIP:> $script_prefix -f -n ../list.sh script
    # shellcheck disable=SC2154
    if [[ -n "${name:-}" ]] && [[ ! "$name" == " " ]]; then
      IO:debug "Using [$name] as name"
      get_author_data "$name"
    else
      local random_name
      random_name="$(random_word)_$(random_word).sh"
      IO:debug "Using [$random_name] as name"
      get_author_data "./$random_name"
    fi
    # never overwrite an existing file, not even with --force (same rule as for 'project')
    [[ -e "$new_name" ]] && IO:fatal "File [$new_name] already exists, cannot create a new script there"
    IO:announce "Creating script $new_name ..."
    copy_and_replace "$script_install_folder/template/$model.sh" "$new_name"
    chmod +x "$new_name"
    echo "$new_name"
    ;;

  project)
    #TIP: use «$script_prefix project» to create a new bash script repo (interactive)
    #TIP:> $script_prefix project
    if [[ -n "${name:-}" ]] && [[ ! "$name" == " " ]]; then
      get_author_data "$name"
    else
      local random_name
      random_name="$(random_word)_$(random_word)"
      get_author_data "./$random_name"
    fi
    if [[ ! -d "$new_name" ]]; then
      IO:announce "Creating project $new_name ..."
      mkdir "$new_name"
      local template_folder="$script_install_folder/template"
      local file bfile new_file
      ## first do all files that can change
      for file in "$template_folder"/*.md "$template_folder/LICENSE" "$template_folder"/.gitignore "$template_folder"/.env.example; do
        bfile=$(basename "$file")
        ((QUIET)) || echo -n "$bfile "
        new_file="$new_name/$bfile"
        copy_and_replace "$file" "$new_file"
      done
      ((QUIET)) || echo -n "$clean_name.sh "
      copy_and_replace "$template_folder/$model.sh" "$new_name/$clean_name.sh"
      chmod +x "$new_name/$clean_name.sh"
      ## now the CI/CD files
      if [[ -f "$template_folder/bitbucket-pipelines.yml" ]]; then
        ((QUIET)) || echo -n "bitbucket-pipelines "
        cp "$template_folder/bitbucket-pipelines.yml" "$new_name/"
      fi
      if [[ -d "$template_folder/.github" ]]; then
        ((QUIET)) || echo -n ".github "
        cp -R "$template_folder/.github" "$new_name/.github"
      fi

      ((QUIET)) || echo " "
      if IO:confirm "Do you want to 'git init' the new project?"; then
        (pushd "$new_name" && git init && git add . && popd || return) >/dev/null 2>&1
      fi
      IO:success "next step: 'cd $new_name' and start scripting!"
    else
      IO:fatal "Folder [$new_name] already exists, cannot make a new project there"
    fi
    ;;

  init)
    #TIP: use «$script_prefix init» to initialize this repo as a new project (when generated from the 'bashew' template repo)
    #TIP:> $script_prefix init
    local repo_name
    repo_name=$(basename "$script_install_folder")
    [[ "$repo_name" == "bashew" ]] && IO:fatal "You can only run the '$script_basename init' of a *new* repo, derived from the bashew template on Github."
    [[ ! -d ".git" ]] && IO:fatal "You can only run '$script_basename init' in the root of your repo"
    [[ ! -d "template" ]] && IO:fatal "The 'template' folder seems to be missing, are you sure this repo is freshly cloned from pforret/bashew?"
    [[ ! -f "$script_install_folder/template/$model.sh" ]] && IO:fatal "$model.sh is not a valid template"
    new_name="$repo_name.sh"
    get_author_data "./$new_name"
    IO:announce "Creating script $new_name ..."
    local file bfile new_file
    for file in template/*.md template/LICENSE template/.gitignore template/.env.example; do
      bfile=$(basename "$file")
      ((QUIET)) || echo -n "$bfile "
      new_file="./$bfile"
      rm -f "$new_file"
      copy_and_replace "$file" "$new_file"
      git add "$new_file" # .env.example is new, and 'git commit -a' would skip it
    done
    copy_and_replace "$script_install_folder/template/$model.sh" "$new_name"
    chmod +x "$new_name"
    git add "$new_name"
    local alt_dir alt_base alt_name
    alt_dir=$(dirname "$new_name")
    alt_base=$(basename "$new_name" .sh)
    alt_name="$alt_dir/$alt_base"
    if [[ ! "$alt_name" == "$new_name" ]]; then
      # create a "do_this" alias for "do_this.sh"
      ln -s "$new_name" "$alt_name"
      git add "$alt_name"
    fi
    IO:announce "Now cleaning up unnecessary bashew files ..."
    delete_stuff template
    delete_stuff tests/disabled
    delete_stuff tests/test_bashew.sh
    delete_stuff tests/test_bashew_init.sh
    delete_stuff tests/test_functions.sh
    delete_stuff assets
    delete_stuff .tmp
    delete_stuff log
    delete_stuff doc
    delete_stuff docs
    delete_stuff mkdocs.yml
    delete_stuff CLAUDE.md
    # these 2 files are generic, but they point to the bashew repo and its author
    replace_in_file CONTRIBUTING.md "pforret/bashew" "$author_username/$clean_name"
    replace_in_file CODE_OF_CONDUCT.md "peter@forret.com" "$author_email"
    IO:debug "Delete script [bashew.sh] ..."
    (
      sleep 1
      rm -f bashew.sh bashew
    ) & # delete will happen after the script is finished
    IO:success "script $new_name created!"
    IO:success "now do: ${txtWarn}git commit -a -m 'after bashew init' && git push${txtReset}"
    IO:print "tip: install ${txtWarn}basher${txtReset} and ${txtWarn}pforret/setver${txtReset} for easy bash script version management"
    ;;

  check | env)
    ## leave this default action, it will make it easier to test your script
    #TIP: use «$script_prefix check» to check if this script is ready to execute and what values the options/flags are
    #TIP:> $script_prefix check
    #TIP: use «$script_prefix env» to generate an example .env file
    #TIP:> $script_prefix env > .env
    Script:check
    ;;

  update)
    ## leave this default action, it will make it easier to test your script
    #TIP: use «$script_prefix update» to update to the latest version
    #TIP:> $script_prefix update
    Script:git_pull
    ;;

  install)
    ## leave this default action, it will make it easier to install your script
    #TIP: use «$script_prefix install» to install dependencies and set up bash completion
    #TIP:> $script_prefix install
    Script:install
    ;;

  *)
    IO:fatal "action [$action] not recognized"
    ;;
  esac
  IO:log "[$script_basename] ended after $SECONDS secs"
  #TIP: >>> bash script created with «pforret/bashew»
  #TIP: >>> for bash development, also check out «pforret/setver» and «pforret/progressbar»
}

#####################################################################
## Put your helper scripts here
#####################################################################

function get_author_data() {
  # $1 = proposed script/project name

  ## always have something as author data
  local guess_fullname guess_username guess_email
  guess_fullname="$(whoami)"
  guess_username="$guess_fullname"
  guess_email="$guess_fullname@$(hostname)"

  # if there is prior data, use that
  [[ -n ${BASHEW_AUTHOR_FULLNAME:-} ]] && guess_fullname="$BASHEW_AUTHOR_FULLNAME"
  [[ -n ${BASHEW_AUTHOR_EMAIL:-} ]] && guess_email="$BASHEW_AUTHOR_EMAIL"
  [[ -n ${BASHEW_AUTHOR_USERNAME:-} ]] && guess_username="$BASHEW_AUTHOR_USERNAME"

  # if there is git config data, use that
  if [[ -n "$git_repo_root" ]]; then
    guess_fullname=$(git config user.name)
    guess_email=$(git config user.email)
    guess_username=$(git config remote.origin.url | cut -d: -f2)
    # git@github.com:pforret/bashew.git => pforret/bashew.git
    guess_username=$(dirname "$guess_username")
    # pforret/bashew.git => pforret
    guess_username=$(basename "$guess_username")
  fi

  if ((force)); then
    author_fullname="$guess_fullname"
    author_email="$guess_email"
    author_username="$guess_username"
    new_name="$1"
    clean_name=$(basename "$new_name" .sh)
    new_description="This is my script $clean_name"
  else
    IO:announce "1. first we need the information of the author"
    author_fullname=$(IO:question "Author full name        " "$guess_fullname")
    author_email=$(IO:question "Author email            " "$guess_email")
    author_username=$(IO:question "Author (github) username" "$guess_username")
    export BASHEW_AUTHOR_FULLNAME="$author_fullname"
    export BASHEW_AUTHOR_EMAIL="$author_email"
    export BASHEW_AUTHOR_USERNAME="$author_username"

    IO:announce "2. now we need the path and name of this new script/repo"
    new_name=$(IO:question "Script name" "$1")

    IO:announce "3. give some description of what the script should do"
    clean_name=$(basename "$new_name" .sh)
    new_description=$(IO:question "Script description" "This is my script $clean_name")
  fi
}

function copy_and_replace() {
  local input="$1"
  local output="$2"

  if [[ ! -f "$input" ]]; then
    return 0
  fi
  awk \
    -v author_fullname="$author_fullname" \
    -v author_username="$author_username" \
    -v author_email="$author_email" \
    -v package_name="$clean_name" \
    -v package_description="$new_description" \
    -v meta_today="$execution_day" \
    -v meta_year="$execution_year" \
    -v bashew_version="$script_version" \
    '{
    gsub(/author_name/,author_fullname);
    gsub(/author_username/,author_username);
    gsub(/author@email.com/,author_email);
    gsub(/package_name/,package_name);
    gsub(/package_description/,package_description);
    gsub(/meta_today/,meta_today);
    gsub(/meta_year/,meta_year);
    gsub(/bashew_version/,bashew_version);
    print;
    }' \
    <"$input" \
    >"$output"
}

function random_word() {
  (
    if aspell -v >/dev/null 2>&1; then
      aspell -d en dump master | aspell -l en expand
    elif [[ -f /usr/share/dict/words ]]; then
      # works on MacOS
      cat /usr/share/dict/words
    elif [[ -f /usr/dict/words ]]; then
      cat /usr/dict/words
    else
      printf 'zero,one,two,three,four,five,six,seven,eight,nine,ten,alfa,bravo,charlie,delta,echo,foxtrot,golf,hotel,india,juliet,kilo,lima,mike,november,oscar,papa,quebec,romeo,sierra,tango,uniform,victor,whiskey,xray,yankee,zulu%.0s' {1..3000} |
        tr ',' "\n"
    fi
  ) |
    awk 'length($1) > 2 && length($1) < 8 {print}' |
    grep -v "'" |
    grep -v " " |
    awk "NR == $RANDOM {print tolower(\$0)}"
}

function delete_stuff() {
  if [[ -d "$1" ]]; then
    IO:debug "Delete folder [$1]"
    rm -fr "$1"
  fi
  if [[ -f "$1" ]]; then
    IO:debug "Delete file [$1]"
    rm "$1"
  fi
}

function replace_in_file() {
  # $1 = file, $2 = literal text to find, $3 = replacement
  [[ -f "$1" ]] || return 0
  local temp_file="$1.tmp"
  awk -v find="$2" -v repl="$3" '
    {
      out = ""
      while ((pos = index($0, find)) > 0) {
        out = out substr($0, 1, pos - 1) repl
        $0 = substr($0, pos + length(find))
      }
      print out $0
    }' "$1" >"$temp_file" && mv "$temp_file" "$1"
}

#####################################################################
################### DO NOT MODIFY BELOW THIS LINE ###################
#####################################################################

action=""
error_prefix=""
git_repo_remote=""
git_repo_root=""
install_package=""
os_kernel=""
os_machine=""
os_name=""
os_version=""
script_basename=""
script_hash="?"
script_lines="?"
script_prefix=""
shell_brand=""
shell_version=""
temp_files=()

# set strict mode -  via http://redsymbol.net/articles/unofficial-bash-strict-mode/
# removed -e because it made basic [[ testing ]] difficult
set -uo pipefail
IFS=$'\n\t'
force=0
help=0

#to enable VERBOSE even before option parsing
VERBOSE=0
[[ $# -gt 0 ]] && [[ $1 == "-V" ]] && VERBOSE=1

#to enable QUIET even before option parsing
QUIET=0
[[ $# -gt 0 ]] && [[ $1 == "-Q" ]] && QUIET=1

txtReset=""
txtError=""
txtInfo=""
txtInfo=""
txtWarn=""
txtBold=""
txtItalic=""
txtUnderline=""

char_succes="OK "
char_fail="!! "
char_alert="?? "
char_wait="..."
info_icon="(i)"
config_icon="[c]"
clean_icon="[c]"
require_icon="[r]"

### stdIO:print/stderr output
function IO:initialize() {
  script_started_at="$(Tool:time)"
  IO:debug "script $script_basename started at $script_started_at"

  [[ "${BASH_SOURCE[0]:-}" != "${0}" ]] && sourced=1 || sourced=0
  [[ -t 1 ]] && piped=0 || piped=1 # detect if output is piped
  if [[ $piped -eq 0 && -n "$TERM" ]]; then
    txtReset=$(tput sgr0)
    txtError=$(tput setaf 160)
    txtInfo=$(tput setaf 2)
    txtWarn=$(tput setaf 214)
    txtBold=$(tput bold)
    txtItalic=$(tput sitm)
    txtUnderline=$(tput smul)
  fi

  [[ $(echo -e '\xe2\x82\xac') == '€' ]] && unicode=1 || unicode=0 # detect if unicode is supported
  if [[ $unicode -gt 0 ]]; then
    char_succes="✅"
    char_fail="⛔"
    char_alert="✴️"
    char_wait="⏳"
    info_icon="🌼"
    config_icon="🌱"
    clean_icon="🧽"
    require_icon="🔌"
  fi
  error_prefix="${txtError}>${txtReset}"
}

function IO:print() {
  ((QUIET)) && true || printf '%b\n' "$*"
}

function IO:debug() {
  ((VERBOSE)) && IO:print "${txtInfo}# $* ${txtReset}" >&2
  true
}

function IO:fatal() {
  # show an error message (always, also with -Q) and stop the script with exit code 1
  printf '%b\n' "${txtError}${char_fail} $script_basename${txtReset}: $*" >&2
  Os:beep
  Script:exit 1
}

function IO:die() {
  # alias of IO:fatal (exit code 1), kept for older scripts
  IO:fatal "$@"
}

function IO:stop() {
  # show a message (hidden by -Q) and stop the script WITHOUT error: exit code 0
  # e.g. [[ -f "$output" ]] && IO:stop "[$output] already exists - nothing to do"
  [[ -n "$*" ]] && IO:print "${txtInfo}${char_succes}${txtReset}  $*"
  Script:exit 0
}

function IO:alert() {
  # always shown, also with -Q
  printf '%b\n' "${txtWarn}${char_alert}${txtReset}: ${txtUnderline}$*${txtReset}" >&2
}

function IO:success() {
  IO:print "${txtInfo}${char_succes}${txtReset}  ${txtBold}$*${txtReset}"
}

function IO:announce() {
  IO:print "${txtInfo}${char_wait}${txtReset}  ${txtItalic}$*${txtReset}"
  sleep 1
}

function IO:progress() {
  ((QUIET)) || (
    local screen_width
    screen_width=$(tput cols 2>/dev/null || echo 80)
    local rest_of_line
    rest_of_line=$((screen_width - 5))

    if ((piped)); then
      IO:print "... $*" >&2
    else
      printf "... %-${rest_of_line}b\r" "$*                                             " >&2
    fi
  )
}

function IO:countdown() {
  local seconds=${1:-5}
  local message=${2:-Countdown :}
  local i

  if ((piped)); then
    IO:print "$message $seconds seconds"
  else
    for ((i = 0; i < "$seconds"; i++)); do
      IO:progress "${txtInfo}$message $((seconds - i)) seconds${txtReset}"
      sleep 1
    done
    IO:print "                         "
  fi
}

### interactive
function IO:confirm() {
  ((force)) && return 0
  read -r -p "$1 [y/N] " -n 1
  echo " "
  [[ $REPLY =~ ^[Yy]$ ]]
}

function IO:question() {
  local ANSWER
  local DEFAULT=${2:-}
  read -r -p "$1 ($DEFAULT) > " ANSWER
  [[ -z "$ANSWER" ]] && echo "$DEFAULT" || echo "$ANSWER"
}

function IO:log() {
  [[ -n "${log_file:-}" ]] && echo "$(date '+%H:%M:%S') | $*" >>"$log_file"
}

function Tool:calc() {
  awk "BEGIN {print $*} ; "
}

function Tool:round() {
  local number="${1}"
  local decimals="${2:-0}"

  awk "BEGIN {print sprintf( \"%.${decimals}f\" , $number )};"
}

function Tool:time() {
  if [[ $(command -v perl) ]]; then
    perl -MTime::HiRes=time -e 'printf "%f\n", time'
  elif [[ $(command -v php) ]]; then
    php -r 'printf("%f\n",microtime(true));'
  elif [[ $(command -v python) ]]; then
    python -c 'import time; print(time.time()) '
  elif [[ $(command -v python3) ]]; then
    python3 -c 'import time; print(time.time()) '
  elif [[ $(command -v node) ]]; then
    node -e 'console.log(+new Date() / 1000)'
  elif [[ $(command -v ruby) ]]; then
    ruby -e 'STDOUT.puts(Time.now.to_f)'
  else
    date '+%s.000'
  fi
}

function Tool:throughput() {
  local time_started="$1"
  [[ -z "$time_started" ]] && time_started="$script_started_at"
  local operations="${2:-1}"
  local name="${3:-operation}"

  local time_finished
  local duration
  local seconds
  time_finished="$(Tool:time)"
  duration="$(Tool:calc "$time_finished - $time_started")"
  seconds="$(Tool:round "$duration")"
  local ops
  if [[ "$operations" -gt 1 ]]; then
    if [[ $operations -gt $seconds ]]; then
      ops=$(Tool:calc "$operations / $duration")
      ops=$(Tool:round "$ops" 3)
      duration=$(Tool:round "$duration" 2)
      IO:print "$operations $name finished in $duration secs: $ops $name/sec"
    else
      ops=$(Tool:calc "$duration / $operations")
      ops=$(Tool:round "$ops" 3)
      duration=$(Tool:round "$duration" 2)
      IO:print "$operations $name finished in $duration secs: $ops sec/$name"
    fi
  else
    duration=$(Tool:round "$duration" 2)
    IO:print "$name finished in $duration secs"
  fi
}

function Tool:pick() {
  # pick one option from a list, interactively
  # usage: <<< "option1\noption2" Tool:pick [prompt] [other] [default] [timeout]
  #   input  : options as lines on stdin
  #   output : the chosen option on stdout (empty + return 1 when cancelled or no options)
  #   prompt : text shown with the list (default: "Pick one:")
  #   other  : when non-empty, an extra option with this label is added ("1" = "other: ...")
  #            choosing it lets the user type their own answer, which is returned instead
  #   default: returned when no choice can be made: on timeout, when force is set,
  #            or when there is no terminal to ask on (cron, CI, ...); defaults to the first option
  #   timeout: seconds to wait for a choice before returning the default (0 = wait forever)
  # uses fzf if available, otherwise gum, otherwise a bash-only numbered menu
  local prompt="${1:-Pick one:}"
  local other_option="${2:-}"
  local default="${3:-}"
  local timeout="${4:-0}"
  [[ "$other_option" == "1" ]] && other_option="other: ..."

  local -a options=()
  local line
  while IFS= read -r line; do
    [[ -n "$line" ]] && options+=("$line")
  done
  ((${#options[@]} == 0)) && return 1
  [[ -z "$default" ]] && default="${options[0]}"
  [[ -n "$other_option" ]] && options+=("$other_option")

  # non-interactive: forced, or no terminal to ask on -> use the default
  if ((force)) || ! Os:has_tty; then
    echo "$default"
    return 0
  fi

  local hint=""
  ((timeout > 0)) && hint=" (default '$default' after ${timeout}s)"
  local -a read_timeout=()
  ((timeout > 0)) && read_timeout=(-t "$timeout")

  local choice="" timed_out=0
  if [[ $(command -v fzf) ]]; then
    choice=$(printf '%s\n' "${options[@]}" | Tool:_pick_timeout "$timeout" fzf --height="~40%" --layout=reverse --header="$prompt$hint")
    [[ "$choice" == $'\a' ]] && timed_out=1
  elif [[ $(command -v gum) ]]; then
    choice=$(Tool:_pick_timeout "$timeout" gum choose --header="$prompt$hint" "${options[@]}")
    [[ "$choice" == $'\a' ]] && timed_out=1
  else
    # bash-only numbered menu (like 'select', but with timeout support)
    # stdin was used for the options, so read the answer from the terminal
    local reply i status
    for i in "${!options[@]}"; do
      printf '%2d) %s\n' "$((i + 1))" "${options[$i]}" >&2
    done
    while true; do
      IFS= read -r ${read_timeout[@]+"${read_timeout[@]}"} -p "$prompt$hint " reply </dev/tty
      status=$?
      ((status > 128)) && timed_out=1 && echo >&2 && break # timeout
      ((status > 0)) && break                             # ctrl-d / no input
      if [[ "$reply" =~ ^[0-9]+$ ]] && ((reply >= 1 && reply <= ${#options[@]})); then
        choice="${options[reply - 1]}"
        break
      fi
    done
  fi
  if ((timed_out)); then
    echo "$default"
    return 0
  fi
  if [[ -n "$other_option" && "$choice" == "$other_option" ]]; then
    # let the user type their own answer
    choice=""
    IFS= read -r ${read_timeout[@]+"${read_timeout[@]}"} -p "$prompt$hint " choice </dev/tty
    if (($? > 128)); then # timeout
      echo >&2
      echo "$default"
      return 0
    fi
    choice="$(Str:trim "$choice")"
  fi
  [[ -z "$choice" ]] && return 1
  echo "$choice"
}

function Tool:_pick_timeout() {
  # run an interactive picker (fzf/gum) with a timeout, used by Tool:pick
  # usage: Tool:_pick_timeout <seconds> <command> [args...]
  # after <seconds> the picker is terminated and a BEL character is output instead
  # <seconds> = 0: no timeout
  local seconds="$1"
  shift
  if ((seconds <= 0)); then
    "$@"
    return $?
  fi
  local marker
  marker="$(mktemp)"
  rm -f "$marker"
  "$@" <&0 & # keep stdin (the options), a background command would get /dev/null otherwise
  local pid=$!
  # watchdog: without stdout/stderr, so it does not keep the caller's pipe open after the pick
  (
    sleep "$seconds" || exit 0 # killed before the timeout: do nothing
    touch "$marker"
    kill "$pid" 2>/dev/null
  ) >/dev/null 2>&1 &
  local watchdog=$!
  wait "$pid"
  local status=$?
  local timed_out=0
  [[ -f "$marker" ]] && timed_out=1
  # stop the watchdog (its sleep first, so the watchdog exits without firing)
  [[ $(command -v pkill) ]] && pkill -P "$watchdog" 2>/dev/null
  kill "$watchdog" 2>/dev/null
  wait "$watchdog" 2>/dev/null
  rm -f "$marker"
  if ((timed_out)); then
    stty sane 2>/dev/null </dev/tty # in case the picker did not restore the terminal
    printf '\a'
    return 0
  fi
  return $status
}

function Os:has_tty() {
  # true when there is a terminal to interact with (false in cron, CI, pipes without a tty)
  ( : </dev/tty ) 2>/dev/null
}

### string processing

function Str:trim() {
  local var="$*"
  # remove leading whitespace characters
  var="${var#"${var%%[![:space:]]*}"}"
  # remove trailing whitespace characters
  var="${var%"${var##*[![:space:]]}"}"
  printf '%s' "$var"
}

function Str:lower() {
  if [[ -n "$1" ]]; then
    local input="$*"
    echo "${input,,}"
  else
    awk '{print tolower($0)}'
  fi
}

function Str:upper() {
  if [[ -n "$1" ]]; then
    local input="$*"
    echo "${input^^}"
  else
    awk '{print toupper($0)}'
  fi
}

function Str:ascii() {
  # remove all characters with accents/diacritics to latin alphabet
  # shellcheck disable=SC2020
  sed 'y/àáâäæãåāǎçćčèéêëēėęěîïííīįìǐłñńôöòóœøōǒõßśšûüǔùǖǘǚǜúūÿžźżÀÁÂÄÆÃÅĀǍÇĆČÈÉÊËĒĖĘĚÎÏÍÍĪĮÌǏŁÑŃÔÖÒÓŒØŌǑÕẞŚŠÛÜǓÙǕǗǙǛÚŪŸŽŹŻ/aaaaaaaaaccceeeeeeeeiiiiiiiilnnooooooooosssuuuuuuuuuuyzzzAAAAAAAAACCCEEEEEEEEIIIIIIIILNNOOOOOOOOOSSSUUUUUUUUUUYZZZ/'
}

function Str:slugify() {
  # Str:slugify <input> <separator>
  # Str:slugify "Jack, Jill & Clémence LTD"      => jack-jill-clemence-ltd
  # Str:slugify "Jack, Jill & Clémence LTD" "_"  => jack_jill_clemence_ltd
  separator="${2:-}"
  [[ -z "$separator" ]] && separator="-"
  Str:lower "$1" |
    Str:ascii |
    awk '{
          gsub(/[\[\]@#$%^&*;,.:()<>!?\/+=_]/," ",$0);
          gsub(/^  */,"",$0);
          gsub(/  *$/,"",$0);
          gsub(/  */,"-",$0);
          gsub(/[^a-z0-9\-]/,"");
          print;
          }' |
    sed "s/-/$separator/g"
}

function Str:title() {
  # Str:title <input> <separator>
  # Str:title "Jack, Jill & Clémence LTD"     => JackJillClemenceLtd
  # Str:title "Jack, Jill & Clémence LTD" "_" => Jack_Jill_Clemence_Ltd
  separator="${2:-}"
  # shellcheck disable=SC2020
  Str:lower "$1" |
    tr 'àáâäæãåāçćčèéêëēėęîïííīįìłñńôöòóœøōõßśšûüùúūÿžźż' 'aaaaaaaaccceeeeeeeiiiiiiilnnoooooooosssuuuuuyzzz' |
    awk '{ gsub(/[\[\]@#$%^&*;,.:()<>!?\/+=_-]/," ",$0); print $0; }' |
    awk '{
          for (i=1; i<=NF; ++i) {
              $i = toupper(substr($i,1,1)) tolower(substr($i,2))
          };
          print $0;
          }' |
    sed "s/ /$separator/g" |
    cut -c1-50
}

function Str:mask() {
  # Str:mask <key> <value> : the value, or ***** when the key name looks like a secret
  # e.g. Str:mask AMAZON_API_KEY abc123 => *****  (key contains PASSWORD, KEY, TOKEN or SECRET, any case)
  local key="${1^^}"
  if [[ "$key" == *PASSWORD* || "$key" == *KEY* || "$key" == *TOKEN* || "$key" == *SECRET* ]]; then
    printf '%s' "*****"
  else
    printf '%s' "${2:-}"
  fi
}

function Str:digest() {
  local length=${1:-6}
  if [[ -n $(command -v md5sum) ]]; then
    # regular linux
    md5sum | cut -c1-"$length"
  else
    # macos
    md5 | cut -c1-"$length"
  fi
}

# Gha: function should only be run inside of a Github Action

function Gha:finish() {
  [[ -z "${RUNNER_OS:-}" ]] && IO:fatal "This should only run inside a Github Action, don't run it on your machine"
  local timestamp message
  git config user.name "Bashew Runner"
  git config user.email "actions@users.noreply.github.com"
  git add -A
  timestamp="$(date -u)"
  message="$timestamp < $script_basename $script_version"
  IO:print "Commit Message: $message"
  git commit -m "${message}" || exit 0
  git pull --rebase
  git push
  IO:success "Commit OK!"
}

# when the script stops without Script:exit (an 'exit N', a signal ...), Script:on_exit shows what happened
# the exit status is passed first, before any other command can change $?
trap 'Script:on_exit $? $LINENO "$BASH_COMMAND"' EXIT
trap 'Script:on_exit 130 $LINENO "$BASH_COMMAND"' INT
trap 'Script:on_exit 143 $LINENO "$BASH_COMMAND"' TERM
# cf https://askubuntu.com/questions/513932/what-is-the-bash-command-variable-good-for

Script:on_exit() {
  # $1 = exit status, $2 = line number, $3 = last command
  local status="${1:-0}"
  local lineno="${2:-0}"
  local last_command="${3:-}"
  # a plain 'exit 0' is not an error: just clean up
  ((status == 0)) && Script:exit 0
  local source_line=""
  # in an EXIT trap, bash often reports line 1, which tells nothing
  ((lineno > 1)) && [[ -f "${script_install_path:-}" ]] && source_line=$(awk -v lineno="$lineno" 'NR == lineno {print}' "$script_install_path")
  printf '%b\n' "${txtError}${char_fail} $script_basename${txtReset}: ERROR $status after $SECONDS seconds" >&2
  printf '%b\n' "${error_prefix} last command : '$last_command'" >&2
  [[ -n "$source_line" ]] && printf '%b\n' "${error_prefix} from line $lineno : $source_line" >&2
  Os:beep
  Script:exit "$status"
}

Script:exit() {
  # clean up and stop the script; $1 = exit code (default 0)
  local exit_code="${1:-0}"
  local temp_file
  for temp_file in "${temp_files[@]-}"; do
    [[ -f "$temp_file" ]] && (
      IO:debug "Delete temp file [$temp_file]"
      rm -f "$temp_file"
    )
  done
  trap - INT TERM EXIT
  IO:debug "$script_basename finished after $SECONDS seconds (exit code $exit_code)"
  exit "$exit_code"
}

Script:check_version() {
  (
    # shellcheck disable=SC2164
    pushd "$script_install_folder" &>/dev/null
    if [[ -d .git ]]; then
      local remote
      remote="$(git remote -v | grep fetch | awk 'NR == 1 {print $2}')"
      IO:progress "Check for updates - $remote"
      git remote update &>/dev/null
      if [[ $(git rev-list --count "HEAD...HEAD@{upstream}" 2>/dev/null) -gt 0 ]]; then
        IO:print "There is a more recent update of this script - run <<$script_prefix update>> to update"
      else
        IO:progress "                                         "
      fi
    fi
    # shellcheck disable=SC2164
    popd &>/dev/null
  )
}

Script:git_pull() {
  # run in background to avoid problems with modifying a running interpreted script
  (
    sleep 1
    cd "$script_install_folder" && git pull
  ) &
}

Script:install() {
  # install everything this script needs to run: required binaries, a symlink in the PATH
  # and bash/zsh completion - all steps are optional and can be skipped
  IO:announce "Install [$script_prefix] on this machine"
  Script:install_requirements
  Script:install_symlink
  Script:install_completion
  IO:success "[$script_prefix] is ready to use"
}

Script:install_requirements() {
  # check all binaries this script needs (from the Os:require calls) and install the missing ones
  local requirements=()
  local requirement binary hint instructions words
  IO:print "${txtInfo}1. requirements${txtReset}"
  mapfile -t requirements < <(Script:list_requirements)
  if [[ ${#requirements[@]} -eq 0 ]]; then
    IO:print "   no external programs required"
    return 0
  fi
  for requirement in "${requirements[@]-}"; do
    [[ -z "$requirement" ]] && continue
    binary="${requirement%%$'\t'*}"
    hint="${requirement#*$'\t'}"
    if command -v "$binary" &>/dev/null; then
      IO:success "   [$binary] is installed"
      continue
    fi
    words=$(echo "$hint" | wc -w)
    instructions="$install_package $binary"
    [[ $words -eq 1 ]] && instructions="$install_package $hint"
    [[ $words -gt 1 ]] && instructions="$hint"
    instructions="$(Str:trim "$instructions")"
    if [[ -z "$instructions" ]]; then
      IO:alert "   [$binary] is missing - no idea how to install it on $os_name"
      continue
    fi
    if IO:confirm "   [$binary] is missing - install it with <<$instructions>>?"; then
      eval "$instructions"
    else
      IO:alert "   [$binary] is missing - install it later with: $instructions"
    fi
  done
}

Script:list_requirements() {
  # list every binary this script needs, as <binary><tab><install hint>
  # only real calls are used, not the ones in comments or in the documentation
  grep -E '^[[:space:]]*Os:require[[:space:]]+"' "$script_install_path" |
    awk '
    BEGIN { FS="\"" }
    NF >= 3 { print $2 "\t" (NF >= 5 ? $4 : "") }
    ' |
    sort -u
}

Script:install_symlink() {
  # make this script callable as [$script_prefix] from anywhere
  local folder link_path link_target script_target
  local bin_folder=""
  script_target="$script_install_folder/$(basename "$script_install_path")" # always use the absolute path for the symlink
  IO:print "${txtInfo}2. symlink${txtReset}"
  if [[ "$script_target" == *"/.basher/"* ]] || [[ -n "${BASHER_ROOT:-}" && "$script_target" == "${BASHER_ROOT:-}/"* ]]; then
    IO:print "   skipped: [$script_prefix] was installed with basher, which takes care of this"
    return 0
  fi
  for folder in "$HOME/.local/bin" "$HOME/bin" "/usr/local/bin"; do
    [[ -d "$folder" ]] && [[ -w "$folder" ]] && bin_folder="$folder" && break
  done
  if [[ -z "$bin_folder" ]]; then
    if IO:confirm "   no writable folder found - create [$HOME/.local/bin]?"; then
      mkdir -p "$HOME/.local/bin"
      bin_folder="$HOME/.local/bin"
    else
      IO:alert "   skipped: no writable folder found ($HOME/.local/bin, $HOME/bin, /usr/local/bin)"
      return 0
    fi
  fi
  [[ ":$PATH:" == *":$bin_folder:"* ]] || IO:alert "   [$bin_folder] is not in your PATH - add: export PATH=\"$bin_folder:\$PATH\""
  link_path="$bin_folder/$script_prefix"
  if [[ -e "$link_path" ]]; then
    link_target="$(Os:follow_link "$link_path")"
    if [[ "$link_target" == "$script_target" ]]; then
      IO:success "   [$link_path] already points to this script"
    else
      IO:alert "   skipped: [$link_path] already exists and points to [$link_target]"
    fi
    return 0
  fi
  if IO:confirm "   create symlink [$link_path]?"; then
    ln -s "$script_target" "$link_path"
    IO:success "   $link_path -> $script_target"
  fi
}

Script:install_completion() {
  # generate the completion script and activate it in the bash/zsh startup files
  local completion_folder="$HOME/.bash_completion.d"
  local completion_file="$completion_folder/$script_prefix"
  IO:print "${txtInfo}3. completion${txtReset}"
  Os:folder "$completion_folder" 3650
  Script:completion >"$completion_file"
  IO:success "   $completion_file"
  Script:install_startup "$HOME/.bashrc" "source \"$completion_file\""
  Script:install_startup "$HOME/.zshrc" "autoload -U +X bashcompinit && bashcompinit && source \"$completion_file\""
}

Script:install_startup() {
  # add a line to a shell startup file, but only once
  local startup_file="$1"
  local startup_line="$2"
  if [[ ! -f "$startup_file" ]]; then
    IO:debug "$config_icon skip [$startup_file]: does not exist"
    return 0
  fi
  if grep -q -F "$startup_line" "$startup_file"; then
    IO:success "   already activated in [$startup_file]"
    return 0
  fi
  if IO:confirm "   activate completion in [$startup_file]?"; then
    {
      echo ""
      echo "# added by [$script_basename install] on $execution_day"
      echo "$startup_line"
    } >>"$startup_file"
    IO:success "   activated in [$startup_file] - restart your shell to use it"
  fi
}

Script:completion() {
  # generate a bash/zsh completion script, based on the flags/options/choices in Option:config
  local keywords
  keywords="$(Option:config |
    awk '
    BEGIN { FS="|" }
    $1 ~ /flag|option|list|secret/ { print "-" $2 ; print "--" $3 }
    $1 ~ /choice/ { n = split($5, values, ","); for (i = 1; i <= n; i++) print values[i] }
    ' |
    sort -u |
    tr '\n' ' ')"
  keywords="$(Str:trim "$keywords")"
  cat <<END_OF_COMPLETION
# bash/zsh completion for [$script_basename] - generated by [$script_basename install]
_${script_prefix}_completion() {
  local current
  current="\${COMP_WORDS[COMP_CWORD]}"
  # shellcheck disable=SC2207
  COMPREPLY=(\$(compgen -W "$keywords" -- "\$current"))
}
complete -F _${script_prefix}_completion $script_prefix
END_OF_COMPLETION
}

Script:show_tips() {
  ((sourced)) && return 0
  # shellcheck disable=SC2016
  grep <"${BASH_SOURCE[0]}" -v '$0' |
    awk \
      -v green="$txtInfo" \
      -v yellow="$txtWarn" \
      -v reset="$txtReset" \
      '
      /TIP: /  {$1=""; gsub(/«/,green); gsub(/»/,reset); print "*" $0}
      /TIP:> / {$1=""; print " " yellow $0 reset}
      ' |
    awk \
      -v script_basename="$script_basename" \
      -v script_prefix="$script_prefix" \
      '{
      gsub(/\$script_basename/,script_basename);
      gsub(/\$script_prefix/,script_prefix);
      print ;
      }'
}

Script:check() {
  local option_name
  # [env] generates a .env file: leave out the lowercase (= command line only) flags/options
  local hide="^help$"
  [[ "${action,,}" == "env" ]] && hide="[a-z]"
  if grep -q -v "$hide" < <(Option:filter flag); then
    IO:print "## ${txtInfo}boolean flags${txtReset}:"
    Option:filter flag |
      grep -v "$hide" |
      while read -r option_name; do
        declare -p "$option_name" | cut -d' ' -f3-
      done
  fi

  if grep -q -v "$hide" < <(Option:filter option); then
    IO:print "## ${txtInfo}option defaults${txtReset}:"
    Option:filter option |
      grep -v "$hide" |
      while read -r option_name; do
        declare -p "$option_name" | cut -d' ' -f3-
      done
  fi

  if grep -q -v "$hide" < <(Option:filter list); then
    IO:print "## ${txtInfo}list options${txtReset}:"
    Option:filter list |
      grep -v "$hide" |
      while read -r option_name; do
        declare -p "$option_name" | cut -d' ' -f3-
      done
  fi

  if [[ -n $(Option:filter param) ]]; then
    if ((piped)); then
      IO:debug "Skip parameters for .env files"
    else
      IO:print "## ${txtInfo}parameters${txtReset}:"
      Option:filter param |
        while read -r option_name; do
          declare -p "$option_name" | cut -d' ' -f3-
        done
    fi
  fi

  if [[ -n $(Option:filter choice) ]]; then
    if ((piped)); then
      IO:debug "Skip choices for .env files"
    else
      IO:print "## ${txtInfo}choice${txtReset}:"
      Option:filter choice |
        while read -r option_name; do
          declare -p "$option_name" | cut -d' ' -f3-
        done
    fi
  fi

  IO:print "## ${txtInfo}required commands${txtReset}:"
  Script:show_required
}

Option:usage() {
  IO:print "Program : ${txtInfo}$script_basename${txtReset}  by ${txtWarn}$script_author${txtReset}"
  IO:print "Version : ${txtInfo}v$script_version${txtReset} (${txtWarn}$script_modified${txtReset})"
  IO:print "Purpose : ${txtInfo}$script_description${txtReset}"
  echo -n "Usage   : $script_basename"
  Option:config |
    awk '
  BEGIN { FS="|"; OFS=" "; oneline="" ; fulltext="Flags, options and parameters:"}
  $1 ~ /flag/  {
    fulltext = fulltext sprintf("\n    -%1s|--%-12s: [flag] %s [default: off]",$2,$3,$4) ;
    oneline  = oneline " [-" $2 "]"
    }
  $1 ~ /option/  {
    fulltext = fulltext sprintf("\n    -%1s|--%-12s: [option] %s",$2,$3 " <?>",$4) ;
    if($5!=""){fulltext = fulltext "  [default: " $5 "]"; }
    oneline  = oneline " [-" $2 " <" $3 ">]"
    }
  $1 ~ /list/  {
    fulltext = fulltext sprintf("\n    -%1s|--%-12s: [list] %s (array)",$2,$3 " <?>",$4) ;
    fulltext = fulltext "  [default empty]";
    oneline  = oneline " [-" $2 " <" $3 ">]"
    }
  $1 ~ /secret/  {
    fulltext = fulltext sprintf("\n    -%1s|--%s <%s>: [secret] %s",$2,$3,"?",$4) ;
      oneline  = oneline " [-" $2 " <" $3 ">]"
    }
  $1 ~ /param/ {
    if($2 == "1"){
          fulltext = fulltext sprintf("\n    %-17s: [parameter] %s","<"$3">",$4);
          oneline  = oneline " <" $3 ">"
     }
     if($2 == "?"){
          fulltext = fulltext sprintf("\n    %-17s: [parameter] %s (optional)","<"$3">",$4);
          oneline  = oneline " <" $3 "?>"
     }
     if($2 == "n"){
          fulltext = fulltext sprintf("\n    %-17s: [parameters] %s (1 or more)","<"$3">",$4);
          oneline  = oneline " <" $3 " …>"
     }
    }
  $1 ~ /choice/ {
        fulltext = fulltext sprintf("\n    %-17s: [choice] %s","<"$3">",$4);
        if($5!=""){fulltext = fulltext "  [options: " $5 "]"; }
        oneline  = oneline " <" $3 ">"
    }
    END {print oneline; print fulltext}
  '
}

function Option:filter() {
  Option:config | grep "$1|" | cut -d'|' -f3 | sort | grep -v '^\s*$'
}

function Script:show_required() {
  grep 'Os:require' "$script_install_path" |
    grep -v -E '\(\)|grep|# Os:require' |
    awk -v install="# $install_package " '
    function ltrim(s) { sub(/^[ "\t\r\n]+/, "", s); return s }
    function rtrim(s) { sub(/[ "\t\r\n]+$/, "", s); return s }
    function trim(s) { return rtrim(ltrim(s)); }
    NF == 2 {print install trim($2); }
    NF == 3 {print install trim($3); }
    NF > 3  {$1=""; $2=""; $0=trim($0); print "# " trim($0);}
  ' |
    sort -u
}

function Option:initialize() {
  local init_command
  init_command=$(Option:config |
    grep -v "VERBOSE|" |
    awk '
    BEGIN { FS="|"; OFS=" ";}
    $1 ~ /flag/   && $5 == "" {print $3 "=0; "}
    $1 ~ /flag/   && $5 != "" {print $3 "=\"" $5 "\"; "}
    $1 ~ /option/ && $5 == "" {print $3 "=\"\"; "}
    $1 ~ /option/ && $5 != "" {print $3 "=\"" $5 "\"; "}
    $1 ~ /choice/   {print $3 "=\"\"; "}
    $1 ~ /list/     {print $3 "=(); "}
    $1 ~ /secret/   {print $3 "=\"\"; "}
    ')
  if [[ -n "$init_command" ]]; then
    eval "$init_command"
  fi
}

function Option:has_single() { Option:config | grep 'param|1|' >/dev/null; }
function Option:has_choice() { Option:config | grep 'choice|1' >/dev/null; }
function Option:has_optional() { Option:config | grep 'param|?|' >/dev/null; }
function Option:has_multi() { Option:config | grep 'param|n|' >/dev/null; }

function Option:parse() {
  if [[ $# -eq 0 ]]; then
    Option:usage >&2
    Script:exit
  fi

  ## first process all the -x --xxxx flags and options
  while true; do
    # flag <flag> is saved as $flag = 0/1
    # option <option> is saved as $option
    if [[ $# -eq 0 ]]; then
      ## all parameters processed
      break
    fi
    if [[ ! $1 == -?* ]]; then
      ## all flags/options processed
      break
    fi
    local save_option
    save_option=$(Option:config |
      awk -v opt="$1" '
        BEGIN { FS="|"; OFS=" ";}
        $1 ~ /flag/   &&  "-"$2 == opt {print $3"=1"}
        $1 ~ /flag/   && "--"$3 == opt {print $3"=1"}
        $1 ~ /option/ &&  "-"$2 == opt {print $3"=${2:-}; shift"}
        $1 ~ /option/ && "--"$3 == opt {print $3"=${2:-}; shift"}
        $1 ~ /list/ &&  "-"$2 == opt {print $3"+=(${2:-}); shift"}
        $1 ~ /list/ && "--"$3 == opt {print $3"=(${2:-}); shift"}
        $1 ~ /secret/ &&  "-"$2 == opt {print $3"=${2:-}; shift #noshow"}
        $1 ~ /secret/ && "--"$3 == opt {print $3"=${2:-}; shift #noshow"}
        ')
    if [[ -n "$save_option" ]]; then
      if echo "$save_option" | grep shift >>/dev/null; then
        local save_var
        save_var=$(echo "$save_option" | cut -d= -f1)
        if [[ "$save_option" == *"#noshow"* ]]; then
          IO:debug "$config_icon parameter: ${save_var}=*****"
        else
          IO:debug "$config_icon parameter: ${save_var}=$(Str:mask "$save_var" "${2:-}")"
        fi
      else
        IO:debug "$config_icon flag: $save_option"
      fi
      eval "$save_option"
    else
      IO:fatal "cannot interpret option [$1]"
    fi
    shift
  done

  ((help)) && (
    Option:usage
    Script:check_version
    IO:print "                                  "
    echo "### TIPS & EXAMPLES"
    Script:show_tips

  ) && Script:exit

  local option_list
  local option_count
  local choices
  local single_params
  ## then run through the given parameters
  if Option:has_choice; then
    choices=$(Option:config | awk -F"|" '
      $1 == "choice" && $2 == 1 {print $3}
      ')
    option_list=$(xargs <<<"$choices")
    option_count=$(wc <<<"$choices" -w | xargs)
    IO:debug "$config_icon Expect : $option_count choice(s): $option_list"
    [[ $# -eq 0 ]] && IO:fatal "need the choice(s) [$option_list]"

    local choices_list
    local valid_choice
    local param
    for param in $choices; do
      [[ $# -eq 0 ]] && IO:fatal "need choice [$param]"
      [[ -z "$1" ]] && IO:fatal "need choice [$param]"
      IO:debug "$config_icon Assign : $param=$1"
      # check if choice is in list
      choices_list=$(Option:config | awk -F"|" -v choice="$param" '$1 == "choice" && $3 = choice {print $5}')
      valid_choice=$(tr <<<"$choices_list" "," "\n" | grep "$1")
      [[ -z "$valid_choice" ]] && IO:fatal "choice [$1] is not valid, should be in list [$choices_list]"

      eval "$param=\"$1\""
      shift
    done
  else
    IO:debug "$config_icon No choices to process"
    choices=""
    option_count=0
  fi

  if Option:has_single; then
    single_params=$(Option:config | awk -F"|" '
      $1 == "param" && $2 == 1 {print $3}
      ')
    option_list=$(xargs <<<"$single_params")
    option_count=$(wc <<<"$single_params" -w | xargs)
    IO:debug "$config_icon Expect : $option_count single parameter(s): $option_list"
    [[ $# -eq 0 ]] && IO:fatal "need the parameter(s) [$option_list]"

    for param in $single_params; do
      [[ $# -eq 0 ]] && IO:fatal "need parameter [$param]"
      [[ -z "$1" ]] && IO:fatal "need parameter [$param]"
      IO:debug "$config_icon Assign : $param=$1"
      eval "$param=\"$1\""
      shift
    done
  else
    IO:debug "$config_icon No single params to process"
    single_params=""
    option_count=0
  fi

  if Option:has_optional; then
    local optional_params
    local optional_count
    optional_params=$(Option:config | grep 'param|?|' | cut -d'|' -f3)
    optional_count=$(wc <<<"$optional_params" -w | xargs)
    IO:debug "$config_icon Expect : $optional_count optional parameter(s): $(echo "$optional_params" | xargs)"

    for param in $optional_params; do
      IO:debug "$config_icon Assign : $param=${1:-}"
      eval "$param=\"${1:-}\""
      shift
    done
  else
    IO:debug "$config_icon No optional params to process"
    optional_params=""
    optional_count=0
  fi

  if Option:has_multi; then
    #IO:debug "Process: multi param"
    local multi_count
    local multi_param
    multi_count=$(Option:config | grep -c 'param|n|')
    multi_param=$(Option:config | grep 'param|n|' | cut -d'|' -f3)
    IO:debug "$config_icon Expect : $multi_count multi parameter: $multi_param"
    ((multi_count > 1)) && IO:fatal "cannot have >1 'multi' parameter: [$multi_param]"
    ((multi_count > 0)) && [[ $# -eq 0 ]] && IO:fatal "need the (multi) parameter [$multi_param]"
    # save the rest of the params in the multi param
    if [[ -n "$*" ]]; then
      IO:debug "$config_icon Assign : $multi_param=$*"
      eval "$multi_param=( $* )"
    fi
  else
    multi_count=0
    multi_param=""
    [[ $# -gt 0 ]] && IO:fatal "cannot interpret extra parameters"
  fi
}

function Os:require() {
  local install_instructions
  local binary
  local words
  local path_binary
  # $1 = binary that is required
  binary="$1"
  path_binary=$(command -v "$binary" 2>/dev/null)
  [[ -n "$path_binary" ]] && IO:debug "️$require_icon required [$binary] -> $path_binary" && return 0
  # during the [install] action, Script:install takes care of the missing binaries, so don't die here
  [[ "${action,,}" == "install" ]] && IO:debug "$require_icon missing [$binary] - will be installed by [install]" && return 0
  # $2 = how to install it
  IO:alert "$script_basename needs [$binary] but it cannot be found"
  words=$(echo "${2:-}" | wc -w)
  install_instructions="$install_package $1"
  [[ $words -eq 1 ]] && install_instructions="$install_package $2"
  [[ $words -gt 1 ]] && install_instructions="${2:-}"
  if ((force)); then
    IO:announce "Installing [$1] ..."
    eval "$install_instructions"
  else
    IO:alert "1) install package  : $install_instructions"
    IO:alert "2) check path       : export PATH=\"[path of your binary]:\$PATH\""
    IO:fatal "Missing program/script [$binary]"
  fi
}

function Os:folder() {
  if [[ -n "$1" ]]; then
    local folder="$1"
    local max_days=${2:-365}
    if [[ ! -d "$folder" ]]; then
      IO:debug "$clean_icon Create folder : [$folder]"
      mkdir -p "$folder"
    else
      IO:debug "$clean_icon Cleanup folder: [$folder] - delete files older than $max_days day(s)"
      find "$folder" -mtime "+$max_days" -type f -exec rm {} \;
    fi
  fi
}

function Os:follow_link() {
  [[ ! -L "$1" ]] && echo "$1" && return 0 ## if it's not a symbolic link, return immediately
  local file_folder link_folder link_name symlink
  file_folder="$(dirname "$1")"                                                                                   ## check if file has absolute/relative/no path
  [[ "$file_folder" != /* ]] && file_folder="$(cd -P "$file_folder" &>/dev/null && pwd)"                          ## a relative path was given, resolve it
  symlink=$(readlink "$1")                                                                                        ## follow the link
  link_folder=$(dirname "$symlink")                                                                               ## check if link has absolute/relative/no path
  [[ -z "$link_folder" ]] && link_folder="$file_folder"                                                           ## if no link path, stay in same folder
  [[ "$link_folder" == \.* ]] && link_folder="$(cd -P "$file_folder" && cd -P "$link_folder" &>/dev/null && pwd)" ## a relative link path was given, resolve it
  link_name=$(basename "$symlink")
  IO:debug "$info_icon Symbolic ln: $1 -> [$link_folder/$link_name]"
  Os:follow_link "$link_folder/$link_name" ## recurse
}

function Os:notify() {
  # cf https://levelup.gitconnected.com/5-modern-bash-scripting-techniques-that-only-a-few-programmers-know-4abb58ddadad
  local message="$1"
  local source="${2:-$script_basename}"

  [[ -n $(command -v notify-send) ]] && notify-send "$source" "$message"                                      # for Linux
  [[ -n $(command -v osascript) ]] && osascript -e "display notification \"$message\" with title \"$source\"" # for MacOS
}

function Os:busy() {
  # show spinner as long as process $pid is running
  local pid="$1"
  local message="${2:-}"
  local frames=("|" "/" "-" "\\")
  (
    while kill -0 "$pid" &>/dev/null; do
      for frame in "${frames[@]}"; do
        printf "\r[ $frame ] %s..." "$message"
        sleep 0.5
      done
    done
    printf "\n"
  )
}

function Os:beep() {
  if [[ -n "$TERM" ]]; then
    tput bel
  fi
}

function Script:meta() {

  script_prefix=$(basename "${BASH_SOURCE[0]}" .sh)
  script_basename=$(basename "${BASH_SOURCE[0]}")
  execution_day=$(date "+%Y-%m-%d")

  script_install_path="${BASH_SOURCE[0]}"
  IO:debug "$info_icon Script path: $script_install_path"
  script_install_path=$(Os:follow_link "$script_install_path")
  IO:debug "$info_icon Linked path: $script_install_path"
  script_install_folder="$(cd -P "$(dirname "$script_install_path")" && pwd)"
  IO:debug "$info_icon In folder  : $script_install_folder"
  if [[ -f "$script_install_path" ]]; then
    script_hash=$(Str:digest <"$script_install_path" 8)
    script_lines=$(awk <"$script_install_path" 'END {print NR}')
  fi

  # get shell/operating system/versions
  shell_brand="sh"
  shell_version="?"
  [[ -n "${ZSH_VERSION:-}" ]] && shell_brand="zsh" && shell_version="$ZSH_VERSION"
  [[ -n "${BASH_VERSION:-}" ]] && shell_brand="bash" && shell_version="$BASH_VERSION"
  [[ -n "${FISH_VERSION:-}" ]] && shell_brand="fish" && shell_version="$FISH_VERSION"
  [[ -n "${KSH_VERSION:-}" ]] && shell_brand="ksh" && shell_version="$KSH_VERSION"
  IO:debug "$info_icon Shell type : $shell_brand - version $shell_version"
  if [[ "$shell_brand" == "bash" && "${BASH_VERSINFO:-0}" -lt 4 ]]; then
    IO:fatal "Bash version 4 or higher is required - current version = ${BASH_VERSINFO:-0}"
  fi

  os_kernel=$(uname -s)
  os_version=$(uname -r)
  os_machine=$(uname -m)
  install_package=""
  case "$os_kernel" in
  CYGWIN* | MSYS* | MINGW*)
    os_name="Windows"
    ;;
  Darwin)
    os_name=$(sw_vers -productName)       # macOS
    os_version=$(sw_vers -productVersion) # 11.1
    install_package="brew install"
    ;;
  Linux | GNU*)
    if [[ $(command -v lsb_release) ]]; then
      # 'normal' Linux distributions
      os_name=$(lsb_release -i | awk -F: '{$1=""; gsub(/^[\s\t]+/,"",$2); gsub(/[\s\t]+$/,"",$2); print $2}')    # Ubuntu/Raspbian
      os_version=$(lsb_release -r | awk -F: '{$1=""; gsub(/^[\s\t]+/,"",$2); gsub(/[\s\t]+$/,"",$2); print $2}') # 20.04
    else
      # Synology, QNAP,
      os_name="Linux"
    fi
    [[ -x /bin/apt-cyg ]] && install_package="apt-cyg install"     # Cygwin
    [[ -x /bin/dpkg ]] && install_package="dpkg -i"                # Synology
    [[ -x /opt/bin/ipkg ]] && install_package="ipkg install"       # Synology
    [[ -x /usr/sbin/pkg ]] && install_package="pkg install"        # BSD
    [[ -x /usr/bin/pacman ]] && install_package="pacman -S"        # Arch Linux
    [[ -x /usr/bin/zypper ]] && install_package="zypper install"   # Suse Linux
    [[ -x /usr/bin/emerge ]] && install_package="emerge"           # Gentoo
    [[ -x /usr/bin/yum ]] && install_package="yum install"         # RedHat RHEL/CentOS/Fedora
    [[ -x /usr/bin/apk ]] && install_package="apk add"             # Alpine
    [[ -x /usr/bin/apt-get ]] && install_package="apt-get install" # Debian
    [[ -x /usr/bin/apt ]] && install_package="apt install"         # Ubuntu
    ;;

  esac
  IO:debug "$info_icon System OS  : $os_name ($os_kernel) $os_version on $os_machine"
  IO:debug "$info_icon Package mgt: $install_package"

  # get last modified date of this script
  script_modified="??"
  [[ "$os_kernel" == "Linux" ]] && script_modified=$(stat -c %y "$script_install_path" 2>/dev/null | cut -c1-16) # generic linux
  [[ "$os_kernel" == "Darwin" ]] && script_modified=$(stat -f "%Sm" "$script_install_path" 2>/dev/null)          # for MacOS

  IO:debug "$info_icon Version  : $script_version"
  IO:debug "$info_icon Created  : $script_created"
  IO:debug "$info_icon Modified : $script_modified"

  IO:debug "$info_icon Lines    : $script_lines lines / md5: $script_hash"
  IO:debug "$info_icon User     : $USER@$HOSTNAME"

  # if run inside a git repo, detect for which remote repo it is
  if git status &>/dev/null; then
    git_repo_remote=$(git remote -v | awk '/(fetch)/ {print $2}')
    IO:debug "$info_icon git remote : $git_repo_remote"
    git_repo_root=$(git rev-parse --show-toplevel)
    IO:debug "$info_icon git folder : $git_repo_root"
  fi

  # get script version from VERSION.md file - which is automatically updated by pforret/setver
  [[ -f "$script_install_folder/VERSION.md" ]] && script_version=$(cat "$script_install_folder/VERSION.md")
  # get script version from git tag file - which is automatically updated by pforret/setver
  [[ -n "$git_repo_root" ]] && [[ -n "$(git tag &>/dev/null)" ]] && script_version=$(git tag --sort=version:refname | tail -1)
}

function Script:initialize() {
  log_file=""
  if [[ -n "${TMP_DIR:-}" ]]; then
    # clean up TMP folder after 1 day
    Os:folder "$TMP_DIR" 1
  fi
  if [[ -n "${LOG_DIR:-}" ]]; then
    # clean up LOG folder after 1 month
    Os:folder "$LOG_DIR" 30
    log_file="$LOG_DIR/$script_prefix.$execution_day.log"
    IO:debug "$config_icon log_file: $log_file"
  fi
}

function Os:tempfile() {
  local extension=${1:-txt}
  local file="${TMP_DIR:-/tmp}/$execution_day.$RANDOM.$extension"
  IO:debug "$config_icon tmp_file: $file"
  temp_files+=("$file")
  echo "$file"
}

function Os:import_env() {
  local env_files
  if [[ $(pwd) == "$script_install_folder" ]]; then
    env_files=(
      "$script_install_folder/.env"
      "$script_install_folder/.$script_prefix.env"
      "$script_install_folder/$script_prefix.env"
    )
  else
    env_files=(
      "$script_install_folder/.env"
      "$script_install_folder/.$script_prefix.env"
      "$script_install_folder/$script_prefix.env"
      "./.env"
      "./.$script_prefix.env"
      "./$script_prefix.env"
    )
  fi

  local env_file
  for env_file in "${env_files[@]}"; do
    if [[ -f "$env_file" ]]; then
      IO:debug "$config_icon Read  dotenv: [$env_file]"
      local clean_file
      clean_file=$(Os:clean_env "$env_file")
      # shellcheck disable=SC1090
      source "$clean_file"
      if ((VERBOSE)); then
        # list the values that were loaded, but hide passwords/keys/tokens
        local env_line env_key
        while IFS= read -r env_line; do
          [[ "$env_line" == \#* || "$env_line" != *=* ]] && continue
          env_key="${env_line%%=*}"
          env_key="${env_key#export }"
          IO:debug "$config_icon   $env_key=$(Str:mask "$env_key" "${!env_key:-}")"
        done <"$clean_file"
      fi
      rm "$clean_file"
    fi
  done
}

function Os:clean_env() {
  local input="$1"
  local output="$1.__.sh"
  [[ ! -f "$input" ]] && IO:fatal "Input file [$input] does not exist"
  IO:debug "$clean_icon Clean dotenv: [$output]"
  # flags/options with a lowercase name (help, force ...) can only be set on the command line:
  # e.g. force=1 in a .env file would make every call skip the confirmations
  local cli_only
  cli_only=$(Option:config | awk -F"|" '$1 ~ /^(flag|option|list|secret)$/ && $3 != toupper($3) {printf " %s", $3}')
  awk <"$input" -v cli_only="$cli_only " '
      function ltrim(s) { sub(/^[ \t\r\n]+/, "", s); return s }
      function rtrim(s) { sub(/[ \t\r\n]+$/, "", s); return s }
      function trim(s) { return rtrim(ltrim(s)); }
      /=/ { # skip lines with no equation
        $0=trim($0);
        if(substr($0,1,1) != "#"){ # skip comments
          equal=index($0, "=");
          key=trim(substr($0,1,equal-1));
          val=trim(substr($0,equal+1));
          name=key; sub(/^export[ \t]+/, "", name);
          if(index(cli_only, " " name " ") > 0){
            print "# ignored: [" name "] is command line only"
            next
          }
          if(match(val,/^".*"$/) || match(val,/^\047.*\047$/)){
            print key "=" val
          } else {
            print key "=\"" val "\""
          }
        }
      }
  ' >"$output"
  local ignored
  grep "^# ignored: " "$output" |
    while read -r ignored; do
      IO:debug "$config_icon $input: ${ignored#\# }"
    done
  echo "$output"
}

IO:initialize # output settings
Script:meta   # find installation folder

[[ $run_as_root == 1 ]] && [[ $UID -ne 0 ]] && IO:fatal "user is $USER, MUST be root to run [$script_basename]"
[[ $run_as_root == -1 ]] && [[ $UID -eq 0 ]] && IO:fatal "user is $USER, CANNOT be root to run [$script_basename]"

Option:initialize # set default values for flags & options
Os:import_env     # load .env, .<prefix>.env, <prefix>.env (script folder + cwd)

if [[ $sourced -eq 0 ]]; then
  Option:parse "$@" # overwrite with specified options if any
  Script:initialize # clean up folders
  Script:main       # run Script:main program
  Script:exit       # exit and clean up
else
  # just disable the trap, don't execute Script:main
  trap - INT TERM EXIT
fi
